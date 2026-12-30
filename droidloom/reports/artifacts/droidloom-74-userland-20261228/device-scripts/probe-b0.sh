#!/bin/sh
U=xuqianhui1001
UE="env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus HOME=/home/xuqianhui1001"
mkdir -p /tmp/droidloom-74-review/raw
chown $U:$U /tmp/droidloom-74-review/raw
chmod 700 /tmp/droidloom-74-review/raw
echo "== capture B0 2s =="
runuser -u $U -- $UE timeout 10 pw-record --target=50 --format s16 --rate 48000 --channels 2 /tmp/droidloom-74-review/raw/B0.raw 2>&1
echo "B0 rc=$? size=$(wc -c < /tmp/droidloom-74-review/raw/B0.raw 2>/dev/null)"
echo "== media ids =="
adb -s 10.177.0.2:5555 shell content query --uri content://media/internal/audio/media --projection _id:_display_name:duration:is_music 2>&1 | head -30
