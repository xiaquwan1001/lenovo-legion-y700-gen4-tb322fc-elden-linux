#!/bin/sh
# probe-access-backend.sh — read-only: which portal backend implements impl.portal.Access / AccessDialog
set -u
U=xuqianhui1001
UE="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
as_user() { runuser -u "$U" -- env $UE "$@"; }
echo "== etc xdg-desktop-portal config =="
ls -l /etc/xdg-desktop-portal/ 2>&1
for f in /etc/xdg-desktop-portal/*.conf /etc/xdg-desktop-portal/portals/*.portal; do [ -f "$f" ] && { echo "--- $f"; cat "$f"; }; done
echo "== mobi.phosh.Shell.Portal objects/interfaces =="
as_user timeout -k 5 10 busctl --user tree mobi.phosh.Shell.Portal 2>&1 | head -20
as_user timeout -k 5 10 busctl --user introspect mobi.phosh.Shell.Portal /org/freedesktop/impl/portal 2>&1 | head -30
echo "== mobi.phosh.Shell.Portal Access at /org/freedesktop/impl/portal/Access? =="
as_user timeout -k 5 10 busctl --user introspect mobi.phosh.Shell.Portal /org/freedesktop/impl/portal/Access 2>&1 | head -20
echo "== gtk backend Access interface =="
as_user timeout -k 5 10 busctl --user introspect org.freedesktop.impl.portal.desktop.gtk /org/freedesktop/impl/portal/Access 2>&1 | head -30
echo "== phrosh backend Access? =="
as_user timeout -k 5 10 busctl --user introspect org.freedesktop.impl.portal.desktop.phrosh /org/freedesktop/impl/portal 2>&1 | head -20
echo "== portal frontend selected backend for Access (phosh-portals.conf) =="
grep -E 'Access|default' /usr/share/xdg-desktop-portal/phosh-portals.conf
echo "== phosh version =="
dpkg-query -W phosh phoc 2>&1
echo "== portal dbus daemon child names (well-known owners) =="
as_user timeout -k 5 10 busctl --user status mobi.phosh.Shell.Portal 2>&1 | head -10
echo "== dbus-monitor during one AccessCamera attempt (restart droidloom-devices) =="
as_user timeout -k 5 12 sh -c 'dbus-monitor --session "sender=org.freedesktop.portal.Desktop,interface=org.freedesktop.impl.portal.Access,member=AccessDialog" > /tmp/droidloom-74-review/dbus-monitor-access.txt 2>&1 & MP=$!; sleep 1; systemctl --user restart droidloom-devices.service; sleep 6; kill $MP 2>/dev/null' 2>&1
head -40 /tmp/droidloom-74-review/dbus-monitor-access.txt 2>&1
echo "== droidloom-devices journal last 5 after restart =="
as_user timeout -k 5 15 journalctl --user -u droidloom-devices.service -n 5 -o cat --no-pager 2>&1 | tail -5
