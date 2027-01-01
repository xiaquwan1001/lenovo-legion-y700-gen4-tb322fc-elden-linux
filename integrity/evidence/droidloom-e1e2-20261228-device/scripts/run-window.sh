#!/bin/bash
# Host-side driver for the E1/E2 single-variable device window (task t-20261228-a01c26).
# MUST be launched via device/scripts/device-lock.sh so the whole window holds the device lock.
set -uo pipefail
ROOT=/home/xuqianhui/y700-elden
CTL="$ROOT/device/scripts/device-ctl"
EVID="$ROOT/integrity/evidence/droidloom-e1e2-20261228-device"
SCR="$EVID/scripts"
LOG="$EVID/logs"
TB=/home/xuqianhui/.pi/agent/bin/taskboard
TID=t-20261228-a01c26
TOK=fc20c9a160dc1c0d018083e0e6edce8d
mkdir -p "$LOG" "$EVID/device-results"
export DEVICE_LOCK_HELD=1
export S_TIMEOUT=300
TS=$(date -u +%Y%m%dT%H%M%SZ)
BACKUP="/root/droidloom-backup-e1e2-$TS"
echo "window_start=$(date -u +%FT%TZ) backup=$BACKUP" > "$LOG/00-state.txt"
cat "$LOG/00-state.txt"

HB() {
  "$TB" heartbeat "$TID" --token "$TOK" >/dev/null 2>&1 || true
  "$TB" progress "$TID" --token "$TOK" --note "$1" >/dev/null 2>&1 || true
  echo "HB: $1"
}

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

HB "window-start lock-held backup=$BACKUP"

# --- 0. upload scripts + materials ---
upload_all() {
  set -e
  "$CTL" ssh "mkdir -p /tmp/e1e2-scripts /tmp/droidloom-e1e2/e1 /tmp/droidloom-e1e2/e2 /tmp/droidloom-e1e2/resident74"
  for f in "$SCR"/*.sh; do
    b=$(basename "$f")
    "$CTL" put "$f" "/tmp/e1e2-scripts/$b" --mode 755
  done
  "$CTL" put "$ROOT/device/out/droidloom-74-e1e2/e1/droidloom-supervisor" /tmp/droidloom-e1e2/e1/droidloom-supervisor --mode 755
  "$CTL" put "$ROOT/device/out/droidloom-74-e1e2/e1/droidloomd" /tmp/droidloom-e1e2/e1/droidloomd --mode 755
  "$CTL" put "$ROOT/device/out/droidloom-74-e1e2/e2/droidloom-supervisor" /tmp/droidloom-e1e2/e2/droidloom-supervisor --mode 755
  "$CTL" put "$ROOT/device/out/droidloom-74-e1e2/e2/droidloomd" /tmp/droidloom-e1e2/e2/droidloomd --mode 755
  "$CTL" put "$ROOT/device/out/droidloom-74-e1e2/SHA256SUMS" /tmp/droidloom-e1e2/SHA256SUMS --mode 644
  "$CTL" put "$ROOT/device/out/droidloom-74/runtime-bins/droidloom-supervisor" /tmp/droidloom-e1e2/resident74/droidloom-supervisor --mode 755
  "$CTL" put "$ROOT/device/out/droidloom-74/runtime-bins/droidloomd" /tmp/droidloom-e1e2/resident74/droidloomd --mode 755
  "$CTL" put "$ROOT/device/out/droidloom-74/runtime-bins/SHA256SUMS" /tmp/droidloom-e1e2/resident74/SHA256SUMS --mode 644
}
if ! step 00-upload upload_all; then
  echo "HALT: upload failed"; exit 1
fi

# --- 1. preflight ---
step 01-preflight ssh_cmd "sh /tmp/e1e2-scripts/preflight.sh" || { echo "HALT: preflight failed"; exit 1; }

# --- 2. backup all /usr/bin/droidloom* ---
step 02-backup ssh_cmd "sh /tmp/e1e2-scripts/backup.sh $BACKUP" || { echo "HALT: backup failed"; exit 1; }
grep -q 'backup_zero_byte=0' "$LOG/02-backup.log" || { echo "HALT: backup has zero-byte files"; exit 1; }
grep -q '失败\|FAILED' "$LOG/02-backup.log" && { echo "HALT: backup sha check not clean"; exit 1; }

# --- 3. baseline launch before E1 (today baseline 3 criteria) ---
step 03-baseline-pre-e1 ssh_cmd "sh /tmp/e1e2-scripts/capture-launch.sh /tmp/e1e2-20261228/baseline-pre-e1 pre-e1"
HB "preflight+backup+baseline-pre-e1 done"

# --- 4. E1 deploy ---
E1_DEPLOY_RC=0
step 04-e1-deploy ssh_cmd "sh /tmp/e1e2-scripts/deploy-arm.sh e1 /tmp/droidloom-e1e2/e1 /tmp/droidloom-e1e2/SHA256SUMS $BACKUP /tmp/e1e2-20261228/e1-deploy" || E1_DEPLOY_RC=$?
if grep -q 'DEPLOY_RESULT=READY' "$LOG/04-e1-deploy.log"; then
  echo "E1 deploy READY"
  # --- 5. E1 launch + capture ---
  step 05-e1-capture ssh_cmd "sh /tmp/e1e2-scripts/capture-launch.sh /tmp/e1e2-20261228/e1-capture e1"
else
  echo "E1 deploy NOT READY (rc=$E1_DEPLOY_RC) -> immediate rollback, skip E1 capture"
  echo "E1_DEPLOY_NOT_READY" > "$LOG/05-e1-capture.skipped"
fi

# --- 6. rollback E1 ---
RB1_OK=0
step 06-rollback-e1 ssh_cmd "sh /tmp/e1e2-scripts/rollback.sh $BACKUP /tmp/e1e2-20261228/rollback-e1"
if grep -q 'ROLLBACK_RESULT=READY' "$LOG/06-rollback-e1.log"; then RB1_OK=1; echo "E1 rollback READY"; else echo "HALT?: E1 rollback NOT READY"; fi
HB "E1 arm done; rollback_e1_ready=$RB1_OK"

if [ "$RB1_OK" = 0 ]; then
  echo "HALT: rollback after E1 not READY; skip E2; capture final readback"
  step 12-final-readback ssh_cmd "sh /tmp/e1e2-scripts/final-readback.sh"
  step 13-tar ssh_cmd "cd /tmp && tar czf /tmp/e1e2-results.tar.gz e1e2-20261228"
  "$CTL" get /tmp/e1e2-results.tar.gz "$EVID/device-results.tar.gz" || true
  tar xzf "$EVID/device-results.tar.gz" -C "$EVID/device-results" --strip-components=1 || true
  step 13b-cleanup ssh_cmd "sh /tmp/e1e2-scripts/cleanup.sh"
  "$CTL" ssh "rm -rf /tmp/e1e2-scripts; ls -ld /tmp/e1e2* /tmp/droidloom-e1e2* 2>&1; echo TMP_CLEAN=\$(ls -d /tmp/e1e2* /tmp/droidloom-e1e2* 2>/dev/null | wc -l)"
  exit 3
fi

# --- 7. baseline negative control after E1 rollback (also E2 pre-arm baseline) ---
step 07-baseline-post-e1 ssh_cmd "sh /tmp/e1e2-scripts/capture-launch.sh /tmp/e1e2-20261228/baseline-post-e1 post-e1"

# --- 8. E2 deploy ---
step 08-e2-deploy ssh_cmd "sh /tmp/e1e2-scripts/deploy-arm.sh e2 /tmp/droidloom-e1e2/e2 /tmp/droidloom-e1e2/SHA256SUMS $BACKUP /tmp/e1e2-20261228/e2-deploy"
if grep -q 'DEPLOY_RESULT=READY' "$LOG/08-e2-deploy.log"; then
  echo "E2 deploy READY"
  step 09-e2-capture ssh_cmd "sh /tmp/e1e2-scripts/capture-launch.sh /tmp/e1e2-20261228/e2-capture e2"
else
  echo "E2 deploy NOT READY -> immediate rollback, skip E2 capture"
  echo "E2_DEPLOY_NOT_READY" > "$LOG/09-e2-capture.skipped"
fi

# --- 10. rollback E2 ---
RB2_OK=0
step 10-rollback-e2 ssh_cmd "sh /tmp/e1e2-scripts/rollback.sh $BACKUP /tmp/e1e2-20261228/rollback-e2"
if grep -q 'ROLLBACK_RESULT=READY' "$LOG/10-rollback-e2.log"; then RB2_OK=1; echo "E2 rollback READY"; else echo "E2 rollback NOT READY"; fi
HB "E2 arm done; rollback_e2_ready=$RB2_OK"

# --- 11. baseline negative control after E2 rollback ---
step 11-baseline-post-e2 ssh_cmd "sh /tmp/e1e2-scripts/capture-launch.sh /tmp/e1e2-20261228/baseline-post-e2 post-e2"

# --- 12. final readback (pre-cleanup) ---
step 12-final-readback ssh_cmd "sh /tmp/e1e2-scripts/final-readback.sh"

# --- 13. fetch results tar, then cleanup /tmp ---
step 13-tar ssh_cmd "cd /tmp && tar czf /tmp/e1e2-results.tar.gz e1e2-20261228"
step 13-get "$CTL" get /tmp/e1e2-results.tar.gz "$EVID/device-results.tar.gz"
tar xzf "$EVID/device-results.tar.gz" -C "$EVID/device-results" --strip-components=1 && echo "results extracted"
step 13b-cleanup ssh_cmd "sh /tmp/e1e2-scripts/cleanup.sh"
step 13c-cleanup-scripts ssh_cmd "rm -rf /tmp/e1e2-scripts; ls -ld /tmp/e1e2* /tmp/droidloom-e1e2* 2>&1; echo TMP_CLEAN_REMAINING=\$(ls -d /tmp/e1e2* /tmp/droidloom-e1e2* 2>/dev/null | wc -l)"

# --- 14. screen teardown (Linux panel blank) ---
step 14-screen-teardown "$ROOT/device/scripts/fixture-screen-teardown.sh" --out "$EVID" --name droidloom-e1e2 --mode blank

# --- 15. final who ---
step 15-who-final "$CTL" who

echo "window_end=$(date -u +%FT%TZ)" >> "$LOG/00-state.txt"
HB "window-complete backup=$BACKUP"
echo "WINDOW DONE"
