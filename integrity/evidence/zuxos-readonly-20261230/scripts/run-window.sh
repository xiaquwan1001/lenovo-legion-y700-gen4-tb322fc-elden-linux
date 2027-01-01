#!/bin/bash
# Host-side driver: ZUXOS (slot a) read-only window per
# integrity/reports/limbus-zuxos-readonly-window-host-prep-20261230.md §3–§6.
# Holds device-lock for whole window; zero writes on slot a; no .sealing_reports touch;
# never touches other adb devices; no commit/push.
set -uo pipefail
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$SCRIPT_DIR/../../../.." && pwd)
CTL="$ROOT/device/scripts/device-ctl"
EVID=$(cd "$SCRIPT_DIR/.." && pwd)
LOG="$EVID/logs"
RAW="$EVID/raw"
PULL_OUT="$EVID/pull"
STATUS_OUT="$EVID/status"
SER=${SER:-HA2EXB0E}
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

mkdir -p "$LOG" "$RAW" "$EVID/restore"
{
  echo "window_start=$(date -u +%FT%TZ)"
  echo "lock=DEVICE_LOCK_HELD=1 pid=$$"
  echo "serial=$SER"
  echo "package=$PKG"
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
step 01-preflight bash "$SCRIPT_DIR/preflight.sh" || { echo "HALT: preflight failed"; exit 1; }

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
  bash "$SCRIPT_DIR/postcheck.sh" > "$LOG/09-postcheck.log" 2>&1 || true
  echo "window_aborted_before_zuxos" >> "$LOG/00-state.txt"
  exit 1
fi

# ---------- 03 wait boot complete + identity ----------
echo "=== [03-zuxos-verify $(date -u +%FT%TZ)] ==="
BOOT_OK=0
i=0
while [ "$i" -lt "$((BOOT_WAIT / 3))" ]; do
  BC=$(adb_shell getprop sys.boot_completed)
  if [ "$BC" = "1" ]; then BOOT_OK=1; break; fi
  sleep 3
  i=$((i + 1))
done
{
  echo "date_utc=$(date -u +%FT%TZ)"
  echo "boot_wait_iters=$i boot_completed=$BOOT_OK"
  echo "slot_suffix=$(adb_shell getprop ro.boot.slot_suffix)"
  echo "fingerprint=$(adb_shell getprop ro.build.fingerprint)"
  echo "build_id=$(adb_shell getprop ro.build.id)"
  echo "sdk=$(adb_shell getprop ro.build.version.sdk)"
  echo "model=$(adb_shell getprop ro.product.model)"
  echo "boot_id=$(adb_shell 'cat /proc/sys/kernel/random/boot_id')"
  echo "uname=$(adb_shell uname -a)"
  echo "getenforce=$(adb_shell getenforce)"
  echo "selinux_enforce=$(adb_shell 'cat /sys/fs/selinux/enforce')"
  echo "id_shell=$(adb_shell id)"
  echo "uptime=$(adb_shell uptime)"
  echo "su_test=$(adb_shell 'su -c id 2>&1' | head -2)"
} > "$RAW/zuxos-identity.txt" 2>&1
echo "boot_completed=$BOOT_OK iters=$i" | tee "$LOG/03-zuxos-verify.log"
cat "$RAW/zuxos-identity.txt" | tee -a "$LOG/03-zuxos-verify.log"
if [ "$BOOT_OK" != 1 ]; then
  echo "ABORT: sys.boot_completed never reached 1 on ZUXOS"
  bash "$SCRIPT_DIR/postcheck.sh" > "$LOG/09-postcheck.log" 2>&1 || true
  echo "window_aborted_not_booted" >> "$LOG/00-state.txt"
  exit 1
fi
sleep 8
adb_shell wm dismiss-keyguard >/dev/null 2>&1 || true

# read-only dir listings for size/time cross-check
{
  echo "date_utc=$(date -u +%FT%TZ)"
  echo "--- /odm/etc/selinux ---"
  adb_shell 'ls -la /odm/etc/selinux 2>&1'
  echo "--- /system/etc/selinux ---"
  adb_shell 'ls -la /system/etc/selinux 2>&1'
  echo "--- /system/etc/seccomp_policy ---"
  adb_shell 'ls -la /system/etc/seccomp_policy 2>&1'
  echo "--- /data/local/tmp/zuxos-* pre ---"
  adb_shell 'ls -d /data/local/tmp/zuxos-* 2>/dev/null | wc -l'
} > "$RAW/zuxos-dirs-ls.txt" 2>&1
cat "$RAW/zuxos-dirs-ls.txt" | tee "$LOG/03b-dirs-ls.log"

# ---------- 04 one Limbus launch (read-only observe; no .sealing_reports touch) ----------
echo "=== [04-launch $(date -u +%FT%TZ)] ==="
COMP=$(adb_shell "cmd package resolve-activity --brief $PKG" | tail -1)
case "$COMP" in */*) : ;; *) COMP=com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity ;; esac
{
  echo "date_utc=$(date -u +%FT%TZ)"
  echo "component=$COMP"
  echo "pids_before=$(adb_shell "ps -A | grep -i LimbusCompany | grep -v grep" | tr '\n' '|')"
  echo "uptime_before=$(adb_shell uptime)"
} > "$RAW/launch-meta.txt" 2>&1
T0N=$(date +%s%N)
timeout 30 $ADB shell "am start -n $COMP" > "$RAW/am-start.txt" 2>&1
echo "am_rc=$? comp=$COMP" >> "$RAW/am-start.txt"
sleep 12
EL=$(( ($(date +%s%N) - T0N) / 1000000 ))
{
  echo "elapsed_ms_at_capture=$EL"
  echo "date_utc=$(date -u +%FT%TZ)"
  echo "--- ps -A LimbusCompany ---"
  adb_shell "ps -A | grep -i LimbusCompany | grep -v grep"
  echo "--- pidof ---"
  adb_shell "pidof $PKG"
  echo "--- uptime ---"
  adb_shell uptime
} > "$RAW/launch-after.txt" 2>&1
cat "$RAW/launch-meta.txt" "$RAW/am-start.txt" "$RAW/launch-after.txt" | tee "$LOG/04-launch.log"

# ---------- 05 read-only pull (device-lock held) ----------
echo "=== [05-pull $(date -u +%FT%TZ)] ==="
SERIAL="$SER" DEVICE_LOCK_HELD=1 OUT_DIR="$PULL_OUT" \
  timeout 2400 bash "$ROOT/integrity/scripts/zuxos-readonly-pull.sh" pull \
    --out "$PULL_OUT" --package "$PKG" > "$LOG/05-pull.log" 2>&1
PULL_RC=$?
echo "pull_rc=$PULL_RC" | tee -a "$LOG/05-pull.log"
cat "$LOG/05-pull.log"

# If proc status ended not ok/denied while the app is still alive, capture status once by pid
SE_STAT=$(awk -F'\t' '$2=="proc_status_filtered"{print $7; exit}' "$PULL_OUT/manifest.tsv" 2>/dev/null || true)
MAIN_PID=$(adb_shell "pidof $PKG" | awk '{print $1}')
if [ "$SE_STAT" != "ok" ] && [ "$SE_STAT" != "denied" ] && [ -n "$MAIN_PID" ]; then
  echo "--- supplemental status capture pid=$MAIN_PID ---"
  SERIAL="$SER" DEVICE_LOCK_HELD=1 OUT_DIR="$STATUS_OUT" \
    timeout 120 bash "$ROOT/integrity/scripts/zuxos-readonly-pull.sh" status \
      --out "$STATUS_OUT" --pid "$MAIN_PID" > "$LOG/05b-status.log" 2>&1 || true
  cat "$LOG/05b-status.log" 2>/dev/null || true
fi
echo "seccomp_status_after_pull=${SE_STAT:-none} main_pid_after_pull=${MAIN_PID:-none}" | tee -a "$LOG/05-pull.log"

# exit app (existing window convention; no system config change)
timeout 20 $ADB shell "am force-stop $PKG" > "$LOG/06-force-stop.log" 2>&1 || true

# ---------- 06 android /tmp check ----------
echo "tmp_android_remaining=$(adb_shell 'ls -d /data/local/tmp/zuxos-* 2>/dev/null | wc -l')" | tee "$LOG/06-cleanup.log"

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
sleep 3

# ---------- 09 postcheck (Linux _b read-only) ----------
step 09-postcheck bash "$SCRIPT_DIR/postcheck.sh" || echo "WARN: postcheck rc!=0"

# ---------- 10 screen teardown (blank) ----------
step 10-screen-teardown "$ROOT/device/scripts/fixture-screen-teardown.sh" --out "$EVID" --name zuxos-readonly --mode blank || echo "WARN: screen teardown rc!=0"

# ---------- 11 final state ----------
TAB_BOOT_ID=$(timeout 10 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 "$TAB" 'cat /proc/sys/kernel/random/boot_id' 2>&1 | tr -d '\r')
MAN="$PULL_OUT/manifest.tsv"
OKC=$(awk -F'\t' 'NR>1 && $7=="ok"{n++} END{print n+0}' "$MAN" 2>/dev/null || echo 0)
NOKC=$(awk -F'\t' 'NR>1 && $7!="ok"{n++} END{print n+0}' "$MAN" 2>/dev/null || echo 0)
BADART=$(awk -F'\t' 'NR>1 && $7=="ok"{print $9}' "$MAN" 2>/dev/null | while read -r a; do [ -f "$PULL_OUT/$a" ] || echo "$a"; done | wc -l)
NONOKART=$(awk -F'\t' 'NR>1 && $7!="ok" && $9!="-"{print $9}' "$MAN" 2>/dev/null | wc -l)
ERRTEXT=$(grep -RIlE 'cat: |Permission denied|No such file or directory' "$PULL_OUT/artifacts" 2>/dev/null | wc -l)
TMP_LINUX=$(ls -d /tmp/zuxos* /tmp/droidloom-* 2>/dev/null | wc -l)
{
  echo "window_end=$(date -u +%FT%TZ)"
  echo "serial=$SER"
  echo "slot_switch_a_rc=$SWA_RC"
  echo "slot_switch_b_rc=$SWB_RC"
  echo "pull_rc=$PULL_RC"
  echo "manifest_ok_count=$OKC"
  echo "manifest_non_ok_count=$NOKC"
  echo "manifest_ok_artifact_missing=$BADART"
  echo "manifest_non_ok_with_artifact=$NONOKART"
  echo "artifacts_error_text_hits=$ERRTEXT"
  echo "android_tmp_zuxos_remaining=$(grep -o '[0-9]*' "$LOG/06-cleanup.log" 2>/dev/null | tail -1)"
  echo "linux_tmp_zuxos_droidloom_remaining=$TMP_LINUX"
  echo "boot_id_final_linux=$TAB_BOOT_ID"
  echo "lock_holder_pid=$$"
} >> "$LOG/00-state.txt"
timeout 30 "$CTL" who > "$LOG/11-who-final.log" 2>&1 || true
cat "$LOG/00-state.txt" | tee "$EVID/final-state.txt"
echo "WINDOW DONE (swa_rc=$SWA_RC swb_rc=$SWB_RC pull_rc=$PULL_RC ok=$OKC non_ok=$NOKC)"
