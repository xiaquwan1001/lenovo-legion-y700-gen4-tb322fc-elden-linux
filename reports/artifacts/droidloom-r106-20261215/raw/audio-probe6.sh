#!/bin/bash
set -uo pipefail
A="adb -s 10.177.0.2:5555"
D=/tmp/r106-audio
mkdir -p "$D"
say() { echo "== $*"; }
cap() { XDG_RUNTIME_DIR=/run/user/1001 timeout -k 2 $(( $2 + 2 )) pw-record --target=52 --format s16 --rate 48000 --channels 2 "$1" >/tmp/pwrec.log 2>&1 & }

say "launch AudioPreview as a droidloom app window + capture"
cap $D/A6.raw 9; sleep 1.2
droidloomctl launch com.android.music 'content://media/internal/audio/media/170' --component com.android.music/.AudioPreview 2>&1 | tail -3
sleep 3
$A shell 'dumpsys power | grep mWakefulness= | head -1; dumpsys window | grep mCurrentFocus | head -2'
$A shell 'dumpsys audio | grep -E "AudioPlaybackConfiguration piid" | tail -2'
sleep 3
XDG_RUNTIME_DIR=/run/user/1001 wlrctl toplevel list 2>&1 | head -6
sleep 3
python3 /tmp/host-rms.py $D/A6.raw
say "cleanup"
$A shell 'am force-stop com.android.music' 2>&1 | tail -1
say done
