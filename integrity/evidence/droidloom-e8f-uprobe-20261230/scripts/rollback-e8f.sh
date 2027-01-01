#!/bin/sh
# Roll back /usr/bin/droidloom* from the pre-deploy backup, true-restart cell, verify restored shas
# equal the backup, and read back cell /sys/fs/selinux/{load,enforce} == ENOENT again.
# usage: sh rollback-e8f.sh <BACKUP_DIR> <OUTDIR> <BASELINE_SHELL_MOUNTS_LINES>
set -u
B=${1:?backupdir}; OUT=${2:?outdir}; BASE=${3:-332}
TARGET_USER=xuqianhui1001
RUN_UID=1001
ADB="adb -s 10.177.0.2:5555"
INTERPOSER=/usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so
mkdir -p "$OUT"
as_user() { runuser -u "$TARGET_USER" -- env XDG_RUNTIME_DIR=/run/user/$RUN_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$RUN_UID/bus WAYLAND_DISPLAY=wayland-0 "$@"; }
usys() { as_user systemctl --user "$@"; }
log() { printf '%s\n' "$*"; }

log "=== rollback-e8f $(date -u +%FT%TZ) backup=$B ==="
BOOT0=$(cat /proc/sys/kernel/random/boot_id)
CELL0=$(sha256sum /etc/droidloom/cell.json | awk '{print $1}')
SS_ET0=$(ps -eo etimes,comm | awk '$2=="system_server"{print $1; exit}')
SS_PID0=$(ps -eo pid,comm | awk '$2=="system_server"{print $1; exit}')
log "before_rollback boot_id=$BOOT0 cell_json_sha=$CELL0 system_server_etimes=$SS_ET0 system_server_pid=$SS_PID0"
log "backup_sha_check_before:"
( cd "$B" && sha256sum -c SHA256SUMS.before ) 2>&1
log "backup_sha_check_before_rc=$?"

log "--- stop ---"
usys stop droidloom.service 2>&1; log "usys_stop_rc=$?"
systemctl stop droidloomd.service 2>&1; log "systemctl_stop_rc=$?"
sleep 1
log "supervisor_comm_count=$(ps -eo comm | grep -c '^droidloom-super')"

log "--- restore full /usr/bin/droidloom* from backup ---"
cp -a "$B"/droidloom* /usr/bin/ 2>&1; log "cp_restore_rc=$?"
sha256sum /usr/bin/droidloom* > "$OUT/usr_bin_after_restore.sha256" 2>&1
cat "$OUT/usr_bin_after_restore.sha256"
log "restore_sha_check (each restored file vs backup SHA256SUMS.before):"
( cd "$B" && sha256sum -c SHA256SUMS.before ) 2>&1
log "restore_sha_check_rc=$?"
log "usr_bin_count=$(ls /usr/bin/droidloom* | wc -l) zero_byte=$(find /usr/bin -maxdepth 1 -name 'droidloom*' -size 0 | wc -l)"
log "resident_shas:"; sha256sum /usr/bin/droidloom-supervisor /usr/bin/droidloomd /usr/bin/droidloom-wayland
log "interposer=$(sha256sum "$INTERPOSER" 2>&1)"

log "--- start ---"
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

as_user timeout -k 5 20 journalctl --user -u droidloom.service --since "@$ST0" -o cat > "$OUT/journal-after-rollback.txt" 2>&1
log "journal_panic_lines=$(grep -cE 'panicked|ABI N !=' "$OUT/journal-after-rollback.txt")"
systemctl --failed --no-legend > "$OUT/systemctl-failed.txt" 2>&1
log "failed_units=$(grep -c . "$OUT/systemctl-failed.txt")"
cat "$OUT/systemctl-failed.txt"
BOOT1=$(cat /proc/sys/kernel/random/boot_id)
CELL1=$(sha256sum /etc/droidloom/cell.json | awk '{print $1}')
SS_ET1=$(ps -eo etimes,comm | awk '$2=="system_server"{print $1; exit}')
SS_PID1=$(ps -eo pid,comm | awk '$2=="system_server"{print $1; exit}')
log "after_rollback boot_id=$BOOT1 cell_json_sha=$CELL1 system_server_etimes=$SS_ET1 system_server_pid=$SS_PID1"
if [ "$BOOT0" = "$BOOT1" ]; then log "boot_id_unchanged=1"; else log "boot_id_unchanged=0"; fi
if [ "$CELL0" = "$CELL1" ]; then log "cell_json_sha_unchanged=1"; else log "cell_json_sha_unchanged=0"; fi
TR=0
if [ -n "$SS_ET0" ] && [ -n "$SS_ET1" ] && [ "$SS_ET1" -lt "$SS_ET0" ]; then TR=1; fi
if [ -n "$SS_PID0" ] && [ -n "$SS_PID1" ] && [ "$SS_PID0" != "$SS_PID1" ]; then TR=1; fi
log "true_restart=$TR"
log "release=$(grep -oE '"release"[^,]*' /usr/share/droidloom/package.json 2>&1 | head -1)"

log "--- cell readback after rollback (expect selinux nodes ENOENT again) ---"
timeout -k 3 8 $ADB connect 10.177.0.2:5555 >/dev/null 2>&1 || true
timeout -k 3 8 $ADB devices 2>&1 | tee "$OUT/adb-devices-after-rollback.txt"
timeout 60 $ADB shell 'stat /sys/fs/selinux/load 2>&1; echo load_stat_rc=$?; stat /sys/fs/selinux/enforce 2>&1; echo enforce_stat_rc=$?; stat /sys/fs/selinux 2>&1; echo dir_stat_rc=$?; ls -l /selinux_version 2>&1; echo selinux_version_ls_rc=$?; wc -l /proc/self/mounts; grep -c droidloom /proc/self/mounts; getenforce; echo getenforce_rc=$?' | tee "$OUT/cell-readback-after-rollback.txt" 2>&1

if [ "$PRIMARY" = 1 ] && [ "$CTL" = 1 ]; then
  log "ROLLBACK_RESULT=READY"
  exit 0
fi
log "ROLLBACK_RESULT=NOT_READY"
exit 2
