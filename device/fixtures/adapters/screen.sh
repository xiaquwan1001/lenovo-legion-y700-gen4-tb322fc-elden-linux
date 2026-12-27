#!/bin/bash
# screen.sh — 屏态终态适配器（统一熄屏/挂起 + 读回；薄封装 device-ctl）
#
# 为什么：夹具收尾必须在 restore 之后显式熄屏（idle-delay=0 永不自动熄屏），并读回
# drm_dpms=Off / bl_power=4 作为终态证据（2026-12-26 夜亮屏过夜事故）。
#
# 用法：
#   screen.sh [--dry-run] probe
#   screen.sh [--dry-run] blank [NAME] [--timeout N]    # 会话总线 ScreenSaver.SetActive(true) + 读回
#   screen.sh [--dry-run] suspend [NAME] [--timeout N]  # systemctl suspend + suspend_stats 增量读回
#   screen.sh [--dry-run] status [NAME]                 # 只读屏态读回
#   screen.sh [--dry-run] teardown                      # 无操作（restore adapter teardown 兜底）
#
# 证据：blank/suspend → $FIXTURE_OUT/restore/screen-teardown[-NAME].txt
#        （readback-restore.sh 全字段 + blanked/method/screen_off 或 suspend_* 行）
#       status → $FIXTURE_OUT/effects/screen-status[-NAME].txt
# 退出码：0 已熄屏/挂起成功增量；1 未达终态；2 用法；4 BLOCKED（设备不可达/总线不可用/不可挂起）。
# 设备侧脚本一律整文件 put 到 /tmp 再 `sh` 执行（禁 ssh 'cat >'，#800）；不写死个人家目录/序列号。
set -u
. "$(dirname "$0")/_common.sh"

usage() {
	adapter_usage "$0" 2 20
}

if [ "${1:-}" = "--dry-run" ]; then FIXTURE_DRY=1; shift; fi
SUB=${1:-}
[ -n "$SUB" ] || { usage >&2; exit 2; }
shift || true

case "$SUB" in
-h|--help|help) usage; exit 0 ;;
esac

TMP_SCREEN=/tmp/fixture-screen-teardown.sh
TMP_READBACK=/tmp/fixture-readback-restore.sh
DEV_SCRIPT=$FIXTURE_ROOT/device/screen-teardown.sh
RB_SCRIPT=$FIXTURE_ROOT/device/readback-restore.sh

suffix() { # suffix <name> -> "" 或 "-<sanitized>"
	local n=${1:-}
	[ -n "$n" ] || { printf ''; return 0; }
	printf -- '-%s' "$(printf '%s' "$n" | tr -c 'A-Za-z0-9._-' '_')"
}

upload_scripts() {
	"$DEVICE_CTL" put "$DEV_SCRIPT" "$TMP_SCREEN" --mode 755 || exit 4
	"$DEVICE_CTL" put "$RB_SCRIPT" "$TMP_READBACK" --mode 755 || exit 4
}

# 组合 readback 快照 + 设备侧终态行 -> dest
compose_readback() { # compose_readback <dest> <extra lines file or empty>
	local dest=$1 extra=${2:-}
	mkdir -p "$(dirname "$dest")" || exit 1
	"$DEVICE_CTL" ssh "sh $TMP_READBACK" >"$dest" 2>"$FIXTURE_OUT/logs/screen-readback.stderr"
	local rc=$?
	[ "$rc" = 0 ] || { echo "screen: readback rc=$rc" >&2; exit 4; }
	if [ -n "$extra" ] && [ -s "$extra" ]; then
		printf '# screen-teardown\n' >>"$dest"
		grep -Ev '^(#|$)' "$extra" | grep -E '^[A-Za-z0-9_.-]+=' >>"$dest" || true
	fi
	return 0
}

case "$SUB" in
probe)
	if adapter_dry; then
		echo "[dry-run] screen probe: test -x $DEVICE_CTL; test -f $DEV_SCRIPT; test -f $RB_SCRIPT; $DEVICE_CTL who"
		exit 0
	fi
	for f in "$DEVICE_CTL" "$DEV_SCRIPT" "$RB_SCRIPT"; do
		[ -e "$f" ] || { echo "screen: 缺 $f" >&2; exit 4; }
	done
	[ -x "$DEVICE_CTL" ] || { echo "screen: device-ctl 不可执行：$DEVICE_CTL" >&2; exit 4; }
	who_rc=0
	"$DEVICE_CTL" who >/dev/null 2>&1 || who_rc=$?
	[ "$who_rc" = 0 ] || { echo "screen: 设备不可达（device-ctl who rc=$who_rc）" >&2; exit 4; }
	echo "probe=ok"
	exit 0 ;;
blank)
	name=""; timeout_s=5
	while [ $# -gt 0 ]; do
		case "$1" in
		--timeout) timeout_s=${2:-5}; shift 2 ;;
		*) name=$1; shift ;;
		esac
	done
	adapter_need_out
	dest="$FIXTURE_OUT/restore/screen-teardown$(suffix "$name").txt"
	if adapter_dry; then
		echo "[dry-run] $DEVICE_CTL put $DEV_SCRIPT $TMP_SCREEN --mode 755"
		echo "[dry-run] $DEVICE_CTL ssh 'sh $TMP_SCREEN blank --timeout $timeout_s' > $dest"
		echo "[dry-run] $DEVICE_CTL put $RB_SCRIPT $TMP_READBACK --mode 755"
		echo "[dry-run] $DEVICE_CTL ssh 'sh $TMP_READBACK' >> $dest"
		exit 0
	fi
	mkdir -p "$FIXTURE_OUT/restore" "$FIXTURE_OUT/logs" || exit 1
	upload_scripts
	tmp="$FIXTURE_OUT/logs/screen-teardown-blank.out"
	"$DEVICE_CTL" ssh "sh $TMP_SCREEN blank --timeout $timeout_s" >"$tmp" 2>"$FIXTURE_OUT/logs/screen-teardown.stderr"
	rc=$?
	compose_readback "$dest" "$tmp"
	if [ "$rc" = 0 ]; then
		echo "screen_teardown=OFF"
		echo "screen_teardown_file=$dest"
		exit 0
	fi
	if [ "$rc" = 4 ]; then
		echo "screen: blank BLOCKED rc=4" >&2
		exit 4
	fi
	echo "screen: blank 后屏仍亮（rc=$rc）" >&2
	exit 1 ;;
suspend)
	name=""; timeout_s=20
	while [ $# -gt 0 ]; do
		case "$1" in
		--timeout) timeout_s=${2:-20}; shift 2 ;;
		*) name=$1; shift ;;
		esac
	done
	adapter_need_out
	dest="$FIXTURE_OUT/restore/screen-teardown$(suffix "$name").txt"
	if adapter_dry; then
		echo "[dry-run] $DEVICE_CTL put $DEV_SCRIPT $TMP_SCREEN --mode 755"
		echo "[dry-run] $DEVICE_CTL ssh 'sh $TMP_SCREEN suspend --timeout $timeout_s' > $dest"
		echo "[dry-run] $DEVICE_CTL put $RB_SCRIPT $TMP_READBACK --mode 755"
		echo "[dry-run] $DEVICE_CTL ssh 'sh $TMP_READBACK' >> $dest"
		exit 0
	fi
	mkdir -p "$FIXTURE_OUT/restore" "$FIXTURE_OUT/logs" || exit 1
	upload_scripts
	tmp="$FIXTURE_OUT/logs/screen-teardown-suspend.out"
	"$DEVICE_CTL" ssh "sh $TMP_SCREEN suspend --timeout $timeout_s" >"$tmp" 2>"$FIXTURE_OUT/logs/screen-teardown.stderr"
	rc=$?
	compose_readback "$dest" "$tmp"
	if [ "$rc" = 0 ]; then
		echo "screen_teardown=SUSPENDED"
		echo "screen_teardown_file=$dest"
		exit 0
	fi
	if [ "$rc" = 4 ]; then
		echo "screen: suspend BLOCKED rc=4" >&2
		exit 4
	fi
	echo "screen: suspend 未达成功增量（rc=$rc）" >&2
	exit 1 ;;
status)
	name=${1:-}
	adapter_need_out
	dest="$FIXTURE_OUT/effects/screen-status$(suffix "$name").txt"
	if adapter_dry; then
		echo "[dry-run] $DEVICE_CTL put $RB_SCRIPT $TMP_READBACK --mode 755"
		echo "[dry-run] $DEVICE_CTL ssh 'sh $TMP_READBACK' > $dest"
		exit 0
	fi
	mkdir -p "$FIXTURE_OUT/effects" "$FIXTURE_OUT/logs" || exit 1
	"$DEVICE_CTL" put "$RB_SCRIPT" "$TMP_READBACK" --mode 755 || exit 4
	"$DEVICE_CTL" ssh "sh $TMP_READBACK" >"$dest" 2>"$FIXTURE_OUT/logs/screen-status.stderr"
	rc=$?
	[ "$rc" = 0 ] || { echo "screen: status rc=$rc" >&2; exit 4; }
	echo "screen_status_file=$dest"
	exit 0 ;;
teardown)
	echo "teardown=ok adapter=screen"
	exit 0 ;;
*)
	echo "screen: 未知子命令 '$SUB'" >&2; usage >&2; exit 2 ;;
esac
