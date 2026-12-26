#!/bin/bash
# fixture-run.sh — 夹具平台薄入口（host-only；只编排，不内联 ssh/scp/adb/fastboot）
#
# 用法：
#   device/scripts/fixture-run.sh <scene> [--tag T] [--allow-input] [--yes]
#                                 [--dry-run] [--layer L0..L4] [--max-fail N]
#   device/scripts/fixture-run.sh --selftest
#   device/scripts/fixture-run.sh --validate-only <scene>...
#
# 流程（对应 device/drafts/fixture-platform-runner-20261226.md §3）：
#   1. 预校验场景 DSL（rc=2 时不取锁、不建目录、不碰设备）
#   2. 真实执行：取 device-lock（lib-device-lock.sh 的唯一路径口径）→ export
#      DEVICE_LOCK_HELD=1 让被调 device-ctl/atspi-probe 继承同一把锁而**不自锁**
#   3. mkdir -p "$OUT"/{inputs,effects,negative,restore,logs}
#   4. 转 python3 device/fixtures/runner/fixture_runner.py，退出码原样透传
#
# --dry-run 不取锁、不建证据目录、不执行任何命令（只打印将执行的命令，rc=0）。
# --allow-input/--yes 由 runner 在**任何设备访问之前**判：缺确认 rc=3（summary=BLOCKED）。
# 证据目录：FIXTURE_OUT 可覆盖；缺省 <repo>/device/reports/artifacts/<fixture>-<UTC>。
# 环境：TAB/DEVICE_LOCK/LOCK_WAIT/FIXTURE_ROOT/FIXTURE_ADAPTER_DIR/FIXTURE_DEVICE_CTL
#       FIXTURE_ACT_TIMEOUT/FIXTURE_ASSERT_TIMEOUT/FIXTURE_SCENE_TIMEOUT/FIXTURE_MAX_FAIL
set -uo pipefail

SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
FIXTURE_ROOT=${FIXTURE_ROOT:-$ROOT/device/fixtures}
RUNNER=$FIXTURE_ROOT/runner/fixture_runner.py

usage() {
	sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'
}

if [ ! -f "$RUNNER" ]; then
	echo "fixture-run: 缺 runner：$RUNNER" >&2
	exit 2
fi

for _a in "$@"; do
	case "$_a" in
	--selftest)
		# 离线自测：直接交 runner（不取锁、不建仓库内证据目录、不碰设备）
		exec python3 "$RUNNER" --selftest ;;
	-h|--help)
		usage; exit 0 ;;
	--validate-only)
		exec python3 "$RUNNER" "$@" ;;
	esac
done

SCENE=""
OUT=""
DRY=0
RUNNER_ARGS=()
while [ $# -gt 0 ]; do
	case "$1" in
	--dry-run)
		DRY=1; RUNNER_ARGS+=("$1") ;;
	--out)
		[ $# -ge 2 ] || { echo "fixture-run: --out 缺值" >&2; exit 2; }
		OUT=$2; RUNNER_ARGS+=("$1" "$2"); shift ;;
	--tag|--layer|--max-fail|--blocked-reason)
		[ $# -ge 2 ] || { echo "fixture-run: $1 缺值" >&2; exit 2; }
		RUNNER_ARGS+=("$1" "$2"); shift ;;
	--allow-input|--yes)
		RUNNER_ARGS+=("$1") ;;
	-*)
		echo "fixture-run: 未知选项 '$1'（--help）" >&2; exit 2 ;;
	*)
		if [ -n "$SCENE" ]; then
			echo "fixture-run: 只接受 1 个场景（多余参数 '$1'）" >&2; exit 2
		fi
		SCENE=$1; RUNNER_ARGS+=("$1") ;;
	esac
	shift
done

if [ -z "$SCENE" ]; then
	echo "fixture-run: 需要场景文件（或 --selftest / --validate-only）" >&2
	usage >&2
	exit 2
fi

# 先做 DSL 预校验：坏 DSL 在取锁/建目录/任何设备访问之前就 rc=2（VALID 行吞掉，报错保留 stderr）
if ! python3 "$RUNNER" --validate-only "$SCENE" >/dev/null; then
	exit 2
fi

FIX=$(awk '!/^[[:space:]]*#/ && $1=="fixture" {print $2; exit}' "$SCENE" 2>/dev/null)
[ -n "$FIX" ] || FIX=fixture
UTC=$(date -u +%Y%m%dT%H%M%SZ)
if [ -z "$OUT" ]; then
	OUT=${FIXTURE_OUT:-$ROOT/device/reports/artifacts/$FIX-$UTC}
fi

if [ "$DRY" = 1 ]; then
	# 不取锁、不建目录、不执行
	python3 "$RUNNER" "${RUNNER_ARGS[@]}" --out "$OUT"
	exit $?
fi

# 设备串行锁：路径只由 lib-device-lock.sh 的 device_lock_path() 计算（#834）。
# 这里不直接调用 device_lock_acquire()：它在等锁失败时 exit 1，而草案要求 rc=4 BLOCKED；
# 锁语义（fd 9 持有到进程退出 + DEVICE_LOCK_HELD=1 继承）与 lib 完全一致。
. "$ROOT/device/scripts/lib-device-lock.sh"
LOCK=$(device_lock_path)
export DEVICE_LOCK="$LOCK"
if [ "${DEVICE_LOCK_HELD:-0}" != 1 ]; then
	exec 9>>"$LOCK"
	if ! flock -w "${LOCK_WAIT:-300}" 9; then
		echo "fixture-run: device busy — lock timeout (${LOCK_WAIT:-300}s) on $LOCK" >&2
		python3 "$RUNNER" "${RUNNER_ARGS[@]}" --out "$OUT" --blocked-reason lock_wait_timeout
		exit 4
	fi
	DEVICE_LOCK_HELD=1
	export DEVICE_LOCK_HELD
fi

mkdir -p "$OUT"/{inputs,effects,negative,restore,logs} || {
	echo "fixture-run: 建不了证据目录 $OUT" >&2
	exit 1
}

python3 "$RUNNER" "${RUNNER_ARGS[@]}" --out "$OUT"
exit $?
