#!/bin/sh
U=xuqianhui1001
UE="env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
echo "== droidloomctl help =="; runuser -u $U -- $UE timeout 5 droidloomctl --help 2>&1 | head -30
echo "== droidloom-devices help =="; runuser -u $U -- $UE timeout 5 /usr/bin/droidloom-devices --help 2>&1 | head -30
echo "== portal Camera prop via --address =="; busctl --address=unix:path=/run/user/1001/bus call org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.DBus.Properties.Get ss org.freedesktop.portal.Camera IsCameraPresent 2>&1
echo "== portal desktop tree camera =="; busctl --address=unix:path=/run/user/1001/bus tree org.freedesktop.portal.Desktop 2>&1 | head -30
echo "== portal backend gtk introspect interface names =="; busctl --address=unix:path=/run/user/1001/bus tree org.freedesktop.impl.portal.desktop.gtk 2>&1 | head; busctl --address=unix:path=/run/user/1001/bus introspect org.freedesktop.impl.portal.desktop.gtk /org/freedesktop/impl/portal/Camera 2>&1 | head -20
echo "== portal backend phosh tree =="; busctl --address=unix:path=/run/user/1001/bus tree org.freedesktop.impl.portal.desktop.phosh 2>&1 | head -20
echo "== portal backend wlr tree =="; busctl --address=unix:path=/run/user/1001/bus tree org.freedesktop.impl.portal.desktop.wlr 2>&1 | head -20
echo "== portal backend phrosh tree =="; busctl --address=unix:path=/run/user/1001/bus tree org.freedesktop.impl.portal.desktop.phrosh 2>&1 | head -20
echo "== portal user journal camera =="; runuser -u $U -- $UE timeout 10 journalctl --user -u xdg-desktop-portal -b --no-pager 2>&1 | tail -30
echo "== portal journal camera grep =="; journalctl -b --no-pager 2>/dev/null | grep -i 'portal' | grep -i -E 'camera|backend|impl' | tail -20
echo "== droidloom devices journal camera =="; runuser -u $U -- $UE timeout 10 journalctl --user -b --no-pager 2>&1 | grep -i -E 'droidloom-devices|webcam|camera' | tail -30
echo "== pw-cat proc detail =="; ps -eo pid,ppid,lstart,user,args | grep '[p]w-cat'
echo "== who is playing =="; runuser -u $U -- $UE pactl list sink-inputs 2>&1 | head -30
