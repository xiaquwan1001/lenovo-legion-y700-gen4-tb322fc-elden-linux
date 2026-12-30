#!/bin/bash
# drive-finalize.sh — host driver: final read-only snapshot -> screen teardown -> device /tmp cleanup -> readback
set -uo pipefail
cd "$(dirname "$0")/../../../../.." || exit 1
A=droidloom/reports/artifacts/droidloom-74-userland-20261228
LOG="$A/logs/30-finalize.txt"
{
  echo "==== final-snapshot.sh (pre-teardown) ===="
  device/scripts/device-lock.sh bash -c '
    A=droidloom/reports/artifacts/droidloom-74-userland-20261228
    device/scripts/device-ctl put "$A/device-scripts/final-snapshot.sh" /tmp/droidloom-74-review/final-snapshot.sh --mode 755 || exit 1
    S_TIMEOUT=90 device/scripts/device-ctl ssh "sh /tmp/droidloom-74-review/final-snapshot.sh"
  '
  echo "RC_SNAPSHOT=$?"
  echo "==== fixture-screen-teardown.sh (self-locks device) ===="
  device/scripts/fixture-screen-teardown.sh --out "$A" --name droidloom-74-userland
  echo "RC_TEARDOWN=$?"
  echo "==== device /tmp cleanup ===="
  device/scripts/device-ctl ssh 'rm -rf /tmp/droidloom-74-review /tmp/fixture-screen-teardown.sh /tmp/fixture-readback-restore.sh'
  echo "RC_CLEANUP=$?"
  echo "==== post-cleanup readback ===="
  device/scripts/device-ctl ssh 'ls -ld /tmp/droidloom-74-review /tmp/fixture-screen-teardown.sh /tmp/fixture-readback-restore.sh 2>&1; echo cleanup_ls_rc=$?; echo boot_id=$(cat /proc/sys/kernel/random/boot_id); grep -o "\"release\": [0-9]*" /usr/share/droidloom/package.json; echo dpms=$(cat /sys/class/drm/card0-DSI-1/dpms); echo bl_power=$(cat /sys/class/backlight/aw99706-backlight/bl_power); echo fb_blank=$(cat /sys/class/graphics/fb0/blank); echo failed=$(systemctl --failed --no-legend | wc -l); adb -s 10.177.0.2:5555 shell dumpsys media.camera | grep "Number of camera devices"; ls /home/xuqianhui1001/.config/droidloom/camera-v1.json 2>&1; echo tmp_entries=$(ls /tmp | wc -l)'
  echo "RC_READBACK=$?"
} > "$LOG" 2>&1
cat "$LOG"
