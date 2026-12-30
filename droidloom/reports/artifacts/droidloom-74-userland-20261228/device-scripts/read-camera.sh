#!/bin/sh
# read-camera.sh — read-only camera/sensors/failed-units read-back after a cell cycle
set -u
U=xuqianhui1001
UE="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
SER=10.177.0.2:5555
as_user() { runuser -u "$U" -- env $UE "$@"; }
echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ) boot_id=$(cat /proc/sys/kernel/random/boot_id)"
echo "== camera count =="
adb -s "$SER" shell dumpsys media.camera 2>&1 | grep -E "Number of camera devices|Camera [0-9]+|camera id|Camera ID|Device [0-9]+" | head -20
echo "== camera config =="
ls -l /home/xuqianhui1001/.config/droidloom/camera-v1.json 2>&1
cat /home/xuqianhui1001/.config/droidloom/camera-v1.json 2>&1
echo "== droidloom-devices journal (last 12) =="
as_user timeout -k 5 15 journalctl --user -u droidloom-devices.service -n 12 -o cat 2>&1 | tail -12
echo "== portal IsCameraPresent =="
as_user timeout -k 5 10 dbus-send --session --print-reply --dest=org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.DBus.Properties.Get string:org.freedesktop.portal.Camera string:IsCameraPresent 2>&1 | tail -2
echo "== portal Camera props =="
as_user timeout -k 5 10 dbus-send --session --print-reply --dest=org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.portal.Camera.IsCameraPresent 2>&1 | tail -2
echo "== pw video sources count/sha =="
as_user timeout -k 5 15 pw-dump 2>/dev/null | grep -c '"media.class": "Video/Source"'
echo "== service list count =="
adb -s "$SER" shell service list 2>/dev/null | wc -l
echo "== sensors =="
adb -s "$SER" shell dumpsys sensorservice 2>&1 | head -3
echo "== failed units =="
echo "system_failed=$(systemctl --failed --no-legend 2>&1 | wc -l)"
echo "user_failed=$(as_user timeout -k 5 15 systemctl --user --failed --no-legend 2>&1 | wc -l)"
echo "== ctl status =="
as_user timeout -k 5 20 droidloomctl status 2>/dev/null | tail -1
echo "== camera stub =="
systemctl is-active droidloom-braun-camera-stub.service 2>&1
