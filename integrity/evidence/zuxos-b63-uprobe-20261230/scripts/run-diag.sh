#!/bin/bash
# Host-side driver (attempt3): ZUXOS (slot a) zero-write read-only ROOT/TRACEFS diagnostic
# after attempt2 showed su absent and `adb root` refused. No launch, no uprobe, no config write.
# Collects why root is unavailable (verity/KSU module/proc), tracefs permissions, lib sha via
# explicit path, .sealing_reports reachability, dmesg permission, then switches back to Linux.
set -uo pipefail
ROOT=/home/xuqianhui/y700-elden
CTL="$ROOT/device/scripts/device-ctl"
EVID="$ROOT/integrity/evidence/zuxos-b63-uprobe-20261230"
SCR="$EVID/scripts"
LOG="$EVID/logs"
RAW="$EVID/raw"
SER=HA2EXB0E
ADB="adb -s $SER"
PKG=com.ProjectMoon.LimbusCompany
TAB=${TAB:-root@192.168.7.1}
COV_SHA=ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4

if [ "${DEVICE_LOCK_HELD:-0}" != 1 ]; then
  echo "[run-diag] re-exec under device-lock.sh (LOCK_WAIT=${LOCK_WAIT:-600})"
  exec env LOCK_WAIT="${LOCK_WAIT:-600}" "$ROOT/device/scripts/device-lock.sh" -w "${LOCK_WAIT:-600}" bash "$0" "$@"
fi
export DEVICE_LOCK_HELD=1
export LOCK_WAIT=600

mkdir -p "$LOG" "$RAW" "$EVID/restore"
{
  echo "diag_start=$(date -u +%FT%TZ)"
  echo "lock=DEVICE_LOCK_HELD=1 pid=$$"
  echo "serial=$SER"
} > "$LOG/00-state.txt"
cat "$LOG/00-state.txt"

step() {
  local name=$1; shift
  echo "=== [$name start $(date -u +%FT%TZ)] ==="
  { "$@" 2>&1; echo "__STEP_RC=$?"; } > "$LOG/$name.log"
  local rc
  rc=$(grep -o '__STEP_RC=[0-9]*' "$LOG/$name.log" | tail -1 | cut -d= -f2)
  echo "[$name done $(date -u +%FT%TZ)] rc=${rc:-?}"
  return "${rc:-1}"
}
adb_shell() { timeout 40 $ADB shell "$@" 2>&1 | tr -d '\r'; }

step 01-preflight bash "$SCR/preflight.sh" || { echo "HALT: preflight failed"; exit 1; }

echo "=== [02-slot-switch-a $(date -u +%FT%TZ)] ==="
SER=$SER timeout 400 bash "$ROOT/device/scripts/slot-switch.sh" a --reboot > "$LOG/02-slot-switch-a.log" 2>&1
SWA_RC=$?
echo "slot_switch_a_rc=$SWA_RC" | tee -a "$LOG/02-slot-switch-a.log"

ON_ZUXOS=0
if timeout 15 $ADB get-state 2>/dev/null | tr -d '\r' | grep -qx device; then
  SLOT_NOW=$(adb_shell getprop ro.boot.slot_suffix)
  echo "after_switch_a: slot_suffix=$SLOT_NOW swa_rc=$SWA_RC" | tee "$RAW/zuxos-state.txt"
  [ "$SLOT_NOW" = "_a" ] && ON_ZUXOS=1
fi
if [ "$ON_ZUXOS" != 1 ]; then
  echo "ABORT: not on ZUXOS"; bash "$SCR/postcheck.sh" > "$LOG/09-postcheck.log" 2>&1 || true; exit 1
fi

echo "=== [03-boot-wait $(date -u +%FT%TZ)] ==="
for i in $(seq 1 80); do
  [ "$(adb_shell getprop sys.boot_completed)" = "1" ] && break
  sleep 3
done
echo "boot_completed=$(adb_shell getprop sys.boot_completed) uptime=$(adb_shell uptime)"
echo "settle 20s to let late boot services (ksud/su overlay) come up..."
sleep 20
adb_shell wm dismiss-keyguard >/dev/null 2>&1 || true

echo "=== [04-diag $(date -u +%FT%TZ)] ==="
CODEPATH=$(adb_shell "pm path $PKG" | head -1 | sed 's/^package://; s|/base.apk$||')
{
  echo "date_utc=$(date -u +%FT%TZ)"
  echo "slot_suffix=$(adb_shell getprop ro.boot.slot_suffix)"
  echo "fingerprint=$(adb_shell getprop ro.build.fingerprint)"
  echo "uptime=$(adb_shell uptime)"
  echo "sys_boot_completed=$(adb_shell getprop sys.boot_completed)"
  echo "build_type=$(adb_shell getprop ro.build.type) build_tags=$(adb_shell getprop ro.build.tags) debuggable=$(adb_shell getprop ro.debuggable)"
  echo "veritymode=$(adb_shell getprop ro.boot.veritymode) verifiedbootstate=$(adb_shell getprop ro.boot.verifiedbootstate) flash_locked=$(adb_shell getprop ro.boot.flash.locked)"
  echo "getenforce=$(adb_shell getenforce) enforce=$(adb_shell 'cat /sys/fs/selinux/enforce')"
  echo "id=$(adb_shell id)"
  echo "self_context=$(adb_shell 'cat /proc/self/attr/current')"
  echo "su_id=$(timeout 30 $ADB shell 'su -c id' 2>&1 | tr -d '\r')"
  echo "su_which=$(timeout 20 $ADB shell 'which su 2>&1; ls -l /system/bin/su /system/bin/ksu /system/xbin/su 2>&1' 2>&1 | tr -d '\r' | tr '\n' '|')"
  echo "data_adb_ls=$(timeout 20 $ADB shell 'ls -ld /data/adb /data/adb/ksu /data/adb/ksud /data/adb/ksu/bin 2>&1' 2>&1 | tr -d '\r' | tr '\n' '|')"
  echo "proc_modules_ksu_count=$(adb_shell 'cat /proc/modules 2>&1 | grep -ic ksu')"
  echo "proc_modules_head=$(adb_shell 'cat /proc/modules 2>&1 | head -3' | tr '\n' '|')"
  echo "pm_ksu_pkgs=$(adb_shell "pm list packages | grep -iE 'ksu|superuser|magisk|kernelsu'" | tr '\n' ' ')"
  echo "--- tracefs ---"
  echo "tracefs_ls=$(adb_shell 'ls -ld /sys/kernel/tracing /sys/kernel/debug/tracing /sys/kernel/tracing/uprobe_events /sys/kernel/tracing/kprobe_events /sys/kernel/tracing/trace /sys/kernel/tracing/buffer_size_kb /sys/kernel/tracing/tracing_on /sys/kernel/tracing/events 2>&1' | tr '\n' '|')"
  echo "tracefs_buffer=$(adb_shell 'cat /sys/kernel/tracing/buffer_size_kb /sys/kernel/tracing/tracing_on 2>&1' | tr '\n' '|')"
  echo "tracefs_read_probe=$(adb_shell 'head -c 120 /sys/kernel/tracing/trace 2>&1' | tr '\n' '|')"
  echo "tracefs_writable=$(adb_shell 'for f in tracing_on uprobe_events kprobe_events buffer_size_kb trace; do [ -w /sys/kernel/tracing/$f ] && echo "$f=w" || echo "$f=ro"; done' | tr '\n' '|')"
  echo "--- dmesg ---"
  echo "dmesg_head=$(adb_shell 'dmesg 2>&1 | head -3' | tr '\n' '|')"
  echo "dmesg_avc_lines=$(adb_shell 'dmesg 2>&1 | grep -ci "avc"')"
  echo "dmesg_netlink_lines=$(adb_shell 'dmesg 2>&1 | grep -ci "netlink"')"
  echo "--- lib (explicit path, shell) ---"
  echo "codepath=$CODEPATH"
  echo "lib_ls=$(adb_shell "ls -l $CODEPATH/lib/arm64/libcovault-appsec.so 2>&1" | tr '\n' '|')"
  echo "lib_sha=$(adb_shell "sha256sum $CODEPATH/lib/arm64/libcovault-appsec.so 2>&1" | tr '\n' '|') expected=$COV_SHA"
  echo "lib_stat=$(adb_shell "stat -c %i_%s $CODEPATH/lib/arm64/libcovault-appsec.so 2>&1" | tr '\n' '|')"
  echo "--- .sealing_reports reachability (shell) ---"
  echo "sealing_ls=$(adb_shell "ls -ld /data/data/$PKG /data/user/0/$PKG/.sealing_reports 2>&1" | tr '\n' '|')"
  echo "runas_check=$(adb_shell "run-as $PKG id 2>&1" | tr '\n' '|')"
} > "$RAW/zuxos-diag.txt" 2>&1
cat "$RAW/zuxos-diag.txt" | tee "$LOG/04-diag.log"

# cleanup leftover pushed temp files (shell-owned push file)
echo "--- cleanup /data/local/tmp/zuxos-b63* ---"
adb_shell 'rm -rf /data/local/tmp/zuxos-b63.sh /data/local/tmp/zuxos-b63-out /data/local/tmp/zuxos-b63-diag 2>&1; ls -d /data/local/tmp/zuxos-b63* 2>/dev/null | wc -l' | tee "$LOG/05-cleanup-tmp.log"

echo "=== [08-slot-switch-b $(date -u +%FT%TZ)] ==="
SER=$SER timeout 500 bash "$ROOT/device/scripts/slot-switch.sh" b --reboot > "$LOG/08-slot-switch-b.log" 2>&1
SWB_RC=$?
echo "slot_switch_b_rc=$SWB_RC" | tee -a "$LOG/08-slot-switch-b.log"

if ! timeout 10 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=4 "$TAB" 'echo up' 2>/dev/null | grep -qx up; then
  for i in $(seq 1 36); do
    sleep 5
    timeout 8 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=4 "$TAB" 'echo up' 2>/dev/null | grep -qx up && break
  done
fi
step 09-postcheck bash "$SCR/postcheck.sh" || echo "WARN: postcheck rc!=0"
step 10-screen-teardown "$ROOT/device/scripts/fixture-screen-teardown.sh" --out "$EVID" --name zuxos-b63-uprobe --mode blank || echo "WARN: screen teardown rc!=0"
{
  echo "diag_end=$(date -u +%FT%TZ)"
  echo "slot_switch_a_rc=$SWA_RC slot_switch_b_rc=$SWB_RC"
  echo "linux_boot_id_final=$(timeout 10 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 "$TAB" 'cat /proc/sys/kernel/random/boot_id' 2>&1)"
} >> "$LOG/00-state.txt"
timeout 30 "$CTL" who > "$LOG/11-who-final.log" 2>&1 || true
cat "$LOG/11-who-final.log"
echo "DIAG WINDOW DONE (swa_rc=$SWA_RC swb_rc=$SWB_RC)"
