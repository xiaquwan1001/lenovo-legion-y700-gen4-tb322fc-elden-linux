#!/bin/bash
# drive-camera-on.sh — host-side driver (run from repo root):
# put restart-cell.sh + read-camera.sh, execute real cell restart (camera-v1.json=on state), read camera count.
# Output: logs/11-camera-on-restart.txt
set -uo pipefail
cd "$(dirname "$0")/../../../../.." || exit 1
A=droidloom/reports/artifacts/droidloom-74-userland-20261228
LOG="$A/logs/11-camera-on-restart.txt"
: > "$LOG"
device/scripts/device-lock.sh bash -c '
  A=droidloom/reports/artifacts/droidloom-74-userland-20261228
  device/scripts/device-ctl put "$A/device-scripts/restart-cell.sh" /tmp/droidloom-74-review/restart-cell.sh --mode 755 || exit 1
  device/scripts/device-ctl put "$A/device-scripts/read-camera.sh" /tmp/droidloom-74-review/read-camera.sh --mode 755 || exit 1
  echo "==== restart-cell.sh (with camera-v1.json webcams=true) ===="
  S_TIMEOUT=290 device/scripts/device-ctl ssh "sh /tmp/droidloom-74-review/restart-cell.sh"
  echo "RC_RESTART(cycle1)=$?"
  echo "==== read-camera.sh (after cycle1) ===="
  S_TIMEOUT=60 device/scripts/device-ctl ssh "sh /tmp/droidloom-74-review/read-camera.sh"
' >> "$LOG" 2>&1
cat "$LOG"
