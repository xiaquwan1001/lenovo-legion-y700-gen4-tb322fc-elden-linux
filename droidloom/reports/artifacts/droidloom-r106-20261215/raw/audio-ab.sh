#!/bin/bash
# r106 lane E · 音频端到端 A/B（在设备宿主上执行；外层持 device-lock）
# 输出：/tmp/r106-audio/<arm>.raw + 读数；并把片段拷回 /tmp/r106-audio-result.txt
set -uo pipefail
A="adb -s 10.177.0.2:5555"
D=/tmp/r106-audio
mkdir -p "$D"
say() { echo "== $*"; }

say "step0: launch Settings window to wake cell display"
droidloomctl launch com.android.settings 2>&1 | tail -2
sleep 6
$A shell 'dumpsys power | grep -E "mWakefulness=" | head -1'
$A shell 'dumpsys window | grep -E "mCurrentFocus" | head -2'

cap() { # cap <outraw> <seconds>
  XDG_RUNTIME_DIR=/run/user/1001 timeout -k 2 $(( $2 + 2 )) pw-record --target=52 --format s16 --rate 48000 --channels 2 "$1" >/tmp/pwrec.log 2>&1 &
  echo $!
}

say "arm A: AudioPreview ringtone 170 (Flutey Phone) while window awake"
PID=$(cap $D/A.raw 9); sleep 1.5
$A shell am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d 'content://media/internal/audio/media/170' 2>&1 | tail -1
sleep 8
XDG_RUNTIME_DIR=/run/user/1001 wpctl status 2>&1 | sed -n '/Streams:/,/Video/p' | grep -iE "droidloom|pw-cat|pw-record|monitor" | head -12
python3 /tmp/host-rms.py $D/A.raw
$A shell 'dumpsys audio | grep -E "AudioPlaybackConfiguration piid" | head -4'

say "arm B: same capture, no playback (baseline/negative arm)"
PID=$(cap $D/B.raw 9); sleep 9.5
python3 /tmp/host-rms.py $D/B.raw

say "arm N1: broker stopped, same ringtone"
systemctl --user -M xuqianhui1001@ stop droidloom-audio.service 2>&1 | tail -1
sleep 1
PID=$(cap $D/N1.raw 9); sleep 1.5
$A shell am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d 'content://media/internal/audio/media/170' 2>&1 | tail -1
sleep 8
$A shell 'dumpsys audio | grep -E "AudioPlaybackConfiguration piid" | head -4'
python3 /tmp/host-rms.py $D/N1.raw
say "restore broker"
systemctl --user -M xuqianhui1001@ start droidloom-audio.service 2>&1 | tail -1
sleep 1
systemctl --user -M xuqianhui1001@ is-active droidloom-audio.service droidloom-audio.socket 2>&1

say "arm A2: broker restored, replay"
PID=$(cap $D/A2.raw 9); sleep 1.5
$A shell am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d 'content://media/internal/audio/media/170' 2>&1 | tail -1
sleep 8
python3 /tmp/host-rms.py $D/A2.raw
$A shell 'dumpsys audio | grep -E "AudioPlaybackConfiguration piid" | head -4'

say "cleanup cell temp"
$A shell 'am force-stop com.android.music; rm -f /data/local/tmp/sc.png /data/local/tmp/sc2.png /data/local/tmp/ui.xml' 2>&1 | tail -1
say "done"
