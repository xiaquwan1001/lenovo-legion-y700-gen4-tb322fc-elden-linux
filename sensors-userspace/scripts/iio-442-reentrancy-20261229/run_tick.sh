#!/bin/sh
# run_tick.sh — run same_tick_test.py on the device and bracket it with service
# state readback (pid, active, NRestarts, ExecMainStatus, coredump count).
# POSIX sh. usage: sh run_tick.sh <expect> <pairs> <json-out> [script-dir]
set -u
EXPECT=${1:?expect}
PAIRS=${2:?pairs}
JSON=${3:?json-out}
DIR=${4:-/tmp/iio-442-reentrancy-20261229}

state() {
	label=$1
	echo "== $label"
	date -Is
	echo "is_active=$(systemctl is-active iio-sensor-proxy 2>&1)"
	systemctl show iio-sensor-proxy -p MainPID -p NRestarts -p ExecMainStatus -p SubState -p ActiveState
	p=$(systemctl show iio-sensor-proxy -p MainPID --value)
	echo "pid=$p"
	echo "coredumps=$(ls /var/lib/systemd/coredump/ 2>/dev/null | grep -c iio-sensor-pro)"
}

state PRE > "$DIR/$EXPECT-p$PAIRS.state"
cat "$DIR/$EXPECT-p$PAIRS.state"
timeout -k 5 60 python3 "$DIR/same_tick_test.py" --expect "$EXPECT" --pairs "$PAIRS" --json-out "$JSON" 2>&1
rc=$?
echo "same_tick_rc=$rc"
state POST > "$DIR/$EXPECT-p$PAIRS.poststate"
cat "$DIR/$EXPECT-p$PAIRS.poststate"
# never leave the unit failed/inactive: restart on non-active and record it
act=$(systemctl is-active iio-sensor-proxy 2>&1)
if [ "$act" != "active" ] || [ "$rc" -ne 0 ]; then
	echo "== unit not healthy after run (is_active=$act rc=$rc): restarting"
	timeout 20 systemctl restart iio-sensor-proxy
	echo "restart_rc=$?"
	echo "is_active_after=$(systemctl is-active iio-sensor-proxy 2>&1)"
	systemctl show iio-sensor-proxy -p MainPID -p NRestarts -p ExecMainStatus
	echo "journal_tail:"
	journalctl -b -u iio-sensor-proxy -n 30 --no-pager 2>&1
fi
echo "run_tick_done rc=$rc"
