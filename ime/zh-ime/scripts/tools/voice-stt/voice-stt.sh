#!/bin/sh
# voice-stt.sh — 语音输入 PoC 链路（录音 → 本地 STT → 注入当前焦点）
#
# 设计要点（详见 kernel/audio/archive/20261219-reports-old/voice-input-feasibility-20261129.md）：
#   * 录音 = 设备侧 PipeWire 的 `pw-record`（source: alsa_input.platform-sound.HiFi__Mic__source，16 kHz 单声道）
#   * STT  = 主机侧 whisper.cpp（x86 用于快跑；aarch64 件在 kernel/cache/build/voice-20261129/arm64/bin/）
#   * 注入 = 设备侧 `wl-copy` + `ydotool key ctrl+v`
#            （2026-11-30 实测更正：本机 wl-clipboard 2.2.1 的 `--paste-once` 会**立即退出且不服务**
#             任何 paste（fork/foreground 均如此）⇒ 用普通 wl-copy；它 fork 常驻，但只要 stdout
#             重定向到 /dev/null，ssh 能正常等到 EOF。残留的 wl-copy 守护进程用 `wl-copy --clear` 清）
#   * 为什么不是 wtype：wtype 只能发 ASCII 键码，出不了中文；为什么不是 commit_string：zwp_text_input_v3 是
#     每客户端协议，第三方进程无法替别的客户端 commit（输入法槽只有 phosh-osk-stub 持有）。
#
# 用法：
#   voice-stt.sh build                      # 主机：交叉编 aarch64 whisper-cli（幂等）
#   voice-stt.sh transcribe <wav> [model]   # 主机：wav → 文本（stdout）
#   voice-stt.sh device-record <秒> [out]   # 设备：pw-record 录一段到 /tmp/<out>.wav 并拉回本地
#   voice-stt.sh inject <文本> [--dry-run]  # 设备：把文本注入当前焦点（粘贴法）
#   voice-stt.sh e2e [秒]                   # 录 → 拉回 → 转写 → 注入（默认 8 秒）
#   voice-stt.sh e2e --wav <file>           # 跳过录音，直接用现成 wav 跑完整链（可无人验证）
#   voice-stt.sh e2e --wav <f> --device-local  # wav 推到设备，在设备本地跑 aarch64 whisper-cli（测真机延迟）
#
# 防幻觉三道闸（2026-11-30 改造，详见 kernel/audio/archive/20261219-reports-old/voice-vad-antihallucination-20261130.md）：
#   ① 底噪自适应能量门 noise_gate：10 ms 帧 RMS 的 10 分位 = 噪声地板，阈值 = max(地板+OFFSET, 绝对下限)；
#      旧版固定 −40 dB 只等于「数字静音」，真实底噪 −15…−38 dB 直接放行 ⇒ whisper 幻觉「字幕製作:貝爾」上屏。
#   ② whisper 侧 VAD：--vad -vm <silero ggml>（VOICE_STT_VAD_MODEL），无语音段不送解码器。
#   ③ 结果闸：命中幻觉黑名单（VOICE_STT_HALLUC_RE）⇒ 不上屏，exit 2。
#
# 硬约束：设备侧只写 /tmp；不装包、不写系统目录；所有 ssh 都套 timeout。
set -eu

REPO=$(cd "$(dirname "$0")/../../../.." && pwd)
W="$REPO/kernel/cache/build/voice-20261129"
DEV=${VOICE_STT_DEV:-192.168.7.1}
DEV_USER=${VOICE_STT_USER:-xuqianhui1001}
DEV_UID=${VOICE_STT_UID:-1001}
MODEL=${VOICE_STT_MODEL:-$W/models/ggml-small-q5_1.bin}
NOISE_OFFSET=${VOICE_STT_NOISE_OFFSET:-8}   # 阈值 = 噪声地板 + 8 dB
NOISE_ABS=${VOICE_STT_NOISE_ABS:--50}       # 绝对下限（防数字静音时地板过低）
VAD_MODEL=${VOICE_STT_VAD_MODEL:-/tmp/silero2.bin}  # silero VAD ggml（主机测试件路径）
HALLUC_RE=${VOICE_STT_HALLUC_RE:-'字幕製作|字幕制作|貝爾|贝尔|請不吝點贊|请不吝点赞|謝謝觀看|谢谢观看|明見萬里|明见万里|訂閱|订阅|感謝收看|感谢收看'}
WHISPER=${VOICE_STT_BIN:-$W/x86/bin/whisper-cli}
SSH="ssh -o ConnectTimeout=8 root@$DEV"
DEVENV="export XDG_RUNTIME_DIR=/run/user/$DEV_UID WAYLAND_DISPLAY=${VOICE_STT_WL:-wayland-0};"   # 2026-11-30 实测：su -l 登录环境给 wayland-1，实际 socket 是 wayland-0，不显式设则连不上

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

# 底噪自适应门：stdout 输出 "floor=… thresh=… max=…"；无语音（max < 阈值）时 exit 2。
# 判据：静音/纯底噪 wav ⇒ exit 2 且不进入转写/注入。容忍 ffmpeg 探测失败（读数空 = 放行并告警）。
noise_gate() {
	_rms=$(ffmpeg -hide_banner -nostats -i "$1" -map 0:a \
		-af "asetnsamples=160,astats=metadata=1:reset=1,ametadata=mode=print:key=lavfi.astats.Overall.RMS_level:file=-" \
		-f null - 2>/dev/null \
		| sed -n 's/.*RMS_level=\(-\?[0-9.]*\)/\1/p' | sed 's/^-inf$/-999/')
	if [ -z "$_rms" ]; then echo "gate=unreadable" >&2; return 0; fi
	_readings=$(printf '%s\n' "$_rms" | sort -g | awk -v off="$NOISE_OFFSET" -v abs="$NOISE_ABS" '
		{v[NR]=$1}
		END{
			fl=v[int(NR*0.1)+1]; if (fl < -900) fl = v[1];
			mx=v[NR];
			th=fl+off; if (th < abs) th = abs;
			printf "floor=%.1f thresh=%.1f max=%.1f", fl, th, mx;
			exit (mx < th) ? 2 : 0
		}')
	_rc=$?
	echo "$_readings"
	return $_rc
}

cmd_transcribe() {
	wav=${1:?用法: transcribe <wav> [model]}; [ -f "$wav" ] || die "无此文件: $wav"
	model=${2:-$MODEL}
	_vadflags=""
	[ -f "$VAD_MODEL" ] && _vadflags="--vad -vm $VAD_MODEL"
	"$WHISPER" -m "$model" -l zh -nt -sns $_vadflags -f "$wav" 2>/dev/null | grep -v '^$'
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
	timeout -k 5 30 $SSH "su -l $DEV_USER -c '$DEVENV wl-copy < /tmp/voice-stt.txt >/dev/null 2>&1; sleep 0.3; ydotool key 29:1 47:1 47:0 29:0; rm -f /tmp/voice-stt.txt'"
}

# e2e [--wav <file>] [--device-local] [--dry-run] [秒]
#   --wav         跳过录音（fixture 验证 / 无人跑）；
#   --device-local  wav + aarch64 whisper-cli + 模型推到设备 /tmp，在设备本地转写（测真实延迟）。
# 三段耗时（ms，打印为 STT= / XFER= / INJECT=）。
# clipboard-verify <文本>：无人验证设备剪贴板通路。wl-copy（普通 fork 模式，--paste-once 在本机坏）→
# wl-paste 读回比对 → wl-copy --clear 收尾。不依赖焦点应用，不需要真人按键。
# 判据：读回 == 文本 ⇒ exit 0；否则 exit 1。
cmd_clipboard_verify() {
	text=${1:?用法: clipboard-verify <文本>}
	printf '%s' "$text" | timeout -k 5 20 $SSH "su -l $DEV_USER -c 'cat > /tmp/voice-stt.txt'"
	timeout -k 5 30 $SSH "su -l $DEV_USER -c '$DEVENV wl-copy < /tmp/voice-stt.txt >/dev/null 2>&1; sleep 0.5; wl-paste; rm -f /tmp/voice-stt.txt; wl-copy --clear >/dev/null 2>&1'" > /tmp/voice-cb-read.txt
	got=$(cat /tmp/voice-cb-read.txt)
	if [ "$got" = "$text" ]; then echo "CLIPBOARD OK: [$got]"; return 0
	else echo "CLIPBOARD MISMATCH: 期望[$text] 读回[$got]"; return 1; fi
}

cmd_e2e() {
	wav_in=""; devlocal=0; dry=0; sec=8
	while [ $# -gt 0 ]; do
		case "$1" in
			--wav) wav_in=${2:?--wav 需要文件}; shift 2 ;;
			--device-local) devlocal=1; shift ;;
			--dry-run) dry=1; shift ;;
			*) sec=$1; shift ;;
		esac
	done
	ts() { date +%s%3N; }
	if [ -n "$wav_in" ]; then
		[ -f "$wav_in" ] || die "无此文件: $wav_in"
		wav=$W/wav/e2e-fixture.wav
		ffmpeg -hide_banner -loglevel error -y -i "$wav_in" -ar 16000 -ac 1 -c:a pcm_s16le "$wav"
	else
		wav=$(cmd_device_record "$sec" e2e)
		ffmpeg -hide_banner -loglevel error -y -i "$wav" -ar 16000 -ac 1 -c:a pcm_s16le "$wav.16k.wav"
		wav=$wav.16k.wav
	fi
	# ① 底噪自适应门（fixture 与真录音都过）：无语音 ⇒ 不转写不上屏，exit 2
	mv=$(noise_gate "$wav") || { echo "NO-SPEECH $mv ⇒ 不转写、不上屏（exit 2）"; exit 2; }
	echo "noise-gate: $mv (地板+${NOISE_OFFSET}dB，下限 ${NOISE_ABS}dB) ⇒ 能量过门"

	if [ "$devlocal" = 1 ]; then
		# 设备本地：推 whisper-cli + 模型 + wav 到 /tmp（设备只写 /tmp）
		XFER0=$(ts)
		timeout -k 5 120 scp -q "$W/arm64/bin/whisper-cli" root@$DEV:/tmp/voice-whisper-cli
		timeout -k 5 600 scp -q "$MODEL" root@$DEV:/tmp/voice-model.bin
		timeout -k 5 60 scp -q "$wav" root@$DEV:/tmp/voice-stt-fixture.wav
		timeout -k 5 30 $SSH "chmod 755 /tmp/voice-whisper-cli"
		XFER=$(( $(ts) - XFER0 ))
		STT0=$(ts)
		text=$(timeout -k 5 300 $SSH "su -l $DEV_USER -c 'XDG_RUNTIME_DIR=/run/user/$DEV_UID /tmp/voice-whisper-cli -m /tmp/voice-model.bin -l zh -nt -sns --vad -vm /var/lib/elden/voice/vad.bin -f /tmp/voice-stt-fixture.wav 2>/dev/null'" | grep -v '^$' | tr -d '\r')
		STT=$(( $(ts) - STT0 ))
		XFER=$(( XFER + 0 ))
	else
		STT0=$(ts)
		text=$(cmd_transcribe "$wav" | tr -d '\r')
		STT=$(( $(ts) - STT0 ))
		XFER=0
	fi
	# ③ 结果闸：黑名单/空文本 ⇒ 不上屏，exit 2
	if [ -z "$text" ] || echo "$text" | grep -qE "$HALLUC_RE"; then
		echo "RESULT-GATE: 空转写或命中幻觉黑名单 [$text] ⇒ 不上屏（exit 2）"
		exit 2
	fi
	echo "STT: [$text]"
	echo "TIMING ms: STT=$STT XFER=$XFER"
	[ -n "$text" ] || { echo "空转写（无语音/音量太低）⇒ 不注入"; return 0; }
	INJ0=$(ts)
	cmd_inject "$text" $([ "$dry" = 1 ] && echo --dry-run)
	INJ=$(( $(ts) - INJ0 ))
	echo "TIMING ms: STT=$STT XFER=$XFER INJECT=$INJ"
	# 无人验证收尾：读回剪贴板比对（--paste-once 在本机坏 ⇒ 普通 wl-copy + --clear，见上）
	[ "$dry" = 1 ] || { cmd_clipboard_verify "$text" && echo "E2E VERIFY: PASS" || echo "E2E VERIFY: clipboard 读回不一致"; }
}

case "${1:-}" in
	build)         cmd_build ;;
	transcribe)    shift; cmd_transcribe "$@" ;;
	device-record) shift; cmd_device_record "$@" ;;
	inject)        shift; cmd_inject "$@" ;;
	clipboard-verify) shift; cmd_clipboard_verify "$@" ;;
	e2e)           shift; cmd_e2e "$@" ;;
	*) sed -n '2,36p' "$0"; exit 1 ;;
esac
