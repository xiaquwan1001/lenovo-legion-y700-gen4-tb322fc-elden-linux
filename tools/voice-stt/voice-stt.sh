#!/bin/sh
# voice-stt.sh — 语音输入 PoC 链路（录音 → 本地 STT → 注入当前焦点）
#
# 设计要点（详见 reports/voice-input-feasibility-20261129.md）：
#   * 录音 = 设备侧 PipeWire 的 `pw-record`（source: alsa_input.platform-sound.HiFi__Mic__source，16 kHz 单声道）
#   * STT  = 主机侧 whisper.cpp（x86 用于快跑；aarch64 件在 build/voice-20261129/arm64/bin/）
#   * 注入 = 设备侧 `wl-copy --paste-once` + `ydotool key ctrl+v`
#            （**必须** `--paste-once`：wl-copy 默认 fork 常驻持有剪贴板并继承 ssh 的 stdout 管道 ⇒ ssh 永远等不到 EOF）
#   * 为什么不是 wtype：wtype 只能发 ASCII 键码，出不了中文；为什么不是 commit_string：zwp_text_input_v3 是
#     每客户端协议，第三方进程无法替别的客户端 commit（输入法槽只有 phosh-osk-stub 持有）。
#
# 用法：
#   voice-stt.sh build                      # 主机：交叉编 aarch64 whisper-cli（幂等）
#   voice-stt.sh transcribe <wav> [model]   # 主机：wav → 文本（stdout）
#   voice-stt.sh device-record <秒> [out]   # 设备：pw-record 录一段到 /tmp/<out>.wav 并拉回本地
#   voice-stt.sh inject <文本> [--dry-run]  # 设备：把文本注入当前焦点（粘贴法）
#   voice-stt.sh e2e [秒]                   # 录 → 拉回 → 转写 → 注入（默认 8 秒）
#
# 硬约束：设备侧只写 /tmp；不装包、不写系统目录；所有 ssh 都套 timeout。
set -eu

REPO=$(cd "$(dirname "$0")/../.." && pwd)
W="$REPO/build/voice-20261129"
DEV=${VOICE_STT_DEV:-192.168.7.1}
DEV_USER=${VOICE_STT_USER:-xuqianhui1001}
DEV_UID=${VOICE_STT_UID:-1001}
MODEL=${VOICE_STT_MODEL:-$W/models/ggml-small-q5_1.bin}
WHISPER=${VOICE_STT_BIN:-$W/x86/bin/whisper-cli}
SSH="ssh -o ConnectTimeout=8 root@$DEV"
DEVENV="export XDG_RUNTIME_DIR=/run/user/$DEV_UID;"

die() { echo "ERROR: $*" >&2; exit 1; }

# 注意：本函数不碰 build-slot（槽位预算由调用方按 AGENTS.md 规则取/放，避免误 drop 别人的槽）
cmd_build() {
	[ -x "$W/x86/bin/whisper-cli" ] || die "先按 README §2 编 x86 版"
	[ -f "$W/arm64-clang-trixie.cmake" ] || die "缺 $W/arm64-clang-trixie.cmake"
	cmake -S "$W/src" -B "$W/arm64" \
		-DCMAKE_TOOLCHAIN_FILE="$W/arm64-clang-trixie.cmake" \
		-DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF \
		-DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_EXAMPLES=ON \
		-DGGML_NATIVE=OFF -DGGML_CPU_ARM_ARCH=armv8.2-a+dotprod+fp16
	cmake --build "$W/arm64" -j6
	file "$W/arm64/bin/whisper-cli"
	aarch64-linux-gnu-objdump -T "$W/arm64/bin/whisper-cli" | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1
}

cmd_transcribe() {
	wav=${1:?用法: transcribe <wav> [model]}; [ -f "$wav" ] || die "无此文件: $wav"
	model=${2:-$MODEL}
	"$WHISPER" -m "$model" -l zh -nt -f "$wav" 2>/dev/null | grep -v '^$'
}

cmd_device_record() {
	sec=${1:-8}; out=${2:-voice-stt}
	tmp=/tmp/$out.wav
	timeout -k 5 $((sec + 25)) $SSH "su -l $DEV_USER -c '$DEVENV timeout $sec pw-record --rate 16000 --channels 1 --format s16 $tmp' " || [ $? -eq 124 ] || die "设备录音失败"
	timeout -k 5 30 scp -q root@$DEV:$tmp "$W/wav/$out.wav"
	echo "$W/wav/$out.wav"
}

cmd_inject() {
	text=${1:?用法: inject <文本> [--dry-run]}; shift || true
	dry=0; for a in "$@"; do [ "$a" = "--dry-run" ] && dry=1; done
	echo "inject: $text"
	[ "$dry" = 1 ] && { echo "(dry-run，未注入)"; return 0; }
	# ① 文本先落到设备 /tmp（不经管道喂 wl-copy：它 fork 常驻会继承 ssh 的 stdout ⇒ ssh 等不到 EOF）
	printf '%s' "$text" | timeout -k 5 20 $SSH "su -l $DEV_USER -c 'cat > /tmp/voice-stt.txt'"
	# ② 从文件喂剪贴板，fds 全部丢弃；③ 粘到当前焦点；④ 清理
	#    29=KEY_LEFTCTRL 47=KEY_V（按下顺序与松开相反）
	timeout -k 5 30 $SSH "su -l $DEV_USER -c '$DEVENV wl-copy --paste-once < /tmp/voice-stt.txt >/dev/null 2>&1; sleep 0.3; ydotool key 29:1 47:1 47:0 29:0; rm -f /tmp/voice-stt.txt'"
}

cmd_e2e() {
	sec=${1:-8}
	wav=$(cmd_device_record "$sec" e2e)
	ffmpeg -hide_banner -loglevel error -y -i "$wav" -ar 16000 -ac 1 -c:a pcm_s16le "$wav.16k.wav"
	text=$(cmd_transcribe "$wav.16k.wav" | tr -d '\r')
	echo "STT: [$text]"
	[ -n "$text" ] || { echo "空转写（无语音/音量太低）⇒ 不注入"; return 0; }
	cmd_inject "$text"
}

case "${1:-}" in
	build)         cmd_build ;;
	transcribe)    shift; cmd_transcribe "$@" ;;
	device-record) shift; cmd_device_record "$@" ;;
	inject)        shift; cmd_inject "$@" ;;
	e2e)           shift; cmd_e2e "$@" ;;
	*) sed -n '2,28p' "$0"; exit 1 ;;
esac
