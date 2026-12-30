#!/bin/sh
# probe-portal-camera.sh — read-only: why AccessCamera denied (portal journal + permission store + toplevels)
set -u
U=xuqianhui1001
UE="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
as_user() { runuser -u "$U" -- env $UE "$@"; }
echo "== utc/boot_id =="; date -u +%Y-%m-%dT%H:%M:%SZ; cat /proc/sys/kernel/random/boot_id
echo "== screen state =="
for f in /sys/class/drm/card*-DSI-1/dpms /sys/class/backlight/*/bl_power /sys/class/graphics/fb0/blank; do [ -e "$f" ] && echo "$f=$(cat "$f" 2>/dev/null)"; done
echo "== xdg-desktop-portal user journal (last 40) =="
as_user timeout -k 5 15 journalctl --user -u xdg-desktop-portal -n 40 -o cat --no-pager 2>&1 | tail -40
echo "== xdg-desktop-portal system journal (last 40) =="
journalctl -b --no-pager 2>/dev/null | grep -E 'xdg-desktop-portal|portal' | tail -25
echo "== permission store camera table =="
as_user timeout -k 5 10 dbus-send --session --print-reply --dest=org.freedesktop.impl.portal.PermissionStore /org/freedesktop/impl/portal/PermissionStore org.freedesktop.impl.portal.PermissionStore.Lookup string:camera string:camera 2>&1 | tail -8
as_user timeout -k 5 10 dbus-send --session --print-reply --dest=org.freedesktop.impl.portal.PermissionStore /org/freedesktop/impl/portal/PermissionStore org.freedesktop.impl.portal.PermissionStore.List string:camera 2>&1 | tail -8
echo "== permission store files =="
for d in /home/xuqianhui1001/.local/share/flatpak/db /home/xuqianhui1001/.local/share/xdg-desktop-portal; do ls -la "$d" 2>&1; done
echo "== toplevels (wlrctl) =="
as_user timeout -k 5 10 wlrctl toplevel list 2>&1 | head -20
echo "== droidloom-devices unit =="
as_user timeout -k 5 10 systemctl --user --no-pager status droidloom-devices.service 2>&1 | head -15
echo "== droidloom-devices service file =="
cat /usr/lib/systemd/user/droidloom-devices.service 2>&1 | head -40
echo "== droidloom-devices env/exec =="
as_user timeout -k 5 10 systemctl --user show -p ExecStart -p Environment -p EnvironmentFile droidloom-devices.service 2>&1
echo "== droidloom-devices recent journal (30) =="
as_user timeout -k 5 15 journalctl --user -u droidloom-devices.service -n 30 -o short-precise --no-pager 2>&1 | tail -30
