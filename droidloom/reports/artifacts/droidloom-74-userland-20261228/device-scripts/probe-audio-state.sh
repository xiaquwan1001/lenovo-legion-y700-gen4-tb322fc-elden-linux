#!/bin/sh
# read-only state for audio + screen + android media
U=xuqianhui1001
UE="env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus HOME=/home/xuqianhui1001"
echo "== screen state =="
for f in /sys/class/drm/card*-DSI-1/dpms /sys/class/backlight/*/bl_power /sys/class/backlight/*/actual_brightness /sys/class/graphics/fb0/blank; do [ -e "$f" ] && echo "$f=$(cat "$f" 2>/dev/null)"; done
echo "== screensaver getactive =="
runuser -u $U -- $UE timeout 5 gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.GetActive 2>&1
echo "== android wakefulness/focus =="
adb -s 10.177.0.2:5555 shell 'dumpsys power | grep mWakefulness= | head -1; dumpsys window | grep mCurrentFocus | head -1' 2>&1
echo "== android media files =="
adb -s 10.177.0.2:5555 shell 'ls -l /sdcard/ /storage/emulated/0 2>&1 | head -20; ls /sdcard/Music /sdcard/Download 2>&1 | head' 2>&1
echo "== android media provider items =="
adb -s 10.177.0.2:5555 shell content query --uri content://media/internal/audio/media 2>&1 | head -10
echo "== android AudioPreview activity =="
adb -s 10.177.0.2:5555 shell 'cmd package resolve-activity --brief -n com.android.music/.AudioPreview' 2>&1 | tail -3
echo "== audio baseline capture B0 (2s, target 50) =="
mkdir -p /tmp/droidloom-74-review
runuser -u $U -- $UE timeout 10 pw-record --target=50 --format s16 --rate 48000 --channels 2 /tmp/droidloom-74-review/B0.raw 2>&1
echo "B0 rc=$? size=$(wc -c < /tmp/droidloom-74-review/B0.raw 2>/dev/null)"
echo "== pw-cat client state =="
runuser -u $U -- $UE timeout 5 pactl list short sink-inputs 2>&1
