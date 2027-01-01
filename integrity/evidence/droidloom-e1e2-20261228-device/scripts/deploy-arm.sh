#!/bin/sh
# Deploy one E1/E2 arm: stop cell -> install same-source pair -> true restart via user unit ->
# double-green readiness (journal primary + ctl) -> true-restart proof + cell probe.
# usage: sh deploy-arm.sh <ARM> <MATDIR> <EXPECTED_SHAFILE> <BACKUP_DIR> <OUTDIR>
set -u
ARM=${1:?arm}; MAT=${2:?matdir}; EXPECTED=${3:?shafile}; BACKUP=${4:?backupdir}; OUT=${5:?outdir}
TARGET_USER=xuqianhui1001
RUN_UID=1001
ADB="adb -s 10.177.0.2:5555"
mkdir -p "$OUT"
as_user() { runuser -u "$TARGET_USER" -- env XDG_RUNTIME_DIR=/run/user/$RUN_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$RUN_UID/bus WAYLAND_DISPLAY=wayland-0 "$@"; }
usys() { as_user systemctl --user "$@"; }
log() { printf '%s\n' "$*"; }

log "=== deploy-arm $ARM $(date -u +%FT%TZ) ==="
BOOT0=$(cat /proc/sys/kernel/random/boot_id)
CELL0=$(sha256sum /etc/droidloom/cell.json | awk '{print $1}')
SS_ET0=$(ps -eo etimes,comm | awk '$2=="system_server"{print $1; exit}')
SS_PID0=$(ps -eo pid,comm | awk '$2=="system_server"{print $1; exit}')
log "before boot_id=$BOOT0 cell_json_sha=$CELL0 system_server_etimes=$SS_ET0 system_server_pid=$SS_PID0"
log "before_shas:"; sha256sum /usr/bin/droidloom-supervisor /usr/bin/droidloomd /usr/bin/droidloom-wayland

EXP_SUP=$(awk -v a="$ARM" '$2==a"/droidloom-supervisor"{print $1}' "$EXPECTED")
EXP_DD=$(awk -v a="$ARM" '$2==a"/droidloomd"{print $1}' "$EXPECTED")
MAT_SUP=$(sha256sum "$MAT/droidloom-supervisor" 2>/dev/null | awk '{print $1}')
MAT_DD=$(sha256sum "$MAT/droidloomd" 2>/dev/null | awk '{print $1}')
log "expected supervisor=$EXP_SUP droidloomd=$EXP_DD"
log "material supervisor=$MAT_SUP droidloomd=$MAT_DD"
if [ -z "$EXP_SUP" ] || [ -z "$EXP_DD" ] || [ "$MAT_SUP" != "$EXP_SUP" ] || [ "$MAT_DD" != "$EXP_DD" ]; then
  log "DEPLOY_RESULT=FAIL_MATERIAL_SHA"; exit 1
fi

log "--- stop ---"
usys stop droidloom.service 2>&1; log "usys_stop_rc=$?"
systemctl stop droidloomd.service 2>&1; log "systemctl_stop_rc=$?"
sleep 1
log "supervisor_comm_count=$(ps -eo comm | grep -c '^droidloom-super')"
log "droidloom_comms=$(ps -eo comm | grep -E '^droidloom' | tr '\n' ',')"

log "--- install pair ---"
install -m 0755 "$MAT/droidloom-supervisor" /usr/bin/droidloom-supervisor; log "install_supervisor_rc=$?"
install -m 0755 "$MAT/droidloomd" /usr/bin/droidloomd; log "install_droidloomd_rc=$?"
if [ ! -s /usr/bin/droidloom-supervisor ] || [ ! -s /usr/bin/droidloomd ]; then
  log "DEPLOY_RESULT=FAIL_ZERO_BYTE"; exit 1
fi
R_SUP=$(sha256sum /usr/bin/droidloom-supervisor | awk '{print $1}')
R_DD=$(sha256sum /usr/bin/droidloomd | awk '{print $1}')
R_WL=$(sha256sum /usr/bin/droidloom-wayland | awk '{print $1}')
log "readback supervisor=$R_SUP droidloomd=$R_DD wayland=$R_WL"
if [ "$R_SUP" != "$EXP_SUP" ] || [ "$R_DD" != "$EXP_DD" ]; then
  log "DEPLOY_RESULT=FAIL_READBACK_SHA"; exit 1
fi
if [ "$R_WL" != "0227461ce972b9b6b24eae46b29f90ac427fbcb847a9449fd0f77bf110fa410b" ]; then
  log "DEPLOY_RESULT=FAIL_WAYLAND_CHANGED"; exit 1
fi
log "usr_bin_count=$(ls /usr/bin/droidloom* | wc -l) zero_byte=$(find /usr/bin -maxdepth 1 -name 'droidloom*' -size 0 | wc -l)"

log "--- start (user unit true restart; PITFALLS #920) ---"
ST0=$(date +%s)
systemctl start droidloomd.service 2>&1; log "systemctl_start_rc=$?"
usys reset-failed 2>&1 || true
usys start droidloom.service 2>&1; log "usys_start_rc=$?"

PRIMARY=0
i=0
while [ "$i" -lt 24 ]; do
  if [ "$(as_user timeout -k 5 20 journalctl --user -u droidloom.service -n 200 -o cat 2>/dev/null | grep -c 'Android is ready')" -ge 1 ]; then
    PRIMARY=1; break
  fi
  if [ "$(timeout -k 3 8 $ADB shell getprop sys.boot_completed 2>/dev/null | tr -d '\r\n')" = 1 ]; then
    PRIMARY=1; break
  fi
  sleep 5
  i=$((i + 1))
done
ST1=$(date +%s)
log "primary_green=$PRIMARY primary_wait_s=$((ST1 - ST0))"

CTL=0
if [ "$PRIMARY" = 1 ]; then
  j=0
  while [ "$j" -lt 12 ]; do
    _c=$(as_user timeout -k 5 20 droidloomctl status 2>/dev/null)
    if printf '%s' "$_c" | grep -qi ready; then
      CTL=1
      log "ctl_status_ready=1 ctl_text=$(printf '%s' "$_c" | tr '\n' '|')"
      break
    fi
    sleep 5
    j=$((j + 1))
  done
fi
log "ctl_green=$CTL"

as_user timeout -k 5 20 journalctl --user -u droidloom.service -n 200 -o cat > "$OUT/journal-after-start.txt" 2>&1
log "journal_panic_lines=$(grep -cE 'panicked|ABI N !=' "$OUT/journal-after-start.txt")"
log "journal_sysmodule_lines=$(grep -c '/sys/module' "$OUT/journal-after-start.txt")"
grep -nE 'panicked|ABI N !=|/sys/module' "$OUT/journal-after-start.txt" | head -30
systemctl --failed --no-legend > "$OUT/systemctl-failed.txt" 2>&1
log "failed_units=$(grep -c . "$OUT/systemctl-failed.txt")"
cat "$OUT/systemctl-failed.txt"

BOOT1=$(cat /proc/sys/kernel/random/boot_id)
CELL1=$(sha256sum /etc/droidloom/cell.json | awk '{print $1}')
SS_ET1=$(ps -eo etimes,comm | awk '$2=="system_server"{print $1; exit}')
SS_PID1=$(ps -eo pid,comm | awk '$2=="system_server"{print $1; exit}')
log "after boot_id=$BOOT1 cell_json_sha=$CELL1 system_server_etimes=$SS_ET1 system_server_pid=$SS_PID1"
if [ "$BOOT0" = "$BOOT1" ]; then log "boot_id_unchanged=1"; else log "boot_id_unchanged=0"; fi
if [ "$CELL0" = "$CELL1" ]; then log "cell_json_sha_unchanged=1"; else log "cell_json_sha_unchanged=0"; fi
TR=0
if [ -n "$SS_ET0" ] && [ -n "$SS_ET1" ] && [ "$SS_ET1" -lt "$SS_ET0" ]; then TR=1; fi
if [ -n "$SS_PID0" ] && [ -n "$SS_PID1" ] && [ "$SS_PID0" != "$SS_PID1" ]; then TR=1; fi
log "true_restart=$TR"

log "--- cell probe ---"
$ADB shell sh -s < /tmp/e1e2-scripts/cell-probe.sh 2>&1 | tee "$OUT/cell-probe.txt"
log "host_sys_module_count=$(ls /sys/module 2>/dev/null | wc -l)"
log "host_sys_entries=$(ls /sys 2>/dev/null | tr '\n' ' ')"
log "host_loop_max_part=$(cat /sys/module/loop/parameters/max_part 2>&1)"
ps -eo pid,etimes,comm | grep -E 'droidloom|system_server' > "$OUT/procs-after-start.txt" 2>&1
cat "$OUT/procs-after-start.txt"

if [ "$PRIMARY" = 1 ] && [ "$CTL" = 1 ]; then
  log "DEPLOY_RESULT=READY"
  exit 0
fi
log "DEPLOY_RESULT=NOT_READY"
exit 2
