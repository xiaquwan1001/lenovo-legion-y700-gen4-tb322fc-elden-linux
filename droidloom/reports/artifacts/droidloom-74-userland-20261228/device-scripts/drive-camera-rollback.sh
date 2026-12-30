#!/bin/bash
# drive-camera-rollback.sh — host driver: rollback camera-v1.json, restart cell, read back baseline
set -uo pipefail
cd "$(dirname "$0")/../../../../.." || exit 1
A=droidloom/reports/artifacts/droidloom-74-userland-20261228
LOG="$A/logs/17-camera-rollback.txt"
{
  device/scripts/device-lock.sh bash -c '
    A=droidloom/reports/artifacts/droidloom-74-userland-20261228
    echo "==== rollback-camera.sh ===="
    device/scripts/device-ctl put "$A/device-scripts/rollback-camera.sh" /tmp/droidloom-74-review/rollback-camera.sh --mode 755 || exit 1
    S_TIMEOUT=30 device/scripts/device-ctl ssh "sh /tmp/droidloom-74-review/rollback-camera.sh"
    echo "==== restart-cell.sh (rollback/baseline state) ===="
    S_TIMEOUT=290 device/scripts/device-ctl ssh "sh /tmp/droidloom-74-review/restart-cell.sh"
    echo "==== read-camera.sh (after rollback cycle) ===="
    S_TIMEOUT=60 device/scripts/device-ctl ssh "sh /tmp/droidloom-74-review/read-camera.sh"
  '
  echo "RC_DRIVE_ROLLBACK=$?"
} > "$LOG" 2>&1
cat "$LOG"
