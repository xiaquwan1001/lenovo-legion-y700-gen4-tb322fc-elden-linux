#!/bin/bash
# Host-side driver: ZUXOS (slot a) zero-write read-only window to (1) pull SELinux CIL/precompiled
# policy text/binary to host for H1 analysis, and (2) re-test H0: does Limbus main process load
# AppSealing on a longer (20 s) window? Holds device-lock for whole window; no device writes;
# no .sealing_reports touch; never touches other adb devices.
set -uo pipefail
ROOT=/home/xuqianhui/y700-elden
CTL="$ROOT/device/scripts/device-ctl"
EVID="$ROOT/integrity/evidence/zuxos-cil-h0-20261230"
SCR="$EVID/scripts"
LOG="$EVID/logs"
RAW="$EVID/raw"
SER=HA2EXB0E
ADB="adb -s $SER"
PKG=com.ProjectMoon.LimbusCompany
TAB=${TAB:-root@192.168.7.1}
BOOT_WAIT=${BOOT_WAIT:-240}

if [ "${DEVICE_LOCK_HELD:-0}" != 1 ]; then
  echo "[run-window] re-exec under device-lock.sh (LOCK_WAIT=${LOCK_WAIT:-600})"
  exec env LOCK_WAIT="${LOCK_WAIT:-600}" "$ROOT/device/scripts/device-lock.sh" -w "${LOCK_WAIT:-600}" bash "$0" "$@"
fi
export DEVICE_LOCK_HELD=1
export LOCK_WAIT=600

mkdir -p "$LOG" "$RAW" "$EVID/restore" "$RAW/policy"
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
sleep 10
adb_shell wm dismiss-keyguard >/dev/null 2>&1 || true
cat "$RAW/zuxos-identity.txt" | tee "$LOG/03-zuxos-verify.log"

# ---------- 04 pull SELinux CIL / precompiled policy (zero-write via exec-out) ----------
echo "=== [04-policy-pull $(date -u +%FT%TZ)] ==="
{
  echo "date_utc=$(date -u +%FT%TZ)"
  echo "--- policy dirs ls ---"
  adb_shell 'ls -l /system/etc/selinux 2>&1'
  adb_shell 'ls -l /vendor/etc/selinux 2>&1'
  adb_shell 'ls -l /product/etc/selinux /system_ext/etc/selinux /odm/etc/selinux 2>&1'
  adb_shell 'ls -l /system/etc/selinux/mapping 2>&1'
} > "$RAW/policy-ls.txt" 2>&1
cat "$RAW/policy-ls.txt" | tee "$LOG/04-policy-ls.log"

PULL_LIST="
/system/etc/selinux/plat_sepolicy.cil
/system/etc/selinux/plat_sepolicy_vers.txt
/system/etc/selinux/precompiled_sepolicy
/vendor/etc/selinux/vendor_sepolicy.cil
/vendor/etc/selinux/plat_pub_versioned.cil
/vendor/etc/selinux/vendor_sepolicy_vers.txt
/vendor/etc/selinux/precompiled_sepolicy
/vendor/etc/selinux/plat_sepolicy_vers.txt
/odm/etc/selinux/odm_sepolicy.cil
/product/etc/selinux/product_sepolicy.cil
/system_ext/etc/selinux/system_ext_sepolicy.cil
"
: > "$RAW/policy-pull.log"
while read -r p; do
  [ -z "$p" ] && continue
  out="$RAW/policy/$(echo "$p" | sed 's|^/||; s|/|__|g')"
  timeout 90 $ADB exec-out "cat $p" > "$out" 2> "$out.err"
  rc=$?
  sz=$(stat -c %s "$out" 2>/dev/null || echo 0)
  err=$(tr '\n' '|' < "$out.err")
  echo "path=$p rc=$rc bytes=$sz err=$err" >> "$RAW/policy-pull.log"
  if [ "$rc" -ne 0 ] || [ "$sz" -eq 0 ]; then rm -f "$out"; fi
done <<< "$PULL_LIST"
# mapping dir files
for p in $(adb_shell 'ls /system/etc/selinux/mapping/*.cil 2>/dev/null'); do
  [ -z "$p" ] && continue
  out="$RAW/policy/$(echo "$p" | sed 's|^/||; s|/|__|g')"
  timeout 90 $ADB exec-out "cat $p" > "$out" 2> "$out.err"
  rc=$?
  sz=$(stat -c %s "$out" 2>/dev/null || echo 0)
  err=$(tr '\n' '|' < "$out.err")
  echo "path=$p rc=$rc bytes=$sz err=$err" >> "$RAW/policy-pull.log"
  if [ "$rc" -ne 0 ] || [ "$sz" -eq 0 ]; then rm -f "$out"; fi
done
cat "$RAW/policy-pull.log" | tee "$LOG/04-policy-pull.log"
ls -la "$RAW/policy" | tee -a "$LOG/04-policy-pull.log"

# ---------- 05 H0 retest: one 20 s Limbus launch ----------
echo "=== [05-h0-launch $(date -u +%FT%TZ)] ==="
COMP=$(adb_shell "cmd package resolve-activity --brief $PKG" | tail -1)
case "$COMP" in */*) : ;; *) COMP="" ;; esac
{
  echo "component=$COMP"
  echo "pids_before=$(adb_shell "ps -A | grep LimbusCompany | grep -v grep" | tr '\n' '|')"
  echo "uptime_before=$(adb_shell uptime)"
} > "$RAW/h0-meta.txt" 2>&1
timeout 20 $ADB logcat -c 2>&1 || true
T0N=$(date +%s%N)
timeout 30 $ADB shell "am start -n $COMP" > "$RAW/am-start.txt" 2>&1
echo "am_rc=$? comp=$COMP" >> "$RAW/am-start.txt"
: > "$RAW/pids.tsv"
for i in $(seq 1 100); do
  EL=$(( ($(date +%s%N) - T0N) / 1000000 ))
  pids=$(timeout 10 $ADB shell "ps -A | grep LimbusCompany | grep -v grep | awk '{print \$2}'" 2>/dev/null | tr -d '\r' | tr '\n' ' ')
  echo "$EL	$pids" >> "$RAW/pids.tsv"
  sleep 0.2
  [ "$EL" -ge 20000 ] && break
done
timeout 60 $ADB logcat -d -v threadtime > "$RAW/logcat-dump.txt" 2>&1 || true
{
  echo "logcat_lines=$(wc -l < "$RAW/logcat-dump.txt")"
  echo "appsealing_lines=$(grep -ac 'AppSealing' "$RAW/logcat-dump.txt" || true)"
  echo "appsealing_init_lines=$(grep -acE 'AppSealingLoader|BUILD VERSION|ASBA:' "$RAW/logcat-dump.txt" || true)"
  echo "appsealing_kill_lines=$(grep -ac 'Kill Process' "$RAW/logcat-dump.txt" || true)"
  echo "appsealing_kill_20059=$(grep -acE 'Kill Process.*20059' "$RAW/logcat-dump.txt" || true)"
  echo "appsealing_kill_20063=$(grep -acE 'Kill Process.*20063' "$RAW/logcat-dump.txt" || true)"
  echo "limbus_died_lines=$(grep -ac "$PKG.*has died" "$RAW/logcat-dump.txt" || true)"
  echo "avc_lines=$(grep -ac 'avc: *denied' "$RAW/logcat-dump.txt" || true)"
} > "$RAW/h0-summary.txt"
grep -aE 'AppSealing|Kill Process|LimbusCompany|nativeloader.*covault|AppZygote' "$RAW/logcat-dump.txt" | head -300 > "$RAW/logcat-extract.txt" 2>&1 || true
{
  echo "t0_utc=$(date -u +%FT%TZ)"
  echo "--- pids after launch (last sample) ---"
  adb_shell "ps -A | grep LimbusCompany | grep -v grep" | tee "$RAW/ps-after.txt"
  echo "--- main pid AppSealing? extract ---"
  cat "$RAW/h0-summary.txt"
  echo "--- AppSealing init lines with pid ---"
  grep -aE 'AppSealingLoader|BUILD VERSION|ASBA:|Initiate AppSealing' "$RAW/logcat-dump.txt" | tee "$RAW/appsealing-init.txt"
} > "$RAW/h0-result.txt" 2>&1
cat "$RAW/h0-result.txt" | tee "$LOG/05-h0-result.log"
# best-effort read of app netlink sockets (zero-write; may be permission denied)
adb_shell 'for p in $(pidof com.ProjectMoon.LimbusCompany 2>/dev/null); do echo "pid=$p"; cat /proc/$p/net/netlink 2>&1 | head -20; done' > "$RAW/app-netlink.txt" 2>&1 || true
# stop app to leave clean state
timeout 20 $ADB shell "am force-stop $PKG" > "$LOG/05-force-stop.log" 2>&1 || true

# ---------- 06 cleanup temp (none pushed) ----------
echo "tmp_remaining=$(adb_shell 'ls -d /data/local/tmp/zuxos-* 2>/dev/null | wc -l')" | tee "$LOG/06-cleanup.log"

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
step 10-screen-teardown "$ROOT/device/scripts/fixture-screen-teardown.sh" --out "$EVID" --name zuxos-cil-h0 --mode blank || echo "WARN: screen teardown rc!=0"

# ---------- 11 final state ----------
{
  echo "window_end=$(date -u +%FT%TZ)"
  echo "slot_switch_a_rc=$SWA_RC"
  echo "slot_switch_b_rc=$SWB_RC"
  echo "linux_boot_id_final=$(timeout 10 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 "$TAB" 'cat /proc/sys/kernel/random/boot_id' 2>&1)"
} >> "$LOG/00-state.txt"
timeout 30 "$CTL" who > "$LOG/11-who-final.log" 2>&1 || true
cat "$LOG/11-who-final.log"
echo "WINDOW DONE (swa_rc=$SWA_RC swb_rc=$SWB_RC policy_files=$(ls "$RAW/policy" | wc -l))"
