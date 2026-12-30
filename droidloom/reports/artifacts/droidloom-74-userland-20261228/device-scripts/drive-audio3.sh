#!/bin/bash
# drive-audio3.sh — host driver: run audio-test3.sh on device, fetch raw PCM + pwdump json
set -uo pipefail
cd "$(dirname "$0")/../../../../.." || exit 1
A=droidloom/reports/artifacts/droidloom-74-userland-20261228
LOG="$A/logs/25-audio-test3.txt"
{
  echo "==== device audio-test3.sh (cell STREAM_MUSIC via KEYCODE_VOLUME_UP, media 16, B7-A5-B8) ===="
  device/scripts/device-lock.sh bash -c '
    A=droidloom/reports/artifacts/droidloom-74-userland-20261228
    device/scripts/device-ctl put "$A/device-scripts/audio-test3.sh" /tmp/droidloom-74-review/audio-test3.sh --mode 755 || exit 1
    S_TIMEOUT=220 device/scripts/device-ctl ssh "sh /tmp/droidloom-74-review/audio-test3.sh"
    echo "RC_AUDIO_TEST3=$?"
    for f in B7 A5 B8; do
      device/scripts/device-ctl get "/tmp/droidloom-74-review/raw/$f.raw" "$A/raw/$f.raw" || echo "GET_FAIL=$f"
    done
    for f in B7 A5 B8; do
      device/scripts/device-ctl get "/tmp/droidloom-74-review/pwdump-$f.json" "$A/raw/pwdump-$f.json" || echo "GET_FAIL=pwdump-$f"
    done
  '
  echo "RC_DRIVE_AUDIO3=$?"
} > "$LOG" 2>&1
cat "$LOG"
