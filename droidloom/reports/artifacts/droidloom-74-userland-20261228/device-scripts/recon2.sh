#!/bin/sh
# recon2.sh — read-only: portal Camera backend + droidloom camera config reader + audio graph
echo "== droidloom bins camera strings =="
for f in /usr/bin/droidloom*; do n=$(strings "$f" | grep -c -E 'camera-v1|webcams' 2>/dev/null); [ "$n" -gt 0 ] && { echo "-- $f ($n)"; strings "$f" | grep -E 'camera-v1|webcams' | head -5; }; done
echo "== droidloom bins portal Camera strings =="
for f in /usr/bin/droidloom*; do n=$(strings "$f" | grep -c -E 'org.freedesktop.portal|IsCameraPresent|AccessCamera|OpenPipeWireRemote|Camera' 2>/dev/null); [ "$n" -gt 0 ] && { echo "-- $f ($n)"; strings "$f" | grep -E 'org.freedesktop.portal|IsCameraPresent|AccessCamera|OpenPipeWireRemote|Camera' | head -12; }; done
echo "== portal config files =="
for f in /usr/share/xdg-desktop-portal/portals/*.portal /usr/share/xdg-desktop-portal/*.conf /etc/xdg-desktop-portal/*.conf; do [ -f "$f" ] && { echo "--- $f"; cat "$f"; }; done
echo "== dpkg -l portal =="
dpkg -l 'xdg-desktop-portal*' 2>&1 | tail -n +6
echo "== portal desktop bus names =="
U=$(getent passwd 1001 | cut -d: -f1)
runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus busctl --user list 2>&1 | grep -i portal
echo "== portal introspection Camera =="
runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus busctl --user introspect org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop 2>&1 | grep -i -E 'camera|interface' | head -30
echo "== portal backend names =="
runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus busctl --user list 2>&1 | grep -i 'impl.portal' | head -30
echo "== portal-wlr Camera impl =="
runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus busctl --user introspect org.freedesktop.impl.portal.desktop.wlr /org/freedesktop/impl/portal 2>&1 | grep -i camera | head
runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus busctl --user introspect org.freedesktop.impl.portal.desktop.phosh /org/freedesktop/impl/portal 2>&1 | grep -i camera | head
echo "== portal systemd user units =="
runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus systemctl --user --no-pager status xdg-desktop-portal 2>&1 | head -20
echo "== camera stub service =="
systemctl is-active droidloom-braun-camera-stub.service 2>&1; systemctl is-enabled droidloom-braun-camera-stub.service 2>&1
echo "== org.braun dbus service paths =="
ls -l /usr/share/dbus-1/system-services/org.braun.service /etc/dbus-1/system.d/org.braun.conf 2>&1
echo "== v4l2 camera devices =="
ls -l /dev/video* 2>&1
echo "== portal desktop Camera property =="
runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus busctl --user call org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.DBus.Properties.Get ss org.freedesktop.portal.Camera IsCameraPresent 2>&1
echo "== audio wpctl sink ids =="
runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 XDG_RUNTIME_DIR=/run/user/1001 wpctl status 2>/dev/null | sed -n '/Audio/,/Video/p'
echo "== audio pw-record target lookup =="
runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 pw-dump 2>/dev/null | grep -E '"node.id"|"node.name"|"media.class"|"node.description"' | head -60
echo "== audio current pw-cat pid 1610761 =="
ps -o pid,user,args -p 1610761 2>&1
echo "== audio vol state =="
runuser -u "$U" -- env XDG_RUNTIME_DIR=/run/user/1001 wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>&1
