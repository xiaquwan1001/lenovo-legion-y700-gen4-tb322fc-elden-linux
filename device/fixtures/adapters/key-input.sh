#!/bin/bash
# key-input.sh — 键盘/电源键夹具适配器（P1 骨架；已有 ydotool key 走 device-ctl key）
#
# 用法：
#   key-input.sh [--dry-run] probe
#   key-input.sh [--dry-run] act key <space|back|enter|esc|tab|KEYCODE>   # 复用 device-ctl key（ydotool）
#   key-input.sh [--dry-run] act combo <ctrl+a>                          # 待 P1：待补键码表/uhid
#   key-input.sh [--dry-run] act power [hold_ms]                         # 待 P1：独立 KEY_POWER uinput 工具
#   key-input.sh [--dry-run] teardown
#
# 待补件（草案 §5.2）：uhid 键盘小工具、KEY_POWER uinput 工具、组合键解析。
# 退出码：0 成功；1 执行失败；2 用法；4 BLOCKED（前置/工具未就绪）。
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

case "$SUB" in
-h|--help|help) usage; exit 0 ;;
probe)
	if adapter_dry; then
		echo "[dry-run] key-input probe: $DEVICE_CTL who; $DEVICE_CTL ssh 'test -w /dev/uinput && test -w /dev/uhid'"
		exit 0
	fi
	[ -x "$DEVICE_CTL" ] || { echo "key-input: device-ctl 不可执行：$DEVICE_CTL" >&2; exit 4; }
	who_rc=0
	"$DEVICE_CTL" who >/dev/null 2>&1 || who_rc=$?
	[ "$who_rc" = 0 ] || { echo "key-input: 设备不可达（device-ctl who rc=$who_rc）" >&2; exit 4; }
	cap_rc=0
	"$DEVICE_CTL" ssh "test -w /dev/uinput && test -w /dev/uhid" >/dev/null 2>&1 || cap_rc=$?
	printf 'device_ctl=%s\nwho_rc=%d\nuinput_uhid_writable_rc=%d\n' "$DEVICE_CTL" "$who_rc" "$cap_rc"
	[ "$cap_rc" = 0 ] || echo "note=/dev/uinput 或 /dev/uhid 不可写（或不存在）"
	echo "probe=ok note=key-power/uhid pending P1-1"
	exit 0 ;;
act)
	sub=${1:-}
	[ -n "$sub" ] || { echo "key-input: act 需要 key|combo|power" >&2; exit 2; }
	shift || true
	case "$sub" in
	key)
		[ $# -eq 1 ] || { echo "key-input: act key <name|KEYCODE>" >&2; exit 2; }
		if adapter_dry; then echo "[dry-run] $DEVICE_CTL key $1"; exit 0; fi
		out=$("$DEVICE_CTL" key "$1" 2>&1); rc=$?
		write_ev key adapter=key-input verb=act action="key $1" utc="$(adapter_now)" \
			device_type="ydotool(via device-ctl key)" cmd="$DEVICE_CTL key $1" rc="$rc" output="$out"
		[ -n "$out" ] && printf '%s\n' "$out"
		exit "$rc" ;;
	combo)
		if adapter_dry; then echo "[dry-run] key-input combo $*  # 待 P1-1 键码表/uhid"; exit 0; fi
		write_ev key adapter=key-input verb=act action="combo $*" utc="$(adapter_now)" \
			blocked="组合键/uhid 键盘待 P1-1" rc=4
		echo "key-input: combo 待 P1-1" >&2
		exit 4 ;;
	power)
		if adapter_dry; then echo "[dry-run] key-input power ${1:-800}  # 待 P1-1 独立 KEY_POWER uinput"; exit 0; fi
		write_ev key adapter=key-input verb=act action="power ${1:-800}" utc="$(adapter_now)" \
			blocked="KEY_POWER uinput 工具待 P1-1（uinput-touch 只带 BTN_TOUCH）" rc=4
		echo "key-input: power 待 P1-1（需独立 KEY_POWER uinput 工具）" >&2
		exit 4 ;;
	*)
		echo "key-input: 未知 act 子动作 '$sub'" >&2; exit 2 ;;
	esac ;;
teardown)
	if adapter_dry; then echo "[dry-run] key-input teardown"; exit 0; fi
	echo "teardown=ok adapter=key-input note=ydotool/uinput transient"
	exit 0 ;;
*)
	echo "key-input: 未知子命令 '$SUB'" >&2; usage >&2; exit 2 ;;
esac
