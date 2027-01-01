#!/bin/sh
# Deploy the E8-F v3 same-source pair: stop cell -> install pair -> true restart via user unit ->
# double-green readiness (journal primary + ctl) -> true-restart proof.
# README: droidloom/local-patches/patches/droidloom-e8f-20261230/README.md §3.3
# usage: sh deploy-e8f.sh <MATDIR> <EXPECTED_FILE> <BACKUP_DIR> <OUTDIR>
set -u
MAT=${1:?matdir}; EXPECTED=${2:?expected shafile}; BACKUP=${3:?backupdir}; OUT=${4:?outdir}
TARGET_USER=xuqianhui1001
RUN_UID=1001
ADB="adb -s 10.177.0.2:5555"
INTERPOSER=/usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so
mkdir -p "$OUT"
as_user() { runuser -u "$TARGET_USER" -- env XDG_RUNTIME_DIR=/run/user/$RUN_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$RUN_UID/bus WAYLAND_DISPLAY=wayland-0 "$@"; }
usys() { as_user systemctl --user "$@"; }
log() { printf '%s\n' "$*"; }

log "=== deploy-e8f $(date -u +%FT%TZ) ==="
BOOT0=$(cat /proc/sys/kernel/random/boot_id)
CELL0=$(sha256sum /etc/droidloom/cell.json | awk '{print $1}')
SS_ET0=$(ps -eo etimes,comm | awk '$2=="system_server"{print $1; exit}')
SS_PID0=$(ps -eo pid,comm | awk '$2=="system_server"{print $1; exit}')
log "before boot_id=$BOOT0 cell_json_sha=$CELL0 system_server_etimes=$SS_ET0 system_server_pid=$SS_PID0"
log "before_shas:"; sha256sum /usr/bin/droidloom-supervisor /usr/bin/droidloomd /usr/bin/droidloom-wayland
log "interposer_before=$(sha256sum "$INTERPOSER" 2>&1)"

EXP_SUP=$(awk '$2=="droidloom-supervisor"{print $1}' "$EXPECTED")
EXP_DD=$(awk '$2=="droidloomd"{print $1}' "$EXPECTED")
MAT_SUP=$(sha256sum "$MAT/droidloom-supervisor" 2>/dev/null | awk '{print $1}')
MAT_DD=$(sha256sum "$MAT/droidloomd" 2>/dev/null | awk '{print $1}')
log "expected supervisor=$EXP_SUP droidloomd=$EXP_DD"
log "material supervisor=$MAT_SUP droidloomd=$MAT_DD"
if [ -z "$EXP_SUP" ] || [ -z "$EXP_DD" ] || [ "$MAT_SUP" != "$EXP_SUP" ] || [ "$MAT_DD" != "$EXP_DD" ]; then
  log "DEPLOY_RESULT=FAIL_MATERIAL_SHA"; exit 1
fi
if [ ! -s "$MAT/droidloom-supervisor" ] || [ ! -s "$MAT/droidloomd" ]; then
  log "DEPLOY_RESULT=FAIL_ZERO_BYTE_MATERIAL"; exit 1
fi

log "--- stop ---"
usys stop droidloom.service 2>&1; log "usys_stop_rc=$?"
systemctl stop droidloomd.service 2>&1; log "systemctl_stop_rc=$?"
sleep 1
log "supervisor_comm_count=$(ps -eo comm | grep -c '^droidloom-super')"
log "droidloom_comms=$(ps -eo comm | grep -E '^droidloom' | tr '\n' ',')"

log "--- install pair (only /usr/bin/droidloom-supervisor + /usr/bin/droidloomd) ---"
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
log "interposer_after_install=$(sha256sum "$INTERPOSER" 2>&1)"

log "--- start (user unit true restart; PITFALLS #920) ---"
ST0=$(date +%s)
systemctl start droidloomd.service 2>&1; log "systemctl_start_rc=$?"
usys reset-failed 2>&1 || true
usys start droidloom.service 2>&1; log "usys_start_rc=$?"

PRIMARY=0
i=0
while [ "$i" -lt 30 ]; do
  if [ "$(as_user timeout -k 5 20 journalctl --user -u droidloom.service --since "@$ST0" -o cat 2>/dev/null | grep -c 'Android is ready')" -ge 1 ]; then
    PRIMARY=1; break
  fi
  timeout -k 3 8 $ADB connect 10.177.0.2:5555 >/dev/null 2>&1 || true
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

as_user timeout -k 5 20 journalctl --user -u droidloom.service --since "@$ST0" -o cat > "$OUT/journal-after-start.txt" 2>&1
log "journal_panic_lines=$(grep -cE 'panicked|ABI N !=' "$OUT/journal-after-start.txt")"
log "journal_selinux_lines=$(grep -ci 'selinux' "$OUT/journal-after-start.txt")"
grep -inE 'panicked|ABI N !=|selinux' "$OUT/journal-after-start.txt" | head -30
systemctl --failed --no-legend > "$OUT/systemctl-failed.txt" 2>&1
log "failed_units=$(grep -c . "$OUT/systemctl-failed.txt")"
cat "$OUT/systemctl-failed.txt"
log "--- adb after start ---"
timeout -k 3 8 $ADB connect 10.177.0.2:5555 2>&1 || true
timeout -k 3 8 $ADB devices 2>&1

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
log "interposer_after_start=$(sha256sum "$INTERPOSER" 2>&1)"
log "release=$(grep -oE '"release"[^,]*' /usr/share/droidloom/package.json 2>&1 | head -1)"
ps -eo pid,etimes,comm | grep -E 'droidloom|system_server' > "$OUT/procs-after-start.txt" 2>&1
cat "$OUT/procs-after-start.txt"

if [ "$PRIMARY" = 1 ] && [ "$CTL" = 1 ]; then
  log "DEPLOY_RESULT=READY"
  exit 0
fi
log "DEPLOY_RESULT=NOT_READY"
exit 2
