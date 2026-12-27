#!/bin/bash
# fixture-screen-teardown.sh — 主题夹具收尾统一屏态终态（壳脚本夹具复用）
#
# 为什么：2026-12-26 夜夹具收尾后显示器留在亮屏过夜（idle-delay=0 永不自动熄屏）⇒ 掉电
# boot-loop。凡是会点亮/切换屏幕或长时间占用设备会话的设备侧夹具，在 restore 之后必须调用本
# 入口：显式熄屏（或挂起成功增量）并读回 drm_dpms=Off / bl_power=4 才算收尾。
#
# 用法（在夹具 restore 之后调用；设备锁由本入口自取，嵌套在 device-lock 下不自锁）：
#   device/scripts/fixture-screen-teardown.sh --out DIR [--name NAME]
#   device/scripts/fixture-screen-teardown.sh --out DIR --mode suspend
#   device/scripts/fixture-screen-teardown.sh --out DIR --mode na --reason "QEMU host-only 无面板"
#   device/scripts/fixture-screen-teardown.sh --dry-run --out DIR
#
# 参数：
#   --out DIR      证据目录（写 DIR/restore/screen-teardown[-NAME].txt 与 DIR/logs/screen-teardown*）
#   --name NAME    可选后缀（同一夹具多次收尾时区分）
#   --mode MODE    blank（默认）| suspend | na
#   --reason TEXT  na 原因（mode=na 必填，写清为什么没有 Linux 面板）
#   --timeout N    熄屏/挂起等待秒数（默认 5/20）
#   --dry-run      只打印计划，不取锁、不连设备
#
# 退出码：0 已熄屏（或 suspend 成功增量，或 na 已记录）；1 屏仍亮/无增量；4 BLOCKED。
# stdout：`screen_teardown=PASS|FAIL|BLOCKED|N/A` + 读回读数（KEY=VALUE）。
# 环境：DEVICE_LOCK_HELD / TAB / LOCK_WAIT（lib-device-lock.sh 口径）。
set -uo pipefail

SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
ADAPTER=$ROOT/device/fixtures/adapters/screen.sh
ASSERT_LIB=$ROOT/device/fixtures/asserts/assert_lib.py

usage() { sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; }

OUT=""
NAME=""
MODE="blank"
REASON=""
TIMEOUT=""
DRY=0

while [ $# -gt 0 ]; do
	case "$1" in
	--out) OUT=${2:-}; shift 2 ;;
	--out=*) OUT=${1#*=}; shift ;;
	--name) NAME=${2:-}; shift 2 ;;
	--name=*) NAME=${1#*=}; shift ;;
	--mode) MODE=${2:-}; shift 2 ;;
	--mode=*) MODE=${1#*=}; shift ;;
	--reason) REASON=${2:-}; shift 2 ;;
	--reason=*) REASON=${1#*=}; shift ;;
	--timeout) TIMEOUT=${2:-}; shift 2 ;;
	--timeout=*) TIMEOUT=${1#*=}; shift ;;
	--dry-run) DRY=1; shift ;;
	-h|--help) usage; exit 0 ;;
	*) echo "fixture-screen-teardown: 未知参数 $1" >&2; usage >&2; exit 2 ;;
	esac
done

[ -n "$OUT" ] || { echo "fixture-screen-teardown: 需要 --out DIR" >&2; exit 2; }
case "$MODE" in
blank|suspend) ;;
na) [ -n "$REASON" ] || { echo "fixture-screen-teardown: --mode na 需要 --reason（写清无面板原因）" >&2; exit 2; } ;;
*) echo "fixture-screen-teardown: --mode 只支持 blank|suspend|na" >&2; exit 2 ;;
esac

if [ "$MODE" = "na" ]; then
	printf 'screen_teardown=N/A\n'
	printf 'screen_teardown_reason=%s\n' "$REASON"
	exit 0
fi

sub=$MODE
[ -n "$TIMEOUT" ] || { [ "$MODE" = "suspend" ] && TIMEOUT=20 || TIMEOUT=5; }
name_args=()
[ -n "$NAME" ] && name_args=("$NAME")

if [ "$DRY" = 1 ]; then
	echo "[dry-run] $SELF: $ADAPTER $sub ${name_args[*]:-} --timeout $TIMEOUT"
	echo "[dry-run] $SELF: python3 $ASSERT_LIB display_off --file restore/screen-teardown${NAME:+-$NAME}.txt"
	exit 0
fi

# 设备锁：嵌套在 device-lock 下不自锁；否则自取（路径只由 lib-device-lock.sh 计算）
. "$ROOT/device/scripts/lib-device-lock.sh"
device_lock_acquire

mkdir -p "$OUT/restore" "$OUT/logs" || { echo "fixture-screen-teardown: 建不了 $OUT" >&2; exit 1; }
export FIXTURE_OUT="$OUT"
export FIXTURE_PHASE=restore
export FIXTURE_OUT_SUBDIR=restore

"$ADAPTER" "$sub" "${name_args[@]}" --timeout "$TIMEOUT"
rc=$?
if [ "$rc" != 0 ]; then
	if [ "$rc" = 4 ]; then
		echo "screen_teardown=BLOCKED"
		exit 4
	fi
	echo "screen_teardown=FAIL"
	echo "screen_teardown_reason=adapter_${sub}_rc${rc}"
	exit 1
fi

file="restore/screen-teardown${NAME:+-$NAME}.txt"
assert_args=(display_off --file "$file")
[ "$MODE" = "suspend" ] && assert_args+=(--mode suspend)
out=$(FIXTURE_OUT="$OUT" python3 "$ASSERT_LIB" "${assert_args[@]}" 2>&1)
rc=$?
printf '%s\n' "$out"
if [ "$rc" = 0 ]; then
	echo "screen_teardown=PASS"
	exit 0
fi
[ "$rc" = 4 ] && { echo "screen_teardown=BLOCKED"; exit 4; }
echo "screen_teardown=FAIL"
echo "screen_teardown_reason=display_off_rc${rc}"
exit 1
