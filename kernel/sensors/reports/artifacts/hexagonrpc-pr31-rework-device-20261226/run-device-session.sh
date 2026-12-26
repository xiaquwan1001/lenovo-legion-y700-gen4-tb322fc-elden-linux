#!/usr/bin/env bash
# Run the whole malformed-RPC device session under ONE device-lock -w 7200.
# Usage (from repo root):
#   device/scripts/device-lock.sh -w 7200 bash kernel/sensors/reports/artifacts/hexagonrpc-pr31-rework-device-20261226/run-device-session.sh
# The session log is written to runs/<ts>-session.log (each phase also writes
# its own runs/<ts>/ directory via device-test.sh).
set -uo pipefail

DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$DIR/../../../../.." && pwd)
TS=$(date +%Y%m%dT%H%M%S)
LOG="$DIR/runs/$TS-session.log"
mkdir -p "$DIR/runs" || exit 1

# tee to stdout as well, so a single long tool call keeps showing progress (avoid idle watchdog)
exec > >(tee -a "$LOG") 2>&1
say() { printf '== [%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"; }

say "session start dir=$DIR (device lock held by outer device-lock.sh)"
say "DEVICE_LOCK_HELD=${DEVICE_LOCK_HELD:-unset}"
export DEVICE_LOCK_HELD=1
export S_TIMEOUT=${S_TIMEOUT:-360}
export REBOOT_WAIT=${REBOOT_WAIT:-900}

run_phase() {
	say "phase $1 start"
	bash "$DIR/device-test.sh" --apply "$1"
	local rc=$?
	say "phase $1 rc=$rc"
	return "$rc"
}

run_phase status || { say "ABORT: status failed"; exit 2; }
run_phase snapshot || { say "ABORT: snapshot failed"; exit 3; }

run_phase env-enter
enter_rc=$?
if [ "$enter_rc" != 0 ]; then
	say "env-enter returned $enter_rc; trying env-verify to resume baseline verification"
	run_phase env-verify || { say "ABORT: env-verify failed (device left with sensorspd disabled; inspect before continuing)"; exit 4; }
fi

run_phase all
all_rc=$?

run_phase env-restore
restore_rc=$?

run_phase status
status_rc=$?

say "session end all_rc=$all_rc env_restore_rc=$restore_rc final_status_rc=$status_rc log=$LOG"
exit 0
