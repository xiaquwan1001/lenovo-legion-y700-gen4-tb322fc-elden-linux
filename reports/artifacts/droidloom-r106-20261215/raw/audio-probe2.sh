#!/bin/bash
# r106 lane E · 音频端到端：appops 允许前后 + broker 停/复 (设备宿主执行，外层持 device-lock)
set -uo pipefail
A="adb -s 10.177.0.2:5555"
D=/tmp/r106-audio
mkdir -p "$D"
say() { echo "== $*"; }
cap() { XDG_RUNTIME_DIR=/run/user/1001 timeout -k 2 $(( $2 + 2 )) pw-record --target=52 --format s16 --rate 48000 --channels 2 "$1" >/tmp/pwrec.log 2>&1 & }

say "pre: appops"
$A shell 'cmd appops get com.android.music TAKE_AUDIO_FOCUS'

say "arm A: TAKE_AUDIO_FOCUS=allow + AudioPreview play"
$A shell 'cmd appops set com.android.music TAKE_AUDIO_FOCUS allow'
cap $D/A.raw 9; sleep 1.5
$A shell am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d 'content://media/internal/audio/media/170' 2>&1 | tail -1
sleep 8
python3 /tmp/host-rms.py $D/A.raw
$A shell 'dumpsys audio | grep -E "AudioPlaybackConfiguration piid" | tail -2'

say "arm B: TAKE_AUDIO_FOCUS=allow, no play (baseline)"
cap $D/B.raw 9; sleep 9.5
python3 /tmp/host-rms.py $D/B.raw

say "arm N1: TAKE_AUDIO_FOCUS=allow, broker stopped, play"
systemctl --user -M xuqianhui1001@ stop droidloom-audio.service 2>&1 | tail -1
sleep 1
cap $D/N1.raw 9; sleep 1.5
$A shell am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d 'content://media/internal/audio/media/170' 2>&1 | tail -1
sleep 8
$A shell 'dumpsys audio | grep -E "AudioPlaybackConfiguration piid" | tail -2'
python3 /tmp/host-rms.py $D/N1.raw

say "restore broker"
systemctl --user -M xuqianhui1001@ start droidloom-audio.service 2>&1 | tail -1
sleep 1
systemctl --user -M xuqianhui1001@ is-active droidloom-audio.service

say "arm A2: broker restored, TAKE_AUDIO_FOCUS=allow, play"
cap $D/A2.raw 9; sleep 1.5
$A shell am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d 'content://media/internal/audio/media/170' 2>&1 | tail -1
sleep 8
python3 /tmp/host-rms.py $D/A2.raw

say "restore appops to foreground"
$A shell 'cmd appops set com.android.music TAKE_AUDIO_FOCUS foreground; cmd appops get com.android.music TAKE_AUDIO_FOCUS'
say "cleanup"
$A shell 'am force-stop com.android.music' 2>&1 | tail -1
say done
