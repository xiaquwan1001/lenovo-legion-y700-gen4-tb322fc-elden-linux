#!/bin/bash
# drive-audio2.sh — host driver: run audio-test2.sh on device, fetch raw PCM + pwdump json, analyze
set -uo pipefail
cd "$(dirname "$0")/../../../../.." || exit 1
A=droidloom/reports/artifacts/droidloom-74-userland-20261228
LOG="$A/logs/23-audio-test2.txt"
{
  echo "==== device audio-test2.sh (cell STREAM_MUSIC 5->15 temporary, media 11, B5-A4-B6) ===="
  device/scripts/device-lock.sh bash -c '
    A=droidloom/reports/artifacts/droidloom-74-userland-20261228
    device/scripts/device-ctl put "$A/device-scripts/audio-test2.sh" /tmp/droidloom-74-review/audio-test2.sh --mode 755 || exit 1
    S_TIMEOUT=220 device/scripts/device-ctl ssh "sh /tmp/droidloom-74-review/audio-test2.sh"
    echo "RC_AUDIO_TEST2=$?"
    for f in B5 A4 B6; do
      device/scripts/device-ctl get "/tmp/droidloom-74-review/raw/$f.raw" "$A/raw/$f.raw" || echo "GET_FAIL=$f"
    done
    for f in B5 A4 B6; do
      device/scripts/device-ctl get "/tmp/droidloom-74-review/pwdump-$f.json" "$A/raw/pwdump-$f.json" || echo "GET_FAIL=pwdump-$f"
    done
  '
  echo "RC_DRIVE_AUDIO2=$?"
} > "$LOG" 2>&1
cat "$LOG"
