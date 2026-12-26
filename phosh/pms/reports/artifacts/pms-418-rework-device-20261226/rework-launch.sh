#!/bin/sh
# pms !418 rework device re-test: launch patched pms with DEBUG into /tmp/pms-rework.log
# args: $1 = auto-maximize target (true|false), $2 = initial force-adaptive value (e.g. "['nm-connection-editor.desktop']")
USERENV="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
gs() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV gsettings "$@"; }
AM=${1:-true}
FA=${2:-"['nm-connection-editor.desktop']"}

pkill -TERM -x phosh-mobile-se 2>/dev/null || true
sleep 1
echo "pms_after_kill=$(ps -eo comm | grep -cx phosh-mobile-se)"
/usr/local/bin/elden-wake || true
gs set sm.puri.phoc auto-maximize "$AM"
printf 'auto-maximize='; gs get sm.puri.phoc auto-maximize
gs set mobi.phosh.shell force-adaptive "$FA"
printf 'force-adaptive='; gs get mobi.phosh.shell force-adaptive
sleep 3
setsid setpriv --reuid=1001 --regid=1001 --init-groups env -i HOME=/home/xuqianhui1001 LANG=C.UTF-8 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus G_MESSAGES_DEBUG=all /usr/bin/phosh-mobile-settings applications >/tmp/pms-rework.log 2>&1 &
sleep 4
ps -eo pid=,comm=,args= | grep '[p]hosh-mobile-settings'
echo "pms_procs=$(ps -eo comm | grep -cx phosh-mobile-se)"
setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV grim /tmp/shot-01-apps.png
echo "grim_rc=$?"
