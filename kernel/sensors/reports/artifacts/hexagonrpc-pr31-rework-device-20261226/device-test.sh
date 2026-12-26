#!/usr/bin/env bash
# 宿主侧 wrapper：hexagonrpc PR #31 clean-rework (0caaeaa) 上机 + 畸形 RPC 专项实验
# 用法：
#   bash reports/artifacts/hexagonrpc-pr31-rework-device-20261226/device-test.sh --dry-run [status|snapshot|env-enter|env-verify|prep|attach|malformed|restore|all|env-restore]
#   scripts/device-lock.sh -w 7200 bash reports/artifacts/hexagonrpc-pr31-rework-device-20261226/device-test.sh --apply <phase>
# 缺省 --dry-run；只打印计划、不碰设备。--apply 才执行；脚本会自行套 device-lock。
# 推荐分阶段：snapshot -> env-enter（disable sensorspd + 重启 + 校验新 boot）-> all（prep/attach/malformed/restore）-> env-restore（恢复生产基线 enabled/active）
# 注意：设备 /tmp 在重启后清空；env-enter/env-restore 的 reboot_and_wait_new_boot 之后会重新 put 设备侧脚本。
set -uo pipefail

DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$DIR/../../../../.." && pwd)
OUT="$ROOT/device/out/hexagonrpc-pr31-rework-20261226"
BIN="$OUT/hexagonrpcd-patched.static"
TESTBIN="$OUT/test_overlay.aarch64.static"
TESTAPPSBIN="$OUT/test_apps_std.aarch64.static"
MALBIN="$OUT/test_listener_malformed.aarch64.static"
DEVSCR="$DIR/device-device.sh"
BK=/var/lib/hrpcd-pr31-rework-20261226
SNAP=/var/lib/hrpcd-pr31-rework-20261226-snapshot

APPLY=0
PHASE=all
for arg in "$@"; do
	case "$arg" in
	--apply) APPLY=1 ;;
	--dry-run) APPLY=0 ;;
	status|snapshot|env-enter|env-verify|prep|attach|malformed|restore|all|env-restore) PHASE=$arg ;;
	-h|--help) sed -n '1,9p' "$0"; exit 0 ;;
	*) echo "unknown arg: $arg" >&2; exit 2 ;;
	esac
done

for f in "$BIN" "$TESTBIN" "$TESTAPPSBIN" "$MALBIN" "$DEVSCR"; do
	[ -f "$f" ] || { echo "missing $f; run host prep first" >&2; exit 2; }
done
NEW_SHA=$(sha256sum "$BIN" | cut -d' ' -f1)
TEST_SHA=$(sha256sum "$TESTBIN" | cut -d' ' -f1)
TESTAPPS_SHA=$(sha256sum "$TESTAPPSBIN" | cut -d' ' -f1)
MAL_SHA=$(sha256sum "$MALBIN" | cut -d' ' -f1)
# device-ctl ssh 默认 S_TIMEOUT=10s；attach 含 12s 等待 + sync 最长 180s，baseline-verify 可能等 iio 240s
export S_TIMEOUT=${S_TIMEOUT:-360}
REBOOT_WAIT=${REBOOT_WAIT:-900}

if [ "$APPLY" != 1 ]; then
	echo "== dry-run: hexagonrpc PR #31 clean-rework (0caaeaa) device test wrapper =="
	echo "phase=$PHASE (no device access; pass --apply to execute under device-lock)"
	echo "local_binary=$BIN sha256=$NEW_SHA"
	echo "local_test=$TESTBIN sha256=$TEST_SHA"
	echo "local_test_apps=$TESTAPPSBIN sha256=$TESTAPPS_SHA"
	echo "local_malformed=$MALBIN sha256=$MAL_SHA"
	echo "device_script=$DEVSCR sha256=$(sha256sum "$DEVSCR" | cut -d' ' -f1)"
	echo "device_dirs: BK=$BK SNAP=$SNAP"
	echo "-- sequence --"
	case "$PHASE" in
	status)
		echo "put $DEVSCR -> /tmp/hrpcd-pr31-device-test.sh"
		echo "device status (read-only)"
		;;
	snapshot)
		echo "put $DEVSCR -> /tmp/hrpcd-pr31-device-test.sh"
		echo "device snapshot (read-only state capture: binary/-R manifest+tar/overlay tar/journal -> $SNAP)"
		echo "get $SNAP/{state.env,state.txt,bin.sha,root-manifest.sha256,overlay.tar,root.tar,boot-id.pre,uts.pre} -> runs/<ts>/"
		;;
	env-enter)
		echo "put $DEVSCR -> /tmp/hrpcd-pr31-device-test.sh"
		echo "require $SNAP snapshot; device baseline-enter: disable+stop elden-sensorspd, require hexagonrpcd* masked"
		echo "reboot device via ssh sync; systemctl reboot; wait new boot_id <= ${REBOOT_WAIT}s"
		echo "re-put $DEVSCR -> /tmp/hrpcd-pr31-device-test.sh (device /tmp is cleared on reboot)"
		echo "device baseline-verify: new boot_id != pre, kernel unchanged, sensorspd disabled/inactive, hexagonrpcd* masked, remoteproc0 running, /dev/fastrpc-adsp present, journal=0, wait iio-sensor-proxy inactive (<=240s)"
		;;
	env-verify)
		echo "put $DEVSCR -> /tmp/hrpcd-pr31-device-test.sh"
		echo "device baseline-verify resume (new boot_id != pre, kernel unchanged, sensorspd disabled/inactive, hexagonrpcd* masked, remoteproc0 running, /dev/fastrpc-adsp present, journal=0, wait iio-sensor-proxy inactive <=240s)"
		;;
	prep)
		echo "put $DEVSCR -> /tmp/hrpcd-pr31-device-test.sh"
		echo "device prep (fresh-boot + snapshot gate; backup binary/overlay/two -R files; root manifest; empty overlay)"
		echo "device-ctl put $BIN /usr/local/bin/hexagonrpcd-patched --mode 755"
		echo "device prep-verify EXPECT_NEW_SHA=$NEW_SHA"
		echo "device-ctl put $TESTBIN /tmp/hrpcd-test_overlay --mode 755; run /tmp/hrpcd-test_overlay (expect rc=0)"
		echo "device-ctl put $TESTAPPSBIN /tmp/hrpcd-test_apps_std --mode 755; run /tmp/hrpcd-test_apps_std (expect rc=0)"
		;;
	attach)
		echo "device attach (start elden-sensorspd once; wait 12s; check service/journal/overlay/sensors)"
		echo "expected: overlay at <ovl>/persist/sensors/... (cam_registry_dump>0, parsed_file_list.csv>0, registry/DIR=3B, registry/sns_reg_version=9B, >=1 undeclared registry file), 3 sensor props true, accelerometer >=1, absent-string counts=0, NRestarts=0, failed=0"
		echo "get /tmp/hrpcd-overlay-after.tar + journal + ssccli logs -> runs/<ts>/"
		;;
	malformed)
		echo "device-ctl put $MALBIN /tmp/hrpcd-test_listener_malformed --mode 755"
		echo "device malformed: run 23-case listener matrix + 2 diagnostic probes (aarch64 static, 0caaeaa listener.c + stub transport); then check service healthy (same PID, NRestarts=0, failed=0, active, journal counterexample/anomaly/Refusing counts=0, 3 sensor props true, accelerometer >=1); get logs -> runs/<ts>/"
		;;
	restore)
		echo "device restore (stop services; restore binary/-R files/overlay; verify -R manifest and test baseline disabled/inactive; clean backup/test temp; keep $SNAP)"
		;;
	all)
		echo "prep -> attach -> malformed -> restore (auto restore on failure if $BK exists)"
		;;
	env-restore)
		echo "device baseline-restore: enable elden-sensorspd if snapshot originally enabled; require $BK absent"
		echo "reboot device; wait new boot_id <= ${REBOOT_WAIT}s"
		echo "re-put $DEVSCR -> /tmp/hrpcd-pr31-device-test.sh (device /tmp is cleared on reboot)"
		echo "device baseline-restore-verify: sensorspd enabled/active/NRestarts=0, failed=0, binary sha matches snapshot, -R manifest OK, overlay present; remove $SNAP + /tmp temp"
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

# single source for SSH options/TAB; all calls remain inside the held device lock
. "$ROOT/device/scripts/lib-ssh.sh"

device_boot_id() {
	timeout -k 3 12 ssh -n $SSH_OPTS "$TAB" 'cat /proc/sys/kernel/random/boot_id' 2>/dev/null | tr -d '\r\n'
}

reboot_and_wait_new_boot() { # reboot_and_wait_new_boot <old_boot_id> <label>
	local old_boot=$1 label=$2 now t0 elapsed
	say "$label: reboot device (old boot_id=$old_boot, wait <= ${REBOOT_WAIT}s)"
	t0=$(date +%s)
	{
		printf '$ ssh %s sync; systemctl reboot\n' "$TAB"
		timeout -k 5 25 ssh -n $SSH_OPTS "$TAB" 'sync; systemctl reboot'
		echo "reboot_cmd_rc=$?"
	} > "$RUN/reboot-$label.log" 2>&1 || true
	sleep 3
	elapsed=$(( $(date +%s) - t0 ))
	while [ "$elapsed" -lt "$REBOOT_WAIT" ]; do
		now=$(device_boot_id)
		if [ -n "$now" ] && [ "$now" != "$old_boot" ]; then
			elapsed=$(( $(date +%s) - t0 ))
			say "$label: new boot_id=$now (waited ${elapsed}s)"
			return 0
		fi
		sleep 4
		elapsed=$(( $(date +%s) - t0 ))
	done
	say "$label: ERROR no new boot_id within ${REBOOT_WAIT}s (old=$old_boot last=$now)"
	return 1
}

AUTO_RESTORE=0
DID_PREP=0
DID_RESTORE=0
ATTACH_RC=0
MALFORMED_RC=0
RESTORE_RC=0
[ "$PHASE" = all ] && AUTO_RESTORE=1

cleanup_on_exit() {
	local rc=$?
	if [ "$AUTO_RESTORE" = 1 ] && [ "$DID_PREP" = 1 ] && [ "$DID_RESTORE" != 1 ]; then
		say "cleanup: prep/attach/malformed failed (rc=$rc); attempting restore"
		DID_RESTORE=1
		if dctl ssh "test -d $BK" >/dev/null 2>&1; then
			run_log restore-after-failure dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh restore' || true
		else
			say "cleanup: $BK absent; no device changes to restore"
		fi
	fi
	exit "$rc"
}
trap cleanup_on_exit EXIT

run_log who dctl who || exit 1

# upload POSIX device-side helper once
run_log put-device-script dctl put "$DEVSCR" /tmp/hrpcd-pr31-device-test.sh --mode 755 || exit 1

do_status() {
	say "phase status"
	run_log device-status dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh status' || return 1
}

do_snapshot() {
	say "phase snapshot"
	run_log device-snapshot dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh snapshot' || return 1
	for f in state.env state.txt bin.sha root-manifest.sha256 boot-id.pre uts.pre overlay.tar root.tar sensorspd-journal-boot.log; do
		run_log "get-snapshot-$f" dctl get "$SNAP/$f" "$RUN/snapshot-$f" || true
	done
	return 0
}

do_env_enter() {
	say "phase env-enter"
	run_log snapshot-check dctl ssh "test -d $SNAP && test -f $SNAP/boot-id.pre" || return 1
	run_log baseline-enter dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh baseline-enter' || return 1
	run_log get-enter-boot-id dctl get "$SNAP/boot-id.at-enter" "$RUN/boot-id.at-enter" || return 1
	local old_boot
	old_boot=$(tr -d '\r\n' < "$RUN/boot-id.at-enter")
	[ -n "$old_boot" ] || { say "empty at-enter boot id"; return 1; }
	reboot_and_wait_new_boot "$old_boot" env-enter || return 1
	# 设备 /tmp 在重启后清空：跨 reboot 阶段必须重新下发设备侧脚本再调用
	run_log put-device-script-after-reboot dctl put "$DEVSCR" /tmp/hrpcd-pr31-device-test.sh --mode 755 || return 1
	run_log baseline-verify dctl ssh 'WAIT_IIO_SECS=240 sh /tmp/hrpcd-pr31-device-test.sh baseline-verify' || return 1
	run_log get-verified-boot-id dctl get "$SNAP/baseline-verified" "$RUN/boot-id.verified" || true
	return 0
}

do_env_verify() {
	say "phase env-verify"
	run_log snapshot-check dctl ssh "test -d $SNAP && test -f $SNAP/boot-id.pre" || return 1
	run_log baseline-verify dctl ssh 'WAIT_IIO_SECS=240 sh /tmp/hrpcd-pr31-device-test.sh baseline-verify' || return 1
	run_log get-verified-boot-id dctl get "$SNAP/baseline-verified" "$RUN/boot-id.verified" || true
	return 0
}

do_prep() {
	say "phase prep"
	DID_PREP=1
	run_log device-prep dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh prep' || return 1
	run_log deploy-bin dctl put "$BIN" /usr/local/bin/hexagonrpcd-patched --mode 755 || return 1
	run_log prep-verify dctl ssh "EXPECT_NEW_SHA=$NEW_SHA sh /tmp/hrpcd-pr31-device-test.sh prep-verify" || return 1
	# AArch64 static unit tests on device (copy-up + '..' rejection + open-mode/fclose matrix)
	run_log put-testbin dctl put "$TESTBIN" /tmp/hrpcd-test_overlay --mode 755 || return 1
	run_log device-test-overlay dctl ssh 'timeout -k 5 30 /tmp/hrpcd-test_overlay' || return 1
	run_log rm-testbin dctl ssh 'rm -f /tmp/hrpcd-test_overlay' || true
	run_log put-testapps dctl put "$TESTAPPSBIN" /tmp/hrpcd-test_apps_std --mode 755 || return 1
	run_log device-test-apps-std dctl ssh 'timeout -k 5 30 /tmp/hrpcd-test_apps_std' || return 1
	run_log rm-testapps dctl ssh 'rm -f /tmp/hrpcd-test_apps_std' || true
}

do_attach() {
	say "phase attach"
	run_log device-attach dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh attach' || ATTACH_RC=1
	run_log get-overlay-tar dctl get /tmp/hrpcd-overlay-after.tar "$RUN/overlay-after.tar" || true
	run_log get-journal-attach dctl get /tmp/hrpcd-journal-attach.log "$RUN/journal-attach.log" || true
	run_log get-ssccli-log dctl get /tmp/hrpcd-ssccli.log "$RUN/ssccli.log" || true
	return "$ATTACH_RC"
}

do_malformed() {
	say "phase malformed"
	run_log put-malbin dctl put "$MALBIN" /tmp/hrpcd-test_listener_malformed --mode 755 || return 1
	run_log device-malformed dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh malformed' || MALFORMED_RC=1
	for f in main nin0 outbuf-short journal; do
		run_log "get-malformed-$f" dctl get "/tmp/hrpcd-malformed-$f.log" "$RUN/malformed-$f.log" || true
	done
	run_log rm-malbin dctl ssh 'rm -f /tmp/hrpcd-test_listener_malformed' || true
	return "$MALFORMED_RC"
}

do_restore() {
	say "phase restore"
	DID_RESTORE=1
	run_log device-restore dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh restore' || RESTORE_RC=1
	return "$RESTORE_RC"
}

do_env_restore() {
	say "phase env-restore"
	run_log baseline-restore-arm dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh baseline-restore' || return 1
	run_log get-arm-boot-id dctl get "$SNAP/restore-armed.boot-id" "$RUN/restore-armed.boot-id" || return 1
	local old_boot
	old_boot=$(tr -d '\r\n' < "$RUN/restore-armed.boot-id")
	[ -n "$old_boot" ] || { say "empty arm boot id"; return 1; }
	reboot_and_wait_new_boot "$old_boot" env-restore || return 1
	# 设备 /tmp 在重启后清空：env-enter/env-restore 的 reboot_and_wait_new_boot 之后
	# 必须重新 put 设备侧脚本，否则后续 dctl ssh 会找不到 /tmp/hrpcd-pr31-device-test.sh
	# （20261224T113517 实测：baseline-restore-verify 因此失败）。
	run_log put-device-script-after-reboot dctl put "$DEVSCR" /tmp/hrpcd-pr31-device-test.sh --mode 755 || return 1
	run_log baseline-restore-verify dctl ssh 'WAIT_ACTIVE_SECS=90 sh /tmp/hrpcd-pr31-device-test.sh baseline-restore-verify' || return 1
	run_log device-status-after dctl ssh 'sh /tmp/hrpcd-pr31-device-test.sh status' || true
	run_log cleanup-temp dctl ssh 'rm -f /tmp/hrpcd-pr31-device-test.sh /tmp/hrpcd-test_overlay /tmp/hrpcd-test_apps_std /tmp/hrpcd-test_listener_malformed /tmp/hrpcd-overlay-after.tar /tmp/hrpcd-journal-attach.log /tmp/hrpcd-ssccli.log /tmp/hrpcd-ssccli-after.log /tmp/hrpcd-malformed-main.log /tmp/hrpcd-malformed-nin0.log /tmp/hrpcd-malformed-outbuf-short.log /tmp/hrpcd-malformed-journal.log' || true
	return 0
}

case "$PHASE" in
status)
	do_status || exit 1
	;;
snapshot)
	do_snapshot || exit 1
	;;
env-enter)
	do_env_enter || exit 1
	;;
env-verify)
	do_env_verify || exit 1
	;;
prep)
	do_prep || exit 1
	;;
attach)
	do_attach || exit 1
	;;
malformed)
	do_malformed || exit 1
	;;
restore)
	do_restore || exit 1
	;;
all)
	do_prep || exit 1
	do_attach || true
	do_malformed || true
	do_restore || true
	[ "$ATTACH_RC" = 0 ] && [ "$MALFORMED_RC" = 0 ] && [ "$RESTORE_RC" = 0 ] || exit 1
	;;
env-restore)
	do_env_restore || exit 1
	;;
esac

say "DONE phase=$PHASE attach_rc=$ATTACH_RC malformed_rc=$MALFORMED_RC restore_rc=$RESTORE_RC run=$RUN"
exit 0
