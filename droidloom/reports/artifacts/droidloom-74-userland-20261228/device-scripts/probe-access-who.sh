#!/bin/sh
# probe-access-who.sh — read-only: map bus names to pids and introspect :1.23 Access interface
set -u
U=xuqianhui1001
UE="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
as_user() { runuser -u "$U" -- env $UE "$@"; }
echo "== busctl list portal entries =="
as_user timeout -k 5 10 busctl --user list 2>&1 | grep -i -E 'portal|phosh'
echo "== status :1.23 =="
as_user timeout -k 5 10 busctl --user status :1.23 2>&1 | head -20
echo "== introspect :1.23 /org/freedesktop/portal/desktop =="
as_user timeout -k 5 10 busctl --user introspect :1.23 /org/freedesktop/portal/desktop 2>&1 | head -30
echo "== pid 1734 cmdline =="
tr '\0' ' ' < /proc/1734/cmdline 2>&1; echo
echo "== ps phosh =="
ps -eo pid,user,args | grep -E '[p]hosh' | head -10
echo "== phosh binary AccessDialog strings =="
strings /usr/bin/phosh 2>/dev/null | grep -E 'AccessDialog|impl.portal.Access' | head
echo "== owner of mobi.phosh.Shell.Portal =="
as_user timeout -k 5 10 dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.GetNameOwner string:mobi.phosh.Shell.Portal 2>&1 | tail -2
as_user timeout -k 5 10 dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner string:mobi.phosh.Shell.Portal 2>&1 | tail -2
echo "== screen state =="
for f in /sys/class/drm/card*-DSI-1/dpms /sys/class/backlight/*/bl_power /sys/class/graphics/fb0/blank; do [ -e "$f" ] && echo "$f=$(cat "$f" 2>/dev/null)"; done
