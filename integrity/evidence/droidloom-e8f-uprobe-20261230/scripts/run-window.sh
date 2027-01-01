#!/bin/bash
# Host-side driver for the E8-F v3 + 20063-block uprobe device window (2026-12-30).
# Single variable: /usr/bin/droidloom-supervisor + /usr/bin/droidloomd pair (E8-F v3) so the
# cell skips ErrCode 20059 and enters the static 20063 block (0x988c4..0x98e18);
# then 14 temporary tracefs uprobes on libcovault-appsec.so internal branch targets.
# Holds the device lock for the WHOLE window: if DEVICE_LOCK_HELD!=1 it re-execs itself under
# device/scripts/device-lock.sh (LOCK_WAIT default 600), which exports DEVICE_LOCK_HELD=1.
# All remote access goes through device/scripts/device-ctl ssh/put/get; remote scripts are POSIX sh.
set -uo pipefail
ROOT=/home/xuqianhui/y700-elden
CTL="$ROOT/device/scripts/device-ctl"
EVID="$ROOT/integrity/evidence/droidloom-e8f-uprobe-20261230"
SCR="$EVID/scripts"
LOG="$EVID/logs"
MAT_SRC="$ROOT/device/out/droidloom-74-e8f/runtime-bins"
EXP_SUP=c0d79c587f94f2337781d380a516b932613bb41751cbe3b373571a0e1e926c24
EXP_DD=d3178ca39643445c489d44120e528fae5ada788b409e672e80cf33a45e2681f6
WAYLAND_SHA=0227461ce972b9b6b24eae46b29f90ac427fbcb847a9449fd0f77bf110fa410b
INTERPOSER_SHA=c4e9e1871e06d98630b4cfb2d8c4bd27a6b91a79a3fca658d2ffce2282d5a944

if [ "${DEVICE_LOCK_HELD:-0}" != 1 ]; then
  echo "[run-window] no device lock held -> re-exec under device-lock.sh (LOCK_WAIT=${LOCK_WAIT:-600})"
  exec env LOCK_WAIT="${LOCK_WAIT:-600}" "$ROOT/device/scripts/device-lock.sh" -w "${LOCK_WAIT:-600}" bash "$0" "$@"
fi
export DEVICE_LOCK_HELD=1
export S_TIMEOUT=600
echo "[run-window] device lock held (DEVICE_LOCK_HELD=1 pid=$$)"

mkdir -p "$LOG" "$EVID/device-results" "$EVID/restore"
TS=$(date -u +%Y%m%dT%H%M%SZ)
BACKUP="/root/droidloom-backup-e8f-uprobe-$TS"
WIN=/tmp/droidloom-e8f-uprobe-window
MAT=/tmp/droidloom-e8f-uprobe-mat
RS=/tmp/droidloom-e8f-uprobe-scripts
{
  echo "window_start=$(date -u +%FT%TZ)"
  echo "lock=DEVICE_LOCK_HELD=1 pid=$$"
  echo "backup=$BACKUP"
  echo "expected_supervisor=$EXP_SUP"
  echo "expected_droidloomd=$EXP_DD"
  echo "expected_wayland=$WAYLAND_SHA"
  echo "expected_interposer=$INTERPOSER_SHA"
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

ssh_cmd() { "$CTL" ssh "$@"; }

# ---------- 00 upload scripts + new pair ----------
upload_all() {
  set -e
  "$CTL" ssh "mkdir -p $RS $MAT $WIN"
  for f in "$SCR"/*.sh; do
    b=$(basename "$f")
    "$CTL" put "$f" "$RS/$b" --mode 755
  done
  "$CTL" put "$MAT_SRC/droidloom-supervisor" "$MAT/droidloom-supervisor" --mode 755
  "$CTL" put "$MAT_SRC/droidloomd" "$MAT/droidloomd" --mode 755
  printf '%s  droidloom-supervisor\n%s  droidloomd\n' "$EXP_SUP" "$EXP_DD" > "$LOG/EXPECTED-e8f.sha256"
  "$CTL" put "$LOG/EXPECTED-e8f.sha256" "$MAT/EXPECTED.sha256" --mode 644
}
if ! step 00-upload upload_all; then
  echo "HALT: upload failed"; exit 1
fi

# ---------- 01 preflight (read-only) ----------
step 01-preflight ssh_cmd "sh $RS/preflight.sh 2>&1 | tee $WIN/preflight.txt" || { echo "HALT: preflight failed"; exit 1; }
BASE_BOOT=$(grep -m1 '^boot_id=' "$LOG/01-preflight.log" | cut -d= -f2-)
BASE_CELL=$(grep -m1 '^cell_json_sha=' "$LOG/01-preflight.log" | cut -d= -f2-)
BASE_MOUNTS=$(grep -oE '^[0-9]+ /proc/self/mounts' "$LOG/01-preflight.log" | head -1 | awk '{print $1}')
BASE_MOUNTS=${BASE_MOUNTS:-332}
BASE_DDL=$(grep -A2 -E '^[0-9]+ /proc/self/mounts' "$LOG/01-preflight.log" | sed -n '2p' | tr -dc '0-9')
{
  echo "BASE_BOOT=$BASE_BOOT"
  echo "BASE_CELL=$BASE_CELL"
  echo "BASE_MOUNTS=$BASE_MOUNTS"
  echo "BASE_DDL=$BASE_DDL"
} >> "$LOG/00-state.txt"
echo "baseline: boot_id=$BASE_BOOT cell_json=$BASE_CELL shell_mounts_lines=$BASE_MOUNTS droidloom_mount_lines=$BASE_DDL"

# ---------- 02 backup (before any write) ----------
step 02-backup ssh_cmd "sh $RS/backup.sh $BACKUP 2>&1 | tee $WIN/backup.log" || { echo "HALT: backup failed"; exit 1; }
grep -q 'backup_zero_byte=0' "$LOG/02-backup.log" || { echo "HALT: backup has zero-byte files"; exit 1; }
grep -q 'sha_check_rc=0' "$LOG/02-backup.log" || { echo "HALT: backup sha check not clean"; exit 1; }

# ---------- 03 upload verify: material pair sha on device must equal expected ----------
verify_mat() {
  "$CTL" ssh "cd $MAT && sha256sum droidloom-supervisor droidloomd; echo ---; sha256sum -c EXPECTED.sha256; echo mat_check_rc=\$?; ls -l $MAT"
}
step 03-upload-verify verify_mat || { echo "HALT: material upload verify failed"; exit 1; }
grep -q "$EXP_SUP" "$LOG/03-upload-verify.log" || { echo "HALT: supervisor material sha mismatch"; exit 1; }
grep -q "$EXP_DD" "$LOG/03-upload-verify.log" || { echo "HALT: droidloomd material sha mismatch"; exit 1; }
grep -q 'mat_check_rc=0' "$LOG/03-upload-verify.log" || { echo "HALT: material sha256sum -c not clean"; exit 1; }
echo "material pair verified on device (supervisor=$EXP_SUP droidloomd=$EXP_DD)"

# ---------- 04 deploy E8-F pair ----------
DEPLOY_OK=0
step 04-deploy ssh_cmd "sh $RS/deploy-e8f.sh $MAT $MAT/EXPECTED.sha256 $BACKUP $WIN/deploy 2>&1 | tee $WIN/deploy.log"
if grep -q 'DEPLOY_RESULT=READY' "$LOG/04-deploy.log"; then
  DEPLOY_OK=1
  echo "E8-F deploy READY"
else
  echo "E8-F deploy NOT READY -> immediate rollback, skip uprobe capture"
  echo "E8F_DEPLOY_NOT_READY" > "$LOG/05-uprobe-capture.skipped"
fi

# ---------- 05 uprobe capture (only if deploy READY) ----------
CAPTURE_OK=0
if [ "$DEPLOY_OK" = 1 ]; then
  step 05-uprobe-capture ssh_cmd "sh $RS/cell-uprobe-b63.sh $WIN/capture b63 2>&1 | tee $WIN/capture-console.log"
  if grep -q 'cell-uprobe-b63 (b63) end' "$LOG/05-uprobe-capture.log"; then
    CAPTURE_OK=1
    echo "uprobe capture completed"
  else
    echo "uprobe capture did not reach end marker"
  fi
else
  echo "skip 05-uprobe-capture (deploy_ok=$DEPLOY_OK)"
  echo "skip 05-uprobe-capture (deploy_ok=$DEPLOY_OK)" > "$LOG/05-uprobe-capture.log"
fi

# ---------- 06 rollback (always: restore original pair, true restart, verify) ----------
RB_OK=0
step 06-rollback ssh_cmd "sh $RS/rollback-e8f.sh $BACKUP $WIN/rollback $BASE_MOUNTS 2>&1 | tee $WIN/rollback.log"
if grep -q 'ROLLBACK_RESULT=READY' "$LOG/06-rollback.log"; then RB_OK=1; echo "rollback READY"; else echo "rollback NOT READY"; fi
step 06b-cell-readback-after-rollback ssh_cmd "sh $RS/cell-readback.sh $BASE_MOUNTS $WIN/cell-readback-after-rollback post-rollback 2>&1 | tee $WIN/cell-readback-after-rollback.log"

# ---------- 06c tracefs readback (expect buffer=7 tracing_on=1 kprobe=0 uprobe=0) ----------
step 06c-tracefs-readback ssh_cmd "sh $RS/tracefs-readback.sh 2>&1 | tee $WIN/tracefs-readback.txt"

# ---------- 07 fetch results tar ----------
step 07-tar ssh_cmd "cd /tmp && tar czf /tmp/droidloom-e8f-uprobe-results.tar.gz droidloom-e8f-uprobe-window"
step 07-get "$CTL" get /tmp/droidloom-e8f-uprobe-results.tar.gz "$EVID/device-results.tar.gz"
step 07-extract bash -c "tar xzf '$EVID/device-results.tar.gz' -C '$EVID/device-results' --strip-components=1 && echo results_extracted"

# ---------- 08 cleanup /tmp on tablet ----------
step 08-cleanup ssh_cmd "sh $RS/cleanup.sh 2>&1 | tee $WIN/cleanup.log"
step 08b-cleanup-scripts ssh_cmd "rm -rf $RS; ls -ld /tmp/droidloom-e8f-uprobe* 2>&1; echo TMP_CLEAN_REMAINING=\$(ls -d /tmp/droidloom-e8f-uprobe* 2>/dev/null | wc -l)"

# ---------- 09 screen teardown (Linux panel blank) ----------
step 09-screen-teardown "$ROOT/device/scripts/fixture-screen-teardown.sh" --out "$EVID" --name droidloom-e8f-uprobe --mode blank

# ---------- 10 final who ----------
step 10-who-final "$CTL" who


echo "window_end=$(date -u +%FT%TZ)" >> "$LOG/00-state.txt"
echo "WINDOW DONE (deploy_ok=$DEPLOY_OK capture_ok=$CAPTURE_OK rollback_ok=$RB_OK)"
