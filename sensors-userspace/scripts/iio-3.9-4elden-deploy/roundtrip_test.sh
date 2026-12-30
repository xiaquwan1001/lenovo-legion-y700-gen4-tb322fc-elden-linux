#!/bin/sh
# roundtrip_test.sh — bounded Claim/Release round-trips (default 4x Accelerometer
# + 4x Light = 8 <= 10) plus journal/CPU/pid checks. ON THE DEVICE.
# usage: sh roundtrip_test.sh [rounds_per_sensor] [timeout_ms] [Sensor ...]
set -u
D=/tmp/iio-3.9-4elden
ROUNDS=${1:-4}
TMO=${2:-5000}
shift 2 2>/dev/null || true
if [ $# -gt 0 ]; then SENSORS="$*"; else SENSORS="Accelerometer Light"; fi
TS=$(date -Is)
echo "== iio pid before: $(systemctl show iio-sensor-proxy -p MainPID --value)"
python3 "$D/claim_roundtrip.py" "$ROUNDS" "$TMO" $SENSORS > "$D/claim_roundtrip.out" 2>&1  # shellcheck disable=SC2086
rc=$?
cat "$D/claim_roundtrip.out"
echo "claim_roundtrip_rc=$rc"
echo "== journal since $TS"
journalctl -u iio-sensor-proxy --since "$TS" --no-pager 2>&1 | tail -80
echo "== journal assertion counts since boot"
journalctl -u iio-sensor-proxy -b --no-pager 2>&1 | grep -cE "assertion|rarray|sensor_device" || true
echo "== unit state"
systemctl is-active iio-sensor-proxy
systemctl show iio-sensor-proxy -p MainPID -p NRestarts -p SubState
