#!/bin/sh
# probe-access-backend2.sh — read-only: phosh-shell portal Access interface + pending request + backend trees
set -u
U=xuqianhui1001
UE="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
as_user() { runuser -u "$U" -- env $UE "$@"; }
echo "== phosh-shell portal /org/freedesktop/portal/desktop =="
as_user timeout -k 5 10 busctl --user introspect mobi.phosh.Shell.Portal /org/freedesktop/portal/desktop 2>&1 | head -40
echo "== phosh-shell pending request object =="
as_user timeout -k 5 10 busctl --user introspect mobi.phosh.Shell.Portal /org/freedesktop/portal/desktop/request/1_383/droidloom1 2>&1 | head -30
echo "== phosh-shell binary has AccessDialog? =="
strings /usr/libexec/xdg-desktop-portal-phosh 2>/dev/null | grep -i -E 'AccessDialog|impl.portal.Access' | head -10
strings /usr/libexec/xdg-desktop-portal-gtk 2>/dev/null | grep -i -E 'AccessDialog|impl.portal.Access' | head -10
echo "== gtk backend tree =="
as_user timeout -k 5 10 busctl --user tree org.freedesktop.impl.portal.desktop.gtk 2>&1 | head -15
echo "== gtk backend Access introspect (correct object) =="
as_user timeout -k 5 10 busctl --user tree org.freedesktop.impl.portal.desktop.gtk 2>&1 | grep -i -E 'access|portal' | head
echo "== xdg-desktop-portal binary has AccessDialog caller? =="
strings /usr/libexec/xdg-desktop-portal | grep -E 'AccessDialog|AccessCamera|camera access' | head -10
echo "== portal request objects (waiting) =="
as_user timeout -k 5 10 busctl --user tree org.freedesktop.portal.Desktop 2>&1 | head -20
echo "== portal frontend journal last 6 (with timestamps) =="
as_user timeout -k 5 10 journalctl --user -u xdg-desktop-portal -n 6 -o short-precise --no-pager 2>&1 | tail -6
echo "== phosh daemon journal Access/Dialog =="
as_user timeout -k 5 10 journalctl --user -b --no-pager 2>&1 | grep -i -E 'phosh.*(access|dialog|portal)|AccessDialog' | tail -10
echo "== screen state =="
for f in /sys/class/drm/card*-DSI-1/dpms /sys/class/backlight/*/bl_power /sys/class/graphics/fb0/blank; do [ -e "$f" ] && echo "$f=$(cat "$f" 2>/dev/null)"; done
as_user timeout -k 5 10 gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.GetActive 2>&1
