#!/bin/sh
# probe-audio-why.sh — read-only: identify media 170, audio stream volumes, broker journal, node 83 links
set -u
U=xuqianhui1001
UE="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
SER=10.177.0.2:5555
as_user() { runuser -u "$U" -- env $UE "$@"; }
as_adb()  { runuser -u "$U" -- env HOME=/home/$U timeout -k 3 60 adb -s "$SER" "$@"; }
echo "== media 170 =="
as_adb shell 'content query --uri content://media/internal/audio/media/170 --projection _id:_display_name:duration:is_music:_data:_size' 2>&1 | tr -d '\r'
echo "== media 11 =="
as_adb shell 'content query --uri content://media/internal/audio/media/11 --projection _id:_display_name:duration:_data:_size' 2>&1 | tr -d '\r'
echo "== android stream volumes =="
as_adb shell 'dumpsys audio 2>/dev/null | grep -A2 -E "STREAM_MUSIC|music stream|Volume" | head -30' 2>&1 | tr -d '\r'
as_adb shell 'cmd media_session volume --stream 3 --get 2>&1' 2>&1 | tr -d '\r'
echo "== host sink volume =="
as_user timeout -k 5 10 wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>&1 | tail -1
echo "== droidloom-audio journal (this boot, last 20) =="
as_user timeout -k 5 15 journalctl --user -u droidloom-audio.service -n 20 -o short-precise --no-pager 2>&1 | tail -20
echo "== cell AudioTrack/AudioFlinger log =="
as_adb shell 'logcat -d -t 400 2>/dev/null | grep -E "AudioTrack|APM_AudioPolicyManager|droidloom-host-output|Playback" | tail -15' 2>&1 | tr -d '\r'
echo "== screen state =="
for f in /sys/class/drm/card*-DSI-1/dpms /sys/class/backlight/*/bl_power /sys/class/backlight/*/actual_brightness /sys/class/graphics/fb0/blank; do [ -e "$f" ] && echo "$f=$(cat "$f" 2>/dev/null)"; done
echo "== as-client active =="
as_user timeout -k 5 10 systemctl --user is-active audio-share-client.service 2>&1
