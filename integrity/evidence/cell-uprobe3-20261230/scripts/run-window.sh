#!/bin/bash
# Host-side driver for the cell 1.122.0 AppSealing uprobe capture #3 (2026-12-30).
# Confirms static 20059 chain at runtime (internal branch-target uprobes on libcovault-appsec.so).
# MUST be launched under device/scripts/device-lock.sh so the whole window holds the lock.
set -uo pipefail
EVID=$(cd "$(dirname "$0")/.." && pwd)
ROOT=$(cd "$EVID/../../.." && pwd)
CTL="$ROOT/device/scripts/device-ctl"
SCR="$EVID/scripts"
LOG="$EVID/logs"
mkdir -p "$LOG" "$EVID/device-results"
export DEVICE_LOCK_HELD=1
export S_TIMEOUT=300

step() {
	local name=$1; shift
	echo "=== [$name start $(date -u +%FT%TZ)] ==="
	{ "$@" 2>&1; echo "__STEP_RC=$?"; } > "$LOG/$name.log"
	local rc
	rc=$(grep -o '__STEP_RC=[0-9]*' "$LOG/$name.log" | tail -1 | cut -d= -f2)
	echo "[$name done $(date -u +%FT%TZ)] rc=${rc:-?}"
	return "${rc:-1}"
}

upload() {
	set -e
	"$CTL" ssh "mkdir -p /tmp/cell-uprobe3-20261230-scripts"
	"$CTL" put "$SCR/cell-uprobe3.sh" /tmp/cell-uprobe3-20261230-scripts/cell-uprobe3.sh --mode 755
}
if ! step 00-upload upload; then
	echo "HALT: upload failed"; exit 1
fi

step 01-capture "$CTL" ssh "sh /tmp/cell-uprobe3-20261230-scripts/cell-uprobe3.sh"

step 02-tar "$CTL" ssh "cd /tmp && tar czf /tmp/cell-uprobe3-20261230.tar.gz cell-uprobe3-20261230"
step 03-get "$CTL" get /tmp/cell-uprobe3-20261230.tar.gz "$EVID/device-results.tar.gz"
tar xzf "$EVID/device-results.tar.gz" -C "$EVID/device-results" --strip-components=1 && echo "results extracted"
step 04-cleanup "$CTL" ssh "rm -rf /tmp/cell-uprobe3-20261230 /tmp/cell-uprobe3-20261230-scripts /tmp/cell-uprobe3-20261230.tar.gz; echo TMP_REMAINING=\$(ls -d /tmp/cell-uprobe3-20261230* 2>/dev/null | wc -l)"
step 05-screen-teardown "$ROOT/device/scripts/fixture-screen-teardown.sh" --out "$EVID" --name cell-uprobe3 --mode blank
step 06-who "$CTL" who
echo "WINDOW DONE"
