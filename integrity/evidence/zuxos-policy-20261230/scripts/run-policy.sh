#!/bin/bash
# Host-side driver: ZUXOS (slot a) zero-write read-only SELinux policy / domain permission probe.
# Purpose: verify H1 (does ZUXOS Enforcing SELinux deny untrusted_app netlink_route_socket / socket).
# Brings up slot a via slot-switch.sh a --reboot, waits boot_completed, tries to pull
# /sys/fs/selinux/policy + class perm metadata + app seInfo, then switches back to Linux slot b.
# Holds device-lock for whole window. Never writes device data. Never touches other adb devices.
set -uo pipefail
ROOT=/home/xuqianhui/y700-elden
CTL="$ROOT/device/scripts/device-ctl"
EVID="$ROOT/integrity/evidence/zuxos-policy-20261230"
SCR="$EVID/scripts"
LOG="$EVID/logs"
RAW="$EVID/raw"
SER=HA2EXB0E
ADB="adb -s $SER"
PKG=com.ProjectMoon.LimbusCompany
TAB=${TAB:-root@192.168.7.1}
BOOT_WAIT=${BOOT_WAIT:-240}

if [ "${DEVICE_LOCK_HELD:-0}" != 1 ]; then
  echo "[run-policy] re-exec under device-lock.sh (LOCK_WAIT=${LOCK_WAIT:-600})"
  exec env LOCK_WAIT="${LOCK_WAIT:-600}" "$ROOT/device/scripts/device-lock.sh" -w "${LOCK_WAIT:-600}" bash "$0" "$@"
fi
export DEVICE_LOCK_HELD=1
export LOCK_WAIT=600

mkdir -p "$LOG" "$RAW" "$EVID/restore"
{
  echo "window_start=$(date -u +%FT%TZ)"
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

ROOT_MODE=none
run_root() {
  if [ "$ROOT_MODE" = "su" ]; then
    timeout 120 $ADB shell "su -c '$1'" 2>&1 | tr -d '\r'
  else
    timeout 120 $ADB shell "$1" 2>&1 | tr -d '\r'
  fi
}

# ---------- 01 preflight (Linux _b, read-only) ----------
step 01-preflight bash "$SCR/preflight.sh" || { echo "HALT: preflight failed"; exit 1; }

# ---------- 02 switch to slot a (ZUXOS) ----------
echo "=== [02-slot-switch-a $(date -u +%FT%TZ)] ==="
SER=$SER timeout 400 bash "$ROOT/device/scripts/slot-switch.sh" a --reboot > "$LOG/02-slot-switch-a.log" 2>&1
SWA_RC=$?
echo "slot_switch_a_rc=$SWA_RC" | tee -a "$LOG/02-slot-switch-a.log"
echo "[02-slot-switch-a done $(date -u +%FT%TZ)] rc=$SWA_RC"

ON_ZUXOS=0
if timeout 15 $ADB get-state 2>/dev/null | tr -d '\r' | grep -qx device; then
  SLOT_NOW=$(adb_shell getprop ro.boot.slot_suffix)
  echo "after_switch_a: adb_state=device slot_suffix=$SLOT_NOW swa_rc=$SWA_RC" | tee "$RAW/zuxos-state.txt"
  [ "$SLOT_NOW" = "_a" ] && ON_ZUXOS=1
fi
if [ "$ON_ZUXOS" != 1 ]; then
  echo "ABORT: not on ZUXOS after slot-switch a (swa_rc=$SWA_RC)"
  timeout 10 adb devices -l > "$LOG/03-abort.txt" 2>&1
  bash "$SCR/postcheck.sh" > "$LOG/09-postcheck.log" 2>&1 || true
  echo "window_aborted_before_zuxos" >> "$LOG/00-state.txt"
  exit 1
fi

# ---------- 03 wait boot complete ----------
echo "=== [03-zuxos-verify $(date -u +%FT%TZ)] ==="
{
  echo "date_utc=$(date -u +%FT%TZ)"
  echo "slot_suffix=$(adb_shell getprop ro.boot.slot_suffix)"
  echo "fingerprint=$(adb_shell getprop ro.build.fingerprint)"
  echo "uname=$(adb_shell uname -a)"
  echo "getenforce=$(adb_shell getenforce)"
  echo "selinux_enforce=$(adb_shell 'cat /sys/fs/selinux/enforce')"
  echo "id_shell=$(adb_shell id)"
  echo "self_context=$(adb_shell 'cat /proc/self/attr/current')"
} > "$RAW/zuxos-identity.txt" 2>&1

BOOT_OK=0
i=0
while [ "$i" -lt "$((BOOT_WAIT / 3))" ]; do
  BC=$(adb_shell getprop sys.boot_completed)
  if [ "$BC" = "1" ]; then BOOT_OK=1; break; fi
  sleep 3
  i=$((i + 1))
done
echo "boot_wait_iters=$i boot_completed=$BOOT_OK" >> "$RAW/zuxos-identity.txt"
sleep 8

# root acquisition (if any) for policy backup/context queries
{
  echo "id_now=$(adb_shell id)"
  echo "su_id=$(timeout 30 $ADB shell 'su -c id' 2>&1 | tr -d '\r')"
} >> "$RAW/zuxos-identity.txt" 2>&1
IDNOW=$(adb_shell id)
SUID=$(timeout 30 $ADB shell 'su -c id' 2>&1 | tr -d '\r')
case "$IDNOW" in *uid=0*) ROOT_MODE=adb_root ;; esac
if [ "$ROOT_MODE" = none ]; then
  case "$SUID" in *uid=0*) ROOT_MODE=su ;; esac
fi
if [ "$ROOT_MODE" = none ]; then
  AR=$(timeout 30 $ADB root 2>&1 | tr -d '\r')
  echo "adb_root_out=$AR" >> "$RAW/zuxos-identity.txt"
  timeout 30 $ADB wait-for-device >/dev/null 2>&1 || sleep 5
  sleep 2
  IDNOW=$(adb_shell id)
  echo "id_after_adb_root=$IDNOW" >> "$RAW/zuxos-identity.txt"
  case "$IDNOW" in *uid=0*) ROOT_MODE=adb_root ;; esac
fi
echo "root_mode=$ROOT_MODE" >> "$RAW/zuxos-identity.txt"
cat "$RAW/zuxos-identity.txt" | tee "$LOG/03-zuxos-verify.log"

# ---------- 04 selinuxfs survey + policy pull (zero-write) ----------
echo "=== [04-selinux-policy $(date -u +%FT%TZ)] ==="
{
  echo "date_utc=$(date -u +%FT%TZ)"
  echo "--- selinuxfs top ---"
  adb_shell 'ls -l /sys/fs/selinux 2>&1'
  echo "--- policy files stat ---"
  adb_shell 'ls -l /sys/fs/selinux/policy /sys/fs/selinux/policyvers /sys/fs/selinux/enforce /sys/fs/selinux/mls /sys/fs/selinux/checkreqprot /sys/fs/selinux/deny_unknown 2>&1'
  echo "--- policyvers ---"
  adb_shell 'cat /sys/fs/selinux/policyvers 2>&1'
  echo "--- class list ---"
  adb_shell 'ls /sys/fs/selinux/class 2>&1 | tr "\n" " "'
  echo
  echo "--- class netlink_route_socket perms ---"
  adb_shell 'ls /sys/fs/selinux/class/netlink_route_socket/perms 2>&1 | tr "\n" " "'
  echo
  echo "--- class socket perms ---"
  adb_shell 'ls /sys/fs/selinux/class/socket/perms 2>&1 | tr "\n" " "'
  echo
  echo "--- class netlink_kobject_uevent_socket perms ---"
  adb_shell 'ls /sys/fs/selinux/class/netlink_kobject_uevent_socket/perms 2>&1 | tr "\n" " "'
  echo
  echo "--- app package seInfo / sdk ---"
  adb_shell "dumpsys package $PKG | grep -E 'versionName|versionCode|targetSdk|primaryCpuAbi|seInfo|codePath|dataDir' 2>&1"
  echo "--- current Limbus processes (if running) with selinux context ---"
  adb_shell 'for p in $(pidof com.ProjectMoon.LimbusCompany 2>/dev/null); do echo "pid=$p comm=$(cat /proc/$p/comm 2>/dev/null) ctx=$(cat /proc/$p/attr/current 2>/dev/null)"; done' 2>&1
} > "$RAW/selinux-survey.txt" 2>&1
cat "$RAW/selinux-survey.txt" | tee "$LOG/04-selinux-survey.log"

# attempt plain shell pull of binary policy
timeout 60 $ADB shell 'cat /sys/fs/selinux/policy' > "$RAW/policy.bin" 2> "$RAW/policy.err"
POL_RC=$?
echo "policy_shell_rc=$POL_RC bytes=$(stat -c %s "$RAW/policy.bin" 2>/dev/null || echo 0)" | tee "$LOG/04-policy-pull.log"
echo "policy_shell_stderr=$(tr '\n' '|' < "$RAW/policy.err")" >> "$LOG/04-policy-pull.log"
if [ "$POL_RC" -eq 0 ] && [ "$(stat -c %s "$RAW/policy.bin")" -gt 0 ]; then
  head -c 16 "$RAW/policy.bin" | od -An -tx1 >> "$LOG/04-policy-pull.log"
  sha256sum "$RAW/policy.bin" >> "$LOG/04-policy-pull.log"
fi

# if root is available and shell pull failed, try root pull
if [ "$POL_RC" -ne 0 ] && [ "$ROOT_MODE" != none ]; then
  run_root 'cat /sys/fs/selinux/policy' > "$RAW/policy-root.bin" 2> "$RAW/policy-root.err"
  POLR_RC=$?
  echo "policy_root_rc=$POLR_RC bytes=$(stat -c %s "$RAW/policy-root.bin" 2>/dev/null || echo 0)" | tee -a "$LOG/04-policy-pull.log"
  if [ "$POLR_RC" -eq 0 ] && [ "$(stat -c %s "$RAW/policy-root.bin")" -gt 0 ]; then
    cp "$RAW/policy-root.bin" "$RAW/policy.bin"
  fi
fi

# also try reading via /proc/1/root path in case of path perms; zero-write
timeout 30 $ADB shell 'ls -l /proc/1/root/sys/fs/selinux/policy 2>&1; ls -l /sys/fs/selinux/policy 2>&1' > "$RAW/policy-altpath.txt" 2>&1 || true

# ---------- 05 cleanup pushed temp (none expected) ----------
echo "tmp_remaining=$(adb_shell 'ls -d /data/local/tmp/zuxos-policy* 2>/dev/null | wc -l')" | tee "$LOG/05-cleanup.log"

# ---------- 08 switch back to Linux slot b ----------
echo "=== [08-slot-switch-b $(date -u +%FT%TZ)] ==="
SER=$SER timeout 500 bash "$ROOT/device/scripts/slot-switch.sh" b --reboot > "$LOG/08-slot-switch-b.log" 2>&1
SWB_RC=$?
echo "slot_switch_b_rc=$SWB_RC" | tee -a "$LOG/08-slot-switch-b.log"
echo "[08-slot-switch-b done $(date -u +%FT%TZ)] rc=$SWB_RC (rc=1 with Linux _b online = known slot-attr/partlun issue, not failure)"

if ! timeout 10 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=4 "$TAB" 'echo up' 2>/dev/null | grep -qx up; then
  echo "waiting for Linux ssh (up to 180s)..."
  for i in $(seq 1 36); do
    sleep 5
    if timeout 8 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=4 "$TAB" 'echo up' 2>/dev/null | grep -qx up; then
      echo "linux ssh up after $((i*5))s"; break
    fi
  done
fi

# ---------- 09 postcheck (Linux _b read-only) ----------
step 09-postcheck bash "$SCR/postcheck.sh" || echo "WARN: postcheck rc!=0"

# ---------- 10 screen teardown ----------
step 10-screen-teardown "$ROOT/device/scripts/fixture-screen-teardown.sh" --out "$EVID" --name zuxos-policy --mode blank || echo "WARN: screen teardown rc!=0"

# ---------- 11 final state ----------
{
  echo "window_end=$(date -u +%FT%TZ)"
  echo "slot_switch_a_rc=$SWA_RC"
  echo "slot_switch_b_rc=$SWB_RC"
  echo "root_mode=$ROOT_MODE"
  echo "linux_boot_id_final=$(timeout 10 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 "$TAB" 'cat /proc/sys/kernel/random/boot_id' 2>&1)"
} >> "$LOG/00-state.txt"
timeout 30 "$CTL" who > "$LOG/11-who-final.log" 2>&1 || true
cat "$LOG/11-who-final.log"
echo "WINDOW DONE (swa_rc=$SWA_RC swb_rc=$SWB_RC root_mode=$ROOT_MODE policy_bytes=$(stat -c %s "$RAW/policy.bin" 2>/dev/null || echo 0))"
