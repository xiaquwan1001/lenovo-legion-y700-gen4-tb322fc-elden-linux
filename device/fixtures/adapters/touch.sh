#!/bin/bash
# touch.sh — 触摸夹具适配器（薄封装；坐标换算唯一实现仍在 device-ctl touch_native）
#
# 用法：
#   touch.sh [--dry-run] probe
#   touch.sh [--dry-run] act tap X Y
#   touch.sh [--dry-run] act swipe X1 Y1 X2 Y2 [ms]
#   touch.sh [--dry-run] act arc X1 Y1 X2 Y2 [ms]
#   touch.sh [--dry-run] act long-press X Y [ms]   # 待 P0-3：device-ctl 尚未暴露，返回 4 BLOCKED
#   touch.sh [--dry-run] act multi ...             # 待 P0-3：uinput-touch 多点支持，返回 4 BLOCKED
#   touch.sh [--dry-run] teardown
#
# 输入证据：$FIXTURE_OUT/<inputs|negative>/touch-N.json（逻辑坐标/命令/rc/投递路径）
# 退出码：0 成功；1 执行失败；2 用法；4 BLOCKED（前置未就绪）。
set -u
. "$(dirname "$0")/_common.sh"

usage() { adapter_usage "$0" 2 15; }
if [ "${1:-}" = "--dry-run" ]; then FIXTURE_DRY=1; shift; fi
SUB=${1:-}
[ -n "$SUB" ] || { usage >&2; exit 2; }
shift || true

write_ev() { # write_ev <prefix> key=value...
	local prefix=$1
	shift
	adapter_need_out
	local file
	file=$(adapter_next_file "$FIXTURE_SUB" "$prefix" json) || exit 1
	adapter_write_json "$file" "$@"
	echo "evidence=$file"
}

case "$SUB" in
-h|--help|help) usage; exit 0 ;;
probe)
	if adapter_dry; then
		echo "[dry-run] touch probe: test -x $DEVICE_CTL; $DEVICE_CTL who; $DEVICE_CTL ssh 'command -v uinput-touch'"
		exit 0
	fi
	[ -x "$DEVICE_CTL" ] || { echo "touch: device-ctl 不可执行：$DEVICE_CTL" >&2; exit 4; }
	who_rc=0
	"$DEVICE_CTL" who >/dev/null 2>&1 || who_rc=$?
	[ "$who_rc" = 0 ] || { echo "touch: 设备不可达（device-ctl who rc=$who_rc）" >&2; exit 4; }
	uinput_rc=0
	"$DEVICE_CTL" ssh "command -v uinput-touch >/dev/null 2>&1" >/dev/null 2>&1 || uinput_rc=$?
	printf 'device_ctl=%s\nwho_rc=%d\nuinput_touch_rc=%d\n' "$DEVICE_CTL" "$who_rc" "$uinput_rc"
	[ "$uinput_rc" = 0 ] || echo "note=设备端缺 /usr/local/bin/uinput-touch（先手动 --install-uinput）"
	echo "probe=ok"
	exit 0 ;;
act)
	sub=${1:-}
	[ -n "$sub" ] || { echo "touch: act 需要 tap|swipe|arc|long-press|multi" >&2; exit 2; }
	shift || true
	case "$sub" in
	tap)
		[ $# -eq 2 ] || { echo "touch: act tap X Y" >&2; exit 2; }
		if adapter_dry; then echo "[dry-run] $DEVICE_CTL tap $1 $2"; exit 0; fi
		out=$("$DEVICE_CTL" tap "$1" "$2" 2>&1); rc=$?
		write_ev touch adapter=touch verb=act action="tap $1 $2" utc="$(adapter_now)" \
			logical_xy="$1,$2" cmd="$DEVICE_CTL tap $1 $2" \
			delivery="device-ctl->uinput-touch->/dev/uinput (TouchPoints/VS_W/H)" rc="$rc" output="$out"
		[ -n "$out" ] && printf '%s\n' "$out"
		exit "$rc" ;;
	swipe|arc)
		[ $# -ge 4 ] && [ $# -le 5 ] || { echo "touch: act $sub X1 Y1 X2 Y2 [ms]" >&2; exit 2; }
		if adapter_dry; then echo "[dry-run] $DEVICE_CTL $sub $*"; exit 0; fi
		out=$("$DEVICE_CTL" "$sub" "$@" 2>&1); rc=$?
		write_ev touch adapter=touch verb=act action="$sub $*" utc="$(adapter_now)" \
			cmd="$DEVICE_CTL $sub $*" delivery="device-ctl->uinput-touch->/dev/uinput" rc="$rc" output="$out"
		[ -n "$out" ] && printf '%s\n' "$out"
		exit "$rc" ;;
	long-press)
		[ $# -ge 2 ] && [ $# -le 3 ] || { echo "touch: act long-press X Y [ms]" >&2; exit 2; }
		if adapter_dry; then echo "[dry-run] $DEVICE_CTL long-press $*  # 待 P0-3 暴露"; exit 0; fi
		write_ev touch adapter=touch verb=act action="long-press $*" utc="$(adapter_now)" \
			blocked="device-ctl 尚未暴露 long-press（P0-3：uinput-touch long-press / touch_native 换算）" rc=4
		echo "touch: long-press 待 P0-3（device-ctl 未暴露；不私造坐标换算）" >&2
		exit 4 ;;
	multi)
		if adapter_dry; then echo "[dry-run] touch multi $*  # 待 P0-3 uinput-touch 多点"; exit 0; fi
		write_ev touch adapter=touch verb=act action="multi $*" utc="$(adapter_now)" \
			blocked="uinput-touch 仅 slot 0 单指（P0-3 待补多点）" rc=4
		echo "touch: multi 待 P0-3（uinput-touch 仅单指 slot 0）" >&2
		exit 4 ;;
	*)
		echo "touch: 未知 act 子动作 '$sub'" >&2; exit 2 ;;
	esac ;;
teardown)
	if adapter_dry; then echo "[dry-run] touch teardown: 读回无残留虚拟输入（uinput-touch 进程已退出）"; exit 0; fi
	echo "teardown=ok adapter=touch note=uinput-touch is transient (no daemon residue expected)"
	exit 0 ;;
*)
	echo "touch: 未知子命令 '$SUB'" >&2; usage >&2; exit 2 ;;
esac
