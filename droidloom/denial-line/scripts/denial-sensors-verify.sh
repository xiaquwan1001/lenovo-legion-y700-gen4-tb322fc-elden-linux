#!/bin/bash
# denial-sensors-verify.sh — read-only acceptance for the Denial Mobile SSC sensor stack.
# Usage: bash droidloom/denial-line/scripts/denial-sensors-verify.sh [TARGET]
#   TARGET default root@192.168.7.1. Holds device/scripts/device-lock.sh, per-command timeout -k.
# Exit: 0 all checks pass; 1 any check fails.
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
TARGET=${1:-${TARGET:-root@192.168.7.1}}
SSH_OPTS=${SSH_OPTS:--o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR}
rsh() { timeout -k 5 "${STMO:-20}" ssh $SSH_OPTS "$TARGET" "$@"; }
FAIL=0
row() { printf '%-5s %-30s %s\n' "$1" "$2" "$3"; [ "$1" = FAIL ] && FAIL=1; return 0; }

echo "== denial-sensors-verify TARGET=$TARGET =="
v=$(rsh 'systemctl is-active elden-sensorspd 2>&1'); [ "$v" = active ] && row PASS elden-sensorspd "$v" || row FAIL elden-sensorspd "$v"
v=$(rsh 'systemctl is-active iio-sensor-proxy 2>&1'); [ "$v" = active ] && row PASS iio-sensor-proxy "$v" || row FAIL iio-sensor-proxy "$v"
for u in hexagonrpcd hexagonrpcd-adsp-sensorspd; do
  v=$(rsh "systemctl is-enabled $u 2>&1"); [ "$v" = masked ] && row PASS "$u" masked || row FAIL "$u" "$v"
done
for p in HasAccelerometer HasAmbientLight HasProximity; do
  v=$(rsh "timeout -k 3 15 busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy $p 2>/dev/null")
  case "$v" in *true*) row PASS "$p" "$v" ;; *) row FAIL "$p" "${v:-absent}" ;; esac
done
v=$(rsh "timeout -k 3 8 ssccli --sensor accelerometer 2>&1 | grep -c 'Accelerometer sensor measurement'")
[ "${v:-0}" -ge 1 ] && row PASS ssccli-accelerometer "samples=$v" || row FAIL ssccli-accelerometer "samples=${v:-0}"
v=$(rsh 'test -f /var/lib/hrpcd-root/sensors/registry/DIR && find /var/lib/hrpcd-root/sensors/registry -maxdepth 1 -type f | wc -l')
[ "${v:-0}" -ge 300 ] && row PASS registry-flat "files=$v" || row FAIL registry-flat "files=${v:-0}"
v=$(rsh 'find /var/lib/hexagonrpc -type f | wc -l')
[ "${v:-0}" -ge 3 ] && row PASS overlay-files "count=$v" || row FAIL overlay-files "count=${v:-0}"
v=$(rsh 'systemctl --failed --no-legend | wc -l')
[ "${v:-1}" = 0 ] && row PASS systemctl-failed 0 || row FAIL systemctl-failed "$v"
echo "== result: $([ $FAIL -eq 0 ] && echo ALL-PASS || echo HAS-FAIL) =="
exit $FAIL
