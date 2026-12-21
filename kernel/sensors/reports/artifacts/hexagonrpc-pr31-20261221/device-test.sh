#!/usr/bin/env bash
# 宿主侧 wrapper：hexagonrpc PR #31 (7eeb885) 上机实验
# 用法：
#   bash reports/artifacts/hexagonrpc-pr31-20261221/device-test.sh --dry-run [prep|attach|restore|all]
#   scripts/device-lock.sh bash reports/artifacts/hexagonrpc-pr31-20261221/device-test.sh --apply [prep|attach|restore|all]
# 缺省 --dry-run；只打印计划、不碰设备。--apply 才执行；脚本会自行套 device-lock。
set -uo pipefail

DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$DIR/../../../../.." && pwd)
OUT="$ROOT/device/out/hexagonrpc-pr31-20261221"
BIN="$OUT/hexagonrpcd-patched.static"
TESTBIN="$OUT/test_overlay.aarch64.static"
DEVSCR="$DIR/device-device.sh"

APPLY=0
PHASE=all
for arg in "$@"; do
	case "$arg" in
	--apply) APPLY=1 ;;
	--dry-run) APPLY=0 ;;
	prep|attach|restore|all) PHASE=$arg ;;
	-h|--help) sed -n '1,8p' "$0"; exit 0 ;;
	*) echo "unknown arg: $arg" >&2; exit 2 ;;
	esac
done

[ -f "$BIN" ] || { echo "missing $BIN; run host prep first" >&2; exit 2; }
[ -f "$TESTBIN" ] || { echo "missing $TESTBIN; run host prep first" >&2; exit 2; }
[ -f "$DEVSCR" ] || { echo "missing $DEVSCR" >&2; exit 2; }
NEW_SHA=$(sha256sum "$BIN" | cut -d' ' -f1)
TEST_SHA=$(sha256sum "$TESTBIN" | cut -d' ' -f1)
# device-ctl ssh 默认 S_TIMEOUT=10s；attach 含 12s 等待 + sensorproxy-sync 最长 180s
export S_TIMEOUT=${S_TIMEOUT:-300}

if [ "$APPLY" != 1 ]; then
	echo "== dry-run: hexagonrpc PR #31 (7eeb885) device test wrapper =="
	echo "phase=$PHASE (no device access; pass --apply to execute under device-lock)"
	echo "local_binary=$BIN sha256=$NEW_SHA"
	echo "local_test=$TESTBIN sha256=$TEST_SHA"
	echo "device_script=$DEVSCR sha256=$(sha256sum "$DEVSCR" | cut -d' ' -f1)"
	echo "-- sequence --"
	echo "put $DEVSCR -> /tmp/hrpcd-pr31-device-test.sh"
	case "$PHASE" in
	prep|all)
		echo "device prep (preconditions; backup binary/overlay/two -R files; root manifest; empty overlay)"
		echo "device-ctl put $BIN /usr/local/bin/hexagonrpcd-patched --mode 755"
		echo "device prep-verify EXPECT_NEW_SHA=$NEW_SHA"
		echo "device-ctl put $TESTBIN /tmp/hrpcd-test_overlay --mode 755; run /tmp/hrpcd-test_overlay (expect rc=0)"
		;;
	esac
	case "$PHASE" in
	attach|all)
		echo "device attach (start elden-sensorspd once; wait 12s; check service/journal/overlay/sensors)"
		echo "expected: 5 overlay files (DIR=3B, sns_reg_version=9B, 3 files >0), 3 sensor props true, accelerometer >=1, absent-string counts=0, NRestarts=0"
		echo "get /tmp/hrpcd-overlay-after.tar -> runs/<ts>/overlay-after.tar"
		;;
	esac
	case "$PHASE" in
	restore|all)
		echo "device restore (stop services; restore binary/-R files/overlay; verify -R manifest and baseline; clean backup)"
		;;
	esac
	echo "== dry-run OK (nothing touched) =="
	exit 0
fi

if [ "${DEVICE_LOCK_HELD:-0}" != 1 ]; then
	exec "$ROOT/device/scripts/device-lock.sh" "${BASH_SOURCE[0]}" --apply "$PHASE"
fi

TS=$(date +%Y%m%dT%H%M%S)
RUN="$DIR/runs/$TS"
mkdir -p "$RUN" || exit 1
LOG="$RUN/host.log"
: > "$LOG"
say() { printf '== %s\n' "$*" | tee -a "$LOG"; }
run_log() { # run_log <name> <cmd...>
	local name=$1; shift
	say "$name: $*"
	{ printf '$ %s\n' "$*"; "$@"; } > "$RUN/$name.log" 2>&1
	local rc=$?
	printf 'rc=%s log=%s\n' "$rc" "$RUN/$name.log" | tee -a "$LOG"
	return $rc
}
dctl() { "$ROOT/device/scripts/device-ctl" "$@"; }

AUTO_RESTORE=0
DID_PREP=0
DID_RESTORE=0
ATTACH_RC=0
RESTORE_RC=0
[ "$PHASE" = all ] && AUTO_RESTORE=1

cleanup_on_exit() {
	local rc=$?
	if [ "$AUTO_RESTORE" = 1 ] && [ "$DID_PREP" = 1 ] && [ "$DID_RESTORE" != 1 ]; then
		say "cleanup: attach/prep failed (rc=$rc); attempting restore"
		DID_RESTORE=1
		run_log restore-after-failure dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh restore' || true
	fi
	exit "$rc"
}
trap cleanup_on_exit EXIT

run_log who dctl who || exit 1

# upload POSIX device-side helper once
run_log put-device-script dctl put "$DEVSCR" /tmp/hrpcd-pr31-device-test.sh --mode 755 || exit 1

do_prep() {
	say "phase prep"
	run_log device-prep dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh prep' || return 1
	DID_PREP=1
	run_log deploy-bin dctl put "$BIN" /usr/local/bin/hexagonrpcd-patched --mode 755 || return 1
	run_log prep-verify dctl ssh "EXPECT_NEW_SHA=$NEW_SHA sh /tmp/hrpcd-pr31-device-test.sh prep-verify" || return 1
	# AArch64 static unit test on device (exercises copy-up + '..' rejection via the device-side binary)
	run_log put-testbin dctl put "$TESTBIN" /tmp/hrpcd-test_overlay --mode 755 || return 1
	run_log device-test-overlay dctl ssh 'timeout -k 5 30 /tmp/hrpcd-test_overlay' || return 1
	run_log rm-testbin dctl ssh 'rm -f /tmp/hrpcd-test_overlay' || true
}

do_attach() {
	say "phase attach"
	run_log device-attach dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh attach' || ATTACH_RC=1
	run_log get-overlay-tar dctl get /tmp/hrpcd-overlay-after.tar "$RUN/overlay-after.tar" || true
	return "$ATTACH_RC"
}

do_restore() {
	say "phase restore"
	DID_RESTORE=1
	run_log device-restore dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh restore' || RESTORE_RC=1
	return "$RESTORE_RC"
}

case "$PHASE" in
prep)
	do_prep || exit 1
	;;
attach)
	do_attach || exit 1
	;;
restore)
	do_restore || exit 1
	;;
all)
	do_prep || exit 1
	do_attach || true
	do_restore || true
	[ "$ATTACH_RC" = 0 ] && [ "$RESTORE_RC" = 0 ] || exit 1
	;;
esac

say "DONE phase=$PHASE attach_rc=$ATTACH_RC restore_rc=$RESTORE_RC run=$RUN"
exit 0
