#!/bin/bash
# Host-side driver: ZUXOS (slot a) zero-write read-only 20063-block uprobe evidence window.
# Brings up slot a (ZUXOS rooted Android) via slot-switch.sh a --reboot, waits for
# sys.boot_completed=1, acquires root (adb root / su), registers 14 temporary tracefs uprobes
# on libcovault-appsec.so internal addresses, launches Limbus once, captures trace + logcat +
# dmesg avc + .sealing_reports hashes, then switches back to Linux slot b and records final
# state. Holds device-lock for the whole window. Never touches other adb devices.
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
BOOT_WAIT=${BOOT_WAIT:-240}
MON_CAP_MS=${MON_CAP_MS:-8000}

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
  echo "expected_lib_sha=$COV_SHA"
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
# run as root on ZUXOS: uses `su -c` when ROOT_MODE=su, plain adb shell when adbd is root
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
  echo "slot_switch_a_rc=$SWA_RC" > "$LOG/03-abort.txt"
  timeout 10 adb devices -l >> "$LOG/03-abort.txt" 2>&1
  bash "$SCR/postcheck.sh" > "$LOG/09-postcheck.log" 2>&1 || true
  echo "window_aborted_before_zuxos" >> "$LOG/00-state.txt"
  exit 1
fi

# ---------- 03 wait for Android boot complete + settle + identity ----------
echo "=== [03-zuxos-verify $(date -u +%FT%TZ)] ==="
{
  echo "date_utc=$(date -u +%FT%TZ)"
  echo "get_state=$(timeout 15 $ADB get-state 2>&1 | tr -d '\r')"
  echo "slot_suffix=$(adb_shell getprop ro.boot.slot_suffix)"
  echo "fingerprint=$(adb_shell getprop ro.build.fingerprint)"
  echo "sys_boot_completed_t0=$(adb_shell getprop sys.boot_completed)"
  echo "uptime_t0=$(adb_shell uptime)"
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
echo "sys_boot_completed_afterwait=$(adb_shell getprop sys.boot_completed)" >> "$RAW/zuxos-identity.txt"
echo "uptime_afterwait=$(adb_shell uptime)" >> "$RAW/zuxos-identity.txt"

# unlock screen if needed (no credential expected; keyguard dismiss / swipe)
{
  echo "dismiss=$(adb_shell wm dismiss-keyguard)"
  echo "wakeup=$(adb_shell input keyevent KEYCODE_WAKEUP)"
  echo "menu=$(adb_shell input keyevent 82)"
  echo "focus_before=$(adb_shell "dumpsys window | grep -E 'mCurrentFocus|mFocusedApp'" | tr '\n' '|')"
} >> "$RAW/zuxos-identity.txt" 2>&1
sleep 2
FOCUS=$(adb_shell "dumpsys window | grep -E 'mCurrentFocus'" | head -2 | tr '\n' '|')
case "$FOCUS" in
  *FallbackHome*)
    echo "fallback_home_detected -> swipe unlock attempt" >> "$RAW/zuxos-identity.txt"
    adb_shell "input swipe 800 2200 800 500 200" >/dev/null 2>&1 || true
    sleep 3
    adb_shell "wm dismiss-keyguard" >/dev/null 2>&1 || true
    ;; esac
echo "focus_after=$(adb_shell "dumpsys window | grep -E 'mCurrentFocus'" | head -2 | tr '\n' '|')" >> "$RAW/zuxos-identity.txt"

# root acquisition: id as-is -> su -> adb root
{
  echo "id_now=$(adb_shell id)"
  echo "su_id=$(timeout 30 $ADB shell 'su -c id' 2>&1 | tr -d '\r')"
  echo "su_paths=$(timeout 30 $ADB shell 'which su 2>&1; ls -l /system/bin/su /system/bin/ksud /data/adb/ksud 2>&1; ls -ld /data/adb/ksu /data/adb/ksu/bin 2>&1' 2>&1 | tr -d '\r' | tr '\n' '|')"
} >> "$RAW/zuxos-identity.txt" 2>&1

IDNOW=$(adb_shell id)
SUID=$(timeout 30 $ADB shell 'su -c id' 2>&1 | tr -d '\r')
case "$IDNOW" in *uid=0*) ROOT_MODE=adb_root ;; esac
if [ "$ROOT_MODE" = none ]; then
  case "$SUID" in *uid=0*) ROOT_MODE=su ;; esac
fi
if [ "$ROOT_MODE" = none ]; then
  echo "trying adb root..." >> "$RAW/zuxos-identity.txt"
  AR=$(timeout 30 $ADB root 2>&1 | tr -d '\r')
  echo "adb_root_out=$AR" >> "$RAW/zuxos-identity.txt"
  timeout 30 $ADB wait-for-device >/dev/null 2>&1 || sleep 5
  sleep 3
  IDNOW=$(adb_shell id)
  echo "id_after_adb_root=$IDNOW" >> "$RAW/zuxos-identity.txt"
  case "$IDNOW" in *uid=0*) ROOT_MODE=adb_root ;; esac
fi
echo "root_mode=$ROOT_MODE" >> "$RAW/zuxos-identity.txt"
cat "$RAW/zuxos-identity.txt" | tee "$LOG/03-zuxos-verify.log"

FP=$(sed -n 's/^fingerprint=//p' "$RAW/zuxos-identity.txt" | head -1)
SLOT_OK=0; [ "$(sed -n 's/^slot_suffix=//p' "$RAW/zuxos-identity.txt" | head -1)" = "_a" ] && SLOT_OK=1
FP_ZUXOS=0; case "$FP" in *ZUXOS*) FP_ZUXOS=1 ;; esac
SU_OK=0; [ "$ROOT_MODE" != none ] && SU_OK=1
echo "slot_ok=$SLOT_OK fingerprint_zuxos=$FP_ZUXOS root_mode=$ROOT_MODE root_ok=$SU_OK" | tee -a "$LOG/03-zuxos-verify.log"

# ---------- 04 lib path + sha ----------
echo "=== [04-lib $(date -u +%FT%TZ)] ==="
{
  echo "pm_path=$(adb_shell "pm path $PKG")"
  adb_shell "dumpsys package $PKG | grep -E 'versionName|versionCode|primaryCpuAbi|codePath'" | head -10
  echo "resolve=$(adb_shell "cmd package resolve-activity --brief $PKG" | tail -1)"
  echo "resolve_launcher=$(adb_shell "cmd package resolve-activity --brief -c android.intent.category.LAUNCHER $PKG" | tail -1)"
  echo "--- find libcovault-appsec.so (root) ---"
  if [ "$SU_OK" = 1 ]; then
    run_root "find /data/app -name libcovault-appsec.so 2>/dev/null"
  else
    adb_shell "ls -l /data/app/*/*/lib/arm64/libcovault-appsec.so 2>&1"
  fi
  echo "--- tracefs presence ---"
  if [ "$SU_OK" = 1 ]; then
    run_root "ls -ld /sys/kernel/tracing /sys/kernel/debug/tracing 2>&1; ls -l /sys/kernel/tracing/uprobe_events /sys/kernel/debug/tracing/uprobe_events 2>&1; cat /sys/kernel/tracing/buffer_size_kb /sys/kernel/tracing/tracing_on 2>&1"
  else
    adb_shell "ls -ld /sys/kernel/tracing /sys/kernel/debug/tracing 2>&1; ls -l /sys/kernel/tracing/uprobe_events 2>&1"
  fi
} > "$RAW/zuxos-lib.txt" 2>&1
cat "$RAW/zuxos-lib.txt" | tee "$LOG/04-lib.log"

LIB=$(grep -m1 '^/data/app/.*libcovault-appsec\.so$' "$RAW/zuxos-lib.txt" || true)
if [ -z "$LIB" ] && [ "$SU_OK" = 1 ]; then
  LIB=$(run_root "find /data/app -name libcovault-appsec.so 2>/dev/null" | grep -m1 '^/data/app/.*libcovault-appsec\.so$' || true)
fi
echo "selected_lib=$LIB"
LIB_SHA=""
if [ -n "$LIB" ] && [ "$SU_OK" = 1 ]; then
  LIB_SHA=$(run_root "sha256sum $LIB" | awk '{print $1}')
  LIB_STAT=$(run_root "stat -c %i_%s $LIB")
  echo "selected_lib=$LIB sha=$LIB_SHA stat=$LIB_STAT expected=$COV_SHA" | tee -a "$LOG/04-lib.log"
fi
LIB_SHA_OK=0; [ -n "$LIB_SHA" ] && [ "$LIB_SHA" = "$COV_SHA" ] && LIB_SHA_OK=1
echo "lib_sha_ok=$LIB_SHA_OK" | tee -a "$LOG/04-lib.log"

# push device-side probe script
timeout 40 $ADB push "$SCR/zuxos-b63-probe.sh" /data/local/tmp/zuxos-b63.sh > "$LOG/05-push.log" 2>&1 || true
cat "$LOG/05-push.log"

# ---------- 05 probe setup (root) ----------
OUTD=/data/local/tmp/zuxos-b63-out
PROBE=0; [ "$SU_OK" = 1 ] && [ -n "$LIB" ] && [ "$LIB_SHA_OK" = 1 ] && PROBE=1
SETUP_RAN=0
echo "=== [05-probe-setup $(date -u +%FT%TZ)] probe=$PROBE root_mode=$ROOT_MODE ==="
if [ "$SU_OK" = 1 ] && [ -n "$LIB" ]; then
  case "$LIB" in *" "*|*"'"*) echo "lib path has unsafe chars: $LIB"; PROBE=0 ;; esac
  if [ "$PROBE" = 1 ] || [ "$LIB_SHA_OK" = 0 ]; then
    SETUP_RAN=1
    run_root "sh /data/local/tmp/zuxos-b63.sh setup $LIB $OUTD $PROBE" > "$LOG/05-probe-setup.log" 2>&1 || true
    run_root "cat $OUTD/zuxos-b63-setup.log" > "$RAW/probe-setup.log" 2>&1 || true
    tail -60 "$RAW/probe-setup.log"
  fi
else
  echo "ROOT_UNAVAILABLE: skipping device probe script (root_mode=$ROOT_MODE lib=$LIB)" | tee "$LOG/05-probe-setup.log"
  adb_shell "dmesg 2>&1 | grep -iE 'avc.*(netlink|socket)|netlink' | tail -100" > "$RAW/avc-netlink-pre.txt" 2>&1 || true
  adb_shell "dmesg 2>&1 | grep -i 'avc' | tail -50" > "$RAW/avc-all-pre.txt" 2>&1 || true
fi

# ---------- 06 launch + monitor + logcat ----------
echo "=== [06-launch $(date -u +%FT%TZ)] ==="
COMP=$(adb_shell "cmd package resolve-activity --brief $PKG" | tail -1)
case "$COMP" in */*) : ;; *) COMP="" ;; esac
echo "component=$COMP"
{
  echo "component=$COMP"
  echo "focus_pre_launch=$(adb_shell "dumpsys window | grep -E 'mCurrentFocus|mFocusedApp'" | head -4 | tr '\n' '|')"
} > "$RAW/pre-launch-ui.txt" 2>&1
cat "$RAW/pre-launch-ui.txt"

timeout 20 $ADB logcat -c 2>&1 || true
T0N=$(date +%s%N)
echo "t0_utc=$(date -u +%FT%TZ)" > "$RAW/launch.txt"
( if [ -n "$COMP" ]; then timeout 30 $ADB shell "am start -n $COMP" > "$RAW/am-start.txt" 2>&1; echo "am_rc=$?" >> "$RAW/am-start.txt"; else echo "no_component_resolved" > "$RAW/am-start.txt"; fi ) &
AMP=$!

: > "$RAW/pids.tsv"
first_seen_ms=""; dead_ms=""; empty=0; fallback=0
while :; do
  EL=$(( ($(date +%s%N) - T0N) / 1000000 ))
  pids=$(timeout 15 $ADB shell "ps -A | grep LimbusCompany | grep -v grep | awk '{print \$2}'" 2>/dev/null | tr -d '\r' | tr ' ' '\n' | grep -E '^[0-9]+$' | tr '\n' ' ')
  if [ -n "$pids" ]; then
    empty=0
    [ -z "$first_seen_ms" ] && first_seen_ms=$EL
    allt=""
    for p in $pids; do
      ts=$(timeout 10 $ADB shell "ls /proc/$p/task 2>/dev/null | tr '\n' ','; cat /proc/$p/comm 2>/dev/null" 2>/dev/null | tr -d '\r' | tr '\n' ' ')
      allt="$allt$ts;"
    done
    echo "$EL	$pids	$allt" >> "$RAW/pids.tsv"
  else
    empty=$((empty + 1))
    if [ -z "$first_seen_ms" ] && [ "$fallback" = 0 ] && [ "$EL" -gt 2500 ]; then
      fallback=1
      ( timeout 30 $ADB shell "monkey -p $PKG -c android.intent.category.LAUNCHER 1" > "$RAW/monkey-start.txt" 2>&1; echo "monkey_rc=$?" >> "$RAW/monkey-start.txt" ) &
    fi
    if [ -n "$first_seen_ms" ] && [ -z "$dead_ms" ] && [ "$empty" -ge 3 ]; then
      dead_ms=$EL
      break
    fi
  fi
  if [ "$EL" -gt "$MON_CAP_MS" ]; then
    echo "monitor_timeout_ms=$EL" >> "$RAW/launch.txt"
    break
  fi
  sleep 0.12
done
wait "$AMP" 2>/dev/null || true
ENDMS=$(( ($(date +%s%N) - T0N) / 1000000 ))
{
  echo "first_seen_ms=${first_seen_ms:-}"
  echo "dead_ms=${dead_ms:-}"
  echo "loop_end_ms=$ENDMS"
  if [ -n "$dead_ms" ]; then echo "alive_at_end=0"; else echo "alive_at_end=1"; fi
  echo "fallback_monkey_used=$fallback"
  echo "am_start=$(tr '\n' '|' < "$RAW/am-start.txt")"
  [ -f "$RAW/monkey-start.txt" ] && echo "monkey_start=$(tr '\n' '|' < "$RAW/monkey-start.txt")"
} >> "$RAW/launch.txt"
cat "$RAW/launch.txt"

timeout 60 $ADB logcat -d -v threadtime > "$RAW/logcat-dump.txt" 2>&1 || true
grep -aE 'AppSealing|Kill Process|Root_Detection|ErrCode|20059|20063|Process: Sending signal|has died|Zygote.*exited|Start proc .*LimbusCompany|avc: *denied|netlink|LimbusCompany' "$RAW/logcat-dump.txt" | head -400 > "$RAW/logcat-extract.txt" 2>&1 || true
{
  echo "logcat_lines=$(wc -l < "$RAW/logcat-dump.txt")"
  echo "appsealing_lines=$(grep -ac 'AppSealing' "$RAW/logcat-dump.txt" || true)"
  echo "kill_process_lines=$(grep -ac 'Kill Process' "$RAW/logcat-dump.txt" || true)"
  echo "kill_20059_lines=$(grep -acE 'Kill Process.*20059|20059.*Kill Process' "$RAW/logcat-dump.txt" || true)"
  echo "kill_20063_lines=$(grep -acE 'Kill Process.*20063|20063.*Kill Process' "$RAW/logcat-dump.txt" || true)"
  echo "limbus_died_lines=$(grep -ac "$PKG.*has died" "$RAW/logcat-dump.txt" || true)"
  echo "avc_lines=$(grep -ac 'avc: *denied' "$RAW/logcat-dump.txt" || true)"
  echo "netlink_lines=$(grep -ac 'netlink' "$RAW/logcat-dump.txt" || true)"
  echo "start_proc_lines=$(grep -ac "Start proc.*LimbusCompany" "$RAW/logcat-dump.txt" || true)"
} > "$RAW/logcat-summary.txt"
cat "$RAW/logcat-summary.txt"

# ---------- 07 probe finish + pull + cleanup ----------
echo "=== [07-finish $(date -u +%FT%TZ)] ==="
if [ "$SU_OK" = 1 ] && [ "$SETUP_RAN" = 1 ]; then
  run_root "sh /data/local/tmp/zuxos-b63.sh finish $OUTD" > "$LOG/07-probe-finish.log" 2>&1 || true
  run_root "cat $OUTD/zuxos-b63-finish.log" > "$RAW/probe-finish.log" 2>&1 || true
  tail -80 "$RAW/probe-finish.log"
  rm -rf "$RAW/zuxos-out"
  timeout 90 $ADB pull "$OUTD" "$RAW/zuxos-out" > "$LOG/07-pull.log" 2>&1 || true
  cat "$LOG/07-pull.log"
else
  echo "probe finish skipped (root_ok=$SU_OK setup_ran=$SETUP_RAN)"
fi
timeout 30 $ADB shell "am force-stop $PKG" > "$LOG/07-force-stop.log" 2>&1 || true
if [ "$SU_OK" = 1 ]; then
  run_root "rm -rf /data/local/tmp/zuxos-b63*" > "$LOG/07-cleanup-tmp.log" 2>&1 || true
fi
echo "tmp_remaining=$(adb_shell 'ls -d /data/local/tmp/zuxos-b63* 2>/dev/null | wc -l')" | tee -a "$LOG/07-cleanup-tmp.log"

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
step 10-screen-teardown "$ROOT/device/scripts/fixture-screen-teardown.sh" --out "$EVID" --name zuxos-b63-uprobe --mode blank || echo "WARN: screen teardown rc!=0"

# ---------- 11 final state ----------
{
  echo "window_end=$(date -u +%FT%TZ)"
  echo "slot_switch_a_rc=$SWA_RC"
  echo "slot_switch_b_rc=$SWB_RC"
  echo "root_mode=$ROOT_MODE root_ok=$SU_OK probe=$PROBE lib=$LIB lib_sha=$LIB_SHA lib_sha_ok=$LIB_SHA_OK"
  echo "linux_boot_id_final=$(timeout 10 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 "$TAB" 'cat /proc/sys/kernel/random/boot_id' 2>&1)"
} >> "$LOG/00-state.txt"
timeout 30 "$CTL" who > "$LOG/11-who-final.log" 2>&1 || true
cat "$LOG/11-who-final.log"
echo "WINDOW DONE (swa_rc=$SWA_RC swb_rc=$SWB_RC root_mode=$ROOT_MODE root_ok=$SU_OK probe=$PROBE lib_sha_ok=$LIB_SHA_OK)"
