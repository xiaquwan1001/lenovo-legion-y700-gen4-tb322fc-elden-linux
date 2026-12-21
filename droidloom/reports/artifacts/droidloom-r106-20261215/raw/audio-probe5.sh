#!/bin/bash
set -uo pipefail
A="adb -s 10.177.0.2:5555"
D=/tmp/r106-audio
mkdir -p "$D"
say() { echo "== $*"; }
cap() { XDG_RUNTIME_DIR=/run/user/1001 timeout -k 2 $(( $2 + 2 )) pw-record --target=52 --format s16 --rate 48000 --channels 2 "$1" >/tmp/pwrec.log 2>&1 & }

say "wake attempt: tap neutral area"
$A shell 'input tap 2900 300'
sleep 2
$A shell 'dumpsys power | grep mWakefulness= | head -1; dumpsys window | grep mCurrentFocus | head -2'
say "play + capture (default appops)"
cap $D/A5.raw 8; sleep 1.2
$A shell 'am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d "content://media/internal/audio/media/170"' 2>&1 | tail -1
sleep 2
$A shell 'dumpsys power | grep mWakefulness= | head -1; dumpsys window | grep mCurrentFocus | head -2'
$A shell 'dumpsys audio | grep -E "AudioPlaybackConfiguration piid" | tail -2'
sleep 5
python3 /tmp/host-rms.py $D/A5.raw
say "cleanup"
$A shell 'am force-stop com.android.music' 2>&1 | tail -1
say done
