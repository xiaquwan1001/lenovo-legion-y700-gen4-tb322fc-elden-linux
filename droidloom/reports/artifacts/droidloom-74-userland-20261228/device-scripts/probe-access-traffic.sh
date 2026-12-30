#!/bin/sh
# probe-access-traffic.sh — capture D-Bus traffic for AccessDialog during one droidloom-devices startup (read-only + restart user broker)
set -u
U=xuqianhui1001
UE="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
OUT=/tmp/droidloom-74-review/raw/dbusmon-access.txt
rm -f "$OUT"
runuser -u "$U" -- env $UE timeout 10 sh -c "dbus-monitor --session \"member=AccessDialog\" \"type=error\" > $OUT 2>&1 & MP=\$!; sleep 1; systemctl --user restart droidloom-devices.service; sleep 6; kill \$MP 2>/dev/null" 2>&1
echo "== dbus-monitor (AccessDialog) =="
head -120 "$OUT" 2>&1
echo "== droidloom-devices journal last 4 =="
runuser -u "$U" -- env $UE timeout -k 5 15 journalctl --user -u droidloom-devices.service -n 4 -o cat --no-pager 2>&1 | tail -4
