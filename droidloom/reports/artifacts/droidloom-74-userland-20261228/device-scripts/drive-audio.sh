#!/bin/bash
# drive-audio.sh — host driver: run audio-test.sh on device, fetch raw PCM + pwdump json, analyze
set -uo pipefail
cd "$(dirname "$0")/../../../../.." || exit 1
A=droidloom/reports/artifacts/droidloom-74-userland-20261228
mkdir -p "$A/raw"
LOG="$A/logs/20-audio-test.txt"
{
  echo "==== host selftest ===="
  sh droidloom/audio/patches/droidloom-func-20261215/check-audio-output.sh --selftest
  echo "selftest_rc=$?"
  echo "==== device audio-test.sh ===="
  device/scripts/device-lock.sh bash -c '
    A=droidloom/reports/artifacts/droidloom-74-userland-20261228
    device/scripts/device-ctl put "$A/device-scripts/audio-test.sh" /tmp/droidloom-74-review/audio-test.sh --mode 755 || exit 1
    S_TIMEOUT=220 device/scripts/device-ctl ssh "sh /tmp/droidloom-74-review/audio-test.sh"
    echo "RC_AUDIO_TEST=$?"
    for f in B3 A3 B4; do
      device/scripts/device-ctl get "/tmp/droidloom-74-review/raw/$f.raw" "$A/raw/$f.raw" || echo "GET_FAIL=$f"
    done
    for f in B3 A3 B4; do
      device/scripts/device-ctl get "/tmp/droidloom-74-review/pwdump-$f.json" "$A/raw/pwdump-$f.json" || echo "GET_FAIL=pwdump-$f"
    done
  '
  echo "RC_DRIVE_AUDIO=$?"
} > "$LOG" 2>&1
cat "$LOG"
