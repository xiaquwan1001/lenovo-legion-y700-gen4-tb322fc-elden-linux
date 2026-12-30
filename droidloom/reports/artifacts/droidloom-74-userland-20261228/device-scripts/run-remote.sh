#!/bin/bash
# run-remote.sh <device-script-filename> <log-name> [S_TIMEOUT]
# Puts artifact device script to /tmp/droidloom-74-review/ and runs it under device-lock; saves output to logs/<log-name>.
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../../../.." && pwd)
cd "$ROOT" || exit 1
A=droidloom/reports/artifacts/droidloom-74-userland-20261228
S=${1:?device script}
L=${2:?log name}
TMO=${3:-90}
mkdir -p "$A/logs"
{
  device/scripts/device-lock.sh bash -c "
    device/scripts/device-ctl put '$A/device-scripts/$S' '/tmp/droidloom-74-review/$S' --mode 755 || exit 1
    S_TIMEOUT=$TMO device/scripts/device-ctl ssh 'sh /tmp/droidloom-74-review/$S'
  "
  echo "RC_RUN_REMOTE=$?"
} > "$A/logs/$L" 2>&1
cat "$A/logs/$L"
