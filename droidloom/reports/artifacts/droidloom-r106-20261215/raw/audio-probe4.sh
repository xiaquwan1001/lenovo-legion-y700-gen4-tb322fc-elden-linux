#!/bin/bash
set -uo pipefail
A="adb -s 10.177.0.2:5555"
D=/tmp/r106-audio
mkdir -p "$D"
say() { echo "== $*"; }
cap() { XDG_RUNTIME_DIR=/run/user/1001 timeout -k 2 $(( $2 + 2 )) pw-record --target=52 --format s16 --rate 48000 --channels 2 "$1" >/tmp/pwrec.log 2>&1 & }

say "uid-mode appops allow"
$A shell 'cmd appops set --uid com.android.music CONTROL_AUDIO allow; cmd appops get --uid com.android.music CONTROL_AUDIO; cmd appops get com.android.music CONTROL_AUDIO'
say "volume state"
$A shell 'dumpsys audio | grep -iE "STREAM_MUSIC|- STREAM|volume:" | head -20'
say "play + capture"
cap $D/A3.raw 8; sleep 1.2
$A shell 'am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d "content://media/internal/audio/media/170"' 2>&1 | tail -1
sleep 2
$A shell 'dumpsys audio | grep -E "AudioPlaybackConfiguration piid" | tail -2'
sleep 5
python3 /tmp/host-rms.py $D/A3.raw
say "wpctl streams"
XDG_RUNTIME_DIR=/run/user/1001 wpctl status 2>&1 | sed -n '/Streams:/,/Video/p' | head -20
say "restore"
$A shell 'cmd appops set --uid com.android.music CONTROL_AUDIO foreground 2>&1; cmd appops get --uid com.android.music CONTROL_AUDIO' 2>&1 | tail -2
$A shell 'am force-stop com.android.music' 2>&1 | tail -1
say done
