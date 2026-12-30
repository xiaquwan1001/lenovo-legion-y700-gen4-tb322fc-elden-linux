#!/bin/sh
# final-snapshot.sh — read-only final state snapshot (sensors + failed units + camera + audio + config + boot_id)
set -u
U=xuqianhui1001
UE="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
SER=10.177.0.2:5555
as_user() { runuser -u "$U" -- env $UE "$@"; }
as_adb()  { runuser -u "$U" -- env HOME=/home/$U timeout -k 3 60 adb -s "$SER" "$@"; }
echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ) boot_id=$(cat /proc/sys/kernel/random/boot_id)"
echo "== release =="; grep -o '"release": [0-9]*' /usr/share/droidloom/package.json
echo "== ctl status =="; as_user timeout -k 5 20 droidloomctl status 2>/dev/null | tail -1
echo "== adb / boot_completed =="; adb devices 2>&1 | tail -n +2 | grep 10.177.0.2; as_adb shell getprop sys.boot_completed 2>&1 | tr -d '\r'
echo "== camera =="; as_adb shell dumpsys media.camera 2>&1 | grep "Number of camera devices"
echo "== camera config =="; ls -l /home/xuqianhui1001/.config/droidloom/camera-v1.json 2>&1; test ! -e /home/xuqianhui1001/.config/droidloom/camera-v1.json && echo config_absent=yes || echo config_absent=no
echo "== camera stub =="; systemctl is-active droidloom-braun-camera-stub.service 2>&1; systemctl is-enabled droidloom-braun-camera-stub.service 2>&1
echo "== sensorservice =="; as_adb shell dumpsys sensorservice 2>&1 | head -5
echo "== failed units =="; echo "system_failed=$(systemctl --failed --no-legend 2>/dev/null | wc -l)"; echo "user_failed=$(as_user timeout -k 5 15 systemctl --user --failed --no-legend 2>/dev/null | wc -l)"
echo "== framework service list count =="; as_adb shell service list 2>/dev/null | wc -l
echo "== audio state =="
echo "music_vol=$(as_adb shell 'cmd media_session volume --stream 3 --get 2>&1' 2>/dev/null | tr -d '\r' | sed -n 's/.*volume is \([0-9]*\).*/\1/p' | tail -1)"
echo "sink_vol=$(as_user timeout -k 5 10 wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>&1 | tail -1)"
printf 'as_client='; as_user timeout -k 5 15 systemctl --user is-active audio-share-client.service 2>&1 | tr -d '\n'; echo
printf 'pw_cat_procs='; ps -eo comm | grep -cx pw-cat
printf 'music_procs='; as_adb shell 'ps -A -o NAME | grep -cx com.android.music' 2>&1 | tr -d '\r'
echo "== portal Camera =="
as_user timeout -k 5 10 dbus-send --session --print-reply --dest=org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.DBus.Properties.Get string:org.freedesktop.portal.Camera string:IsCameraPresent 2>&1 | tail -1
echo "== screen state =="
for f in /sys/class/drm/card*-DSI-1/dpms /sys/class/backlight/*/bl_power /sys/class/backlight/*/actual_brightness /sys/class/graphics/fb0/blank; do [ -e "$f" ] && echo "$f=$(cat "$f" 2>/dev/null)"; done
echo "== droid bins count =="; ls /usr/bin/droidloom* | wc -l
