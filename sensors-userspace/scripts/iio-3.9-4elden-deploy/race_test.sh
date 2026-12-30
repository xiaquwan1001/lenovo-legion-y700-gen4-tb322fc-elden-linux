#!/bin/sh
# race_test.sh — Claim() hammering during iio-sensor-proxy STARTUP (the #437/#441
# window): stop the unit, start the Claim client, then start the unit 0.3 s later
# so the retry loop hits the bus-name/discovery window. Prints the client
# transcript and the relevant journal. ON THE DEVICE.
# usage: sh race_test.sh [Sensor]
set -u
D=/tmp/iio-3.9-4elden
S=${1:-Accelerometer}
TS=$(date -Is)
echo "== stop unit"
systemctl stop iio-sensor-proxy
echo "is-active_after_stop=$(systemctl is-active iio-sensor-proxy)"
python3 "$D/race_claim.py" "$S" 15 > "$D/race_claim.out" 2>&1 &
PY=$!
sleep 0.3
T0=$(date +%s%N)
timeout 20 systemctl start iio-sensor-proxy; src=$?
T1=$(date +%s%N)
wait "$PY"; prc=$?
echo "== race_claim.py ($S)"
cat "$D/race_claim.out"
echo "start_rc=$src start_ms=$(( (T1 - T0) / 1000000 ))"
echo "race_python_rc=$prc"
echo "== service state"
systemctl is-active iio-sensor-proxy
systemctl show iio-sensor-proxy -p MainPID -p NRestarts -p SubState
echo "== journal window since $TS (filtered: claim/discovery/assert/unit)"
journalctl -u iio-sensor-proxy --since "$TS" --no-pager 2>&1 > "$D/race-journal-full.txt"
grep -E "Claim|claim|deferr|Turning|Released|Enabling|Disabling sensor|Found device|Discovered '|is not a valid switch|Started|Stopped|Starting|Stopping|assertion|rarray|sensor_device|Failed" "$D/race-journal-full.txt" | grep -vE "\[qrtr\]|Message (768|128) for sensor|Attributes populated|  name:|  vendor:|  data-type:|  stream-type:|  sample-rate:|  available:|  mount-matrix:" || true
echo "== journal assertion counts since boot"
journalctl -u iio-sensor-proxy -b --no-pager 2>&1 | grep -cE "assertion|rarray|sensor_device" || true
