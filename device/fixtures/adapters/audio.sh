#!/bin/bash
# audio.sh — 音频夹具适配器骨架（pw-loopback/snd-aloop 用户态待 P1-3；HIL 分支 L3）
#
# 用法：
#   audio.sh [--dry-run] probe
#   audio.sh [--dry-run] act tone --freq 1000 --dur 3
#   audio.sh [--dry-run] act loopback setup|teardown
#   audio.sh [--dry-run] act mute on|off
#   audio.sh [--dry-run] read record <out.raw>
#   audio.sh [--dry-run] teardown
#
# 现状：loopback 配置/清理与采集链路属 P1-3，本骨架只做 --dry-run 计划打印与
#       真实执行的诚实 BLOCKED（rc=4）；判读原语 audio_metrics 已在 assert_lib.py。
#       HIL（3.5 mm TRRS 环回 + USB 声卡）：hil=not-executed。
# 退出码：0 成功（dry-run/noop）；2 用法；4 BLOCKED（P1-3 未实现）。
set -u
. "$(dirname "$0")/_common.sh"

usage() { adapter_usage "$0" 2 14; }
if [ "${1:-}" = "--dry-run" ]; then FIXTURE_DRY=1; shift; fi
SUB=${1:-}
[ -n "$SUB" ] || { usage >&2; exit 2; }
shift || true

write_ev() {
	local prefix=$1
	shift
	adapter_need_out
	local file
	file=$(adapter_next_file "$FIXTURE_SUB" "$prefix" json) || exit 1
	adapter_write_json "$file" "$@"
	echo "evidence=$file"
}

AS_PW="setpriv --reuid=${DEV_UID:-1001} --regid=${DEV_UID:-1001} --init-groups env XDG_RUNTIME_DIR=/run/user/${DEV_UID:-1001}"

case "$SUB" in
-h|--help|help) usage; exit 0 ;;
probe)
	if adapter_dry; then
		echo "[dry-run] audio probe: $DEVICE_CTL ssh 'command -v pw-play pw-record aplay arecord wpctl'; $ROOT/kernel/audio/scripts/audio-metrics.py --selftest"
		exit 0
	fi
	[ -f "$ROOT/kernel/audio/scripts/audio-metrics.py" ] || { echo "audio: 缺 audio-metrics.py" >&2; exit 4; }
	echo "audio: loopback/采集链路待 P1-3（audio-metrics.py 判读原语已有）" >&2
	exit 4 ;;
act)
	sub=${1:-}
	shift || true
	if adapter_dry; then
		case "$sub" in
		tone) echo "[dry-run] $DEVICE_CTL ssh '$AS_PW pw-play --target=<loopback-sink> <1kHz-tone.wav> (dur=${2:-3})'" ;;
		loopback) echo "[dry-run] $DEVICE_CTL ssh '$AS_PW pw-loopback --capture-props=... --playback-props=... $1' (teardown 清理节点)" ;;
		mute) echo "[dry-run] $DEVICE_CTL ssh 'wpctl set-mute <sink> $1'" ;;
		*) echo "audio: act 支持 tone|loopback|mute" >&2; exit 2 ;;
		esac
		exit 0
	fi
	write_ev audio adapter=audio verb=act action="$sub $*" utc="$(adapter_now)" \
		blocked="音频 loopback/采集链路待 P1-3" rc=4
	echo "audio: act $sub 待 P1-3" >&2
	exit 4 ;;
read)
	sub=${1:-}
	shift || true
	if [ "$sub" = "record" ]; then
		raw=${1:-audio.raw}
		if adapter_dry; then
			echo "[dry-run] $DEVICE_CTL ssh '$AS_PW pw-record --rate 48000 --channels 1 --format s16 $FIXTURE_OUT/effects/$raw'"
			exit 0
		fi
		write_ev audio adapter=audio verb=read action="record $raw" utc="$(adapter_now)" \
			blocked="音频录音链路待 P1-3" rc=4
		echo "audio: record 待 P1-3" >&2
		exit 4
	fi
	echo "audio: 未知 read 子动作 '$sub'" >&2; exit 2 ;;
teardown)
	if adapter_dry; then echo "[dry-run] audio teardown: pw-loopback 节点删除/mixer 只读读回（P1-3）"; exit 0; fi
	echo "teardown=ok adapter=audio note=no loopback configured"
	exit 0 ;;
*)
	echo "audio: 未知子命令 '$SUB'" >&2; usage >&2; exit 2 ;;
esac
