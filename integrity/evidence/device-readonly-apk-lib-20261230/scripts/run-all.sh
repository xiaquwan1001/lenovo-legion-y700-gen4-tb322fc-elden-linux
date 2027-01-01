#!/bin/bash
# run-all.sh — host driver: verify lock free, hold device-lock for whole read-only window,
# then verify lock free and compose final-state.txt.
set -uo pipefail
EVID=$(cd "$(dirname "$0")/.." && pwd)
# Post-run guard: preserve the original capture and never replay its cleanup.
if [[ -e "$EVID/raw/window-meta.txt" ]]; then
	echo 'Archived device window. Use python3 scripts/verify-host.py for offline verification.' >&2
	exit 64
fi
ROOT=$(cd "$EVID/../../.." && pwd)
LOG="$EVID/logs"
mkdir -p "$LOG"

"$ROOT/device/scripts/device-lock.sh" --status > "$LOG/00-lock-pre.log" 2>&1 || true
cat "$LOG/00-lock-pre.log"
if ! grep -q '^free ' "$LOG/00-lock-pre.log"; then
	echo "ABORT: device lock not free before window" | tee -a "$LOG/00-lock-pre.log"
	echo 91 > "$LOG/00-driver-rc.txt"
	exit 91
fi

LOCK_WAIT=900 "$ROOT/device/scripts/device-lock.sh" -w 900 bash "$EVID/scripts/run-window.sh"
DRIVER_RC=$?
echo "$DRIVER_RC" > "$LOG/00-driver-rc.txt"
echo "[run-all] window rc=$DRIVER_RC"

"$ROOT/device/scripts/device-lock.sh" --status > "$LOG/00-lock-post.log" 2>&1 || true
cat "$LOG/00-lock-post.log"

bash "$EVID/scripts/finalize.sh"
echo "[run-all] DONE rc=$DRIVER_RC"
