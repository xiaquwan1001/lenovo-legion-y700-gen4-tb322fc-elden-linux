#!/bin/sh
U=xuqianhui1001
UE="env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
echo "== dbus-send IsCameraPresent =="; runuser -u $U -- $UE dbus-send --session --print-reply --dest=org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.DBus.Properties.Get string:org.freedesktop.portal.Camera string:IsCameraPresent 2>&1
echo "== busctl call IsCameraPresent (no env conflict) =="; runuser -u $U -- env XDG_RUNTIME_DIR=/run/user/1001 busctl --address=unix:path=/run/user/1001/bus call org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.DBus.Properties.Get ss org.freedesktop.portal.Camera IsCameraPresent 2>&1
echo "== frontend binary camera strings =="; strings /usr/libexec/xdg-desktop-portal | grep -i -E 'impl.portal.Camera|Camera' | head -20
echo "== backend gtk interfaces =="; runuser -u $U -- $UE busctl --user introspect org.freedesktop.impl.portal.desktop.gtk /org/freedesktop/impl/portal 2>&1 | grep -E '^org\.freedesktop' | head -30
echo "== backend phosh interfaces =="; runuser -u $U -- $UE busctl --user introspect org.freedesktop.impl.portal.desktop.phosh /org/freedesktop/impl/portal 2>&1 | grep -E '^org\.freedesktop' | head -30
echo "== backend phrosh interfaces =="; runuser -u $U -- $UE busctl --user introspect org.freedesktop.impl.portal.desktop.phrosh /org/freedesktop/impl/portal 2>&1 | grep -E '^org\.freedesktop' | head -30
echo "== backend wlr interfaces =="; runuser -u $U -- $UE busctl --user introspect org.freedesktop.impl.portal.desktop.wlr /org/freedesktop/impl/portal 2>&1 | grep -E '^org\.freedesktop' | head -30
echo "== portal desktop ports conflict: dbus-send ListNames impl =="; runuser -u $U -- $UE dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.ListNames 2>&1 | grep -i 'portal' | head -20
echo "== libcamera pw video sources =="; runuser -u $U -- $UE pw-dump 2>/dev/null | grep -E '"media.class": "Video/Source"|"node.description"|"node.name"' | grep -A2 -B0 -i 'camera\|libcamera' | head -20
echo "== pid 1803 =="; ps -o pid,ppid,user,args -p 1803 2>&1; ps -o pid,ppid,user,args -p 1610761 2>&1
echo "== systemd units involving pw-cat? =="; runuser -u $U -- $UE systemctl --user list-units --no-pager 2>&1 | grep -i -E 'audio|pw|pipewire|droidloom' | head -20
