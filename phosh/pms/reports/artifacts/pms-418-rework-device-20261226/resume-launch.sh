#!/bin/sh
# pms !418 rework device re-test (2026-12-26 resume): clean gsettings + launch rework pms, capture baseline
USERENV="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
gs() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV gsettings "$@"; }
USER() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV "$@"; }

# stop any pms (comm truncated to 15 chars)
pids=$(ps -eo pid=,comm= | awk '$2=="phosh-mobile-se"{print $1}')
if [ -n "$pids" ]; then kill -TERM $pids; sleep 1; fi
echo "pms_after_kill=$(ps -eo comm | grep -cx phosh-mobile-se)"

/usr/local/bin/elden-wake || true
gs reset mobi.phosh.shell force-adaptive
gs set mobi.phosh.MobileSettings last-panel 'applications'
gs set sm.puri.phoc auto-maximize true
printf 'force-adaptive='; gs get mobi.phosh.shell force-adaptive
printf 'last-panel='; gs get mobi.phosh.MobileSettings last-panel
printf 'auto-maximize='; gs get sm.puri.phoc auto-maximize

setsid setpriv --reuid=1001 --regid=1001 --init-groups env -i HOME=/home/xuqianhui1001 LANG=C.UTF-8 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus G_MESSAGES_DEBUG=all /usr/bin/phosh-mobile-settings applications >/tmp/pms-rework2.log 2>&1 </dev/null &
sleep 4
ps -eo pid=,comm=,args= | grep '[p]hosh-mobile-settings'
echo "pms_procs=$(ps -eo comm | grep -cx phosh-mobile-se)"
USER grim /tmp/r2-01-apps.png; echo "grim_rc=$?"
timeout -k 5 60 python3 /tmp/atspi-probe.py list --app phosh-mobile-settings --max-depth 32 > /tmp/r2-atspi-apps.txt 2>/tmp/r2-atspi-apps.err
echo "atspi_apps_rc=$?"
echo "sha=$(sha256sum /usr/bin/phosh-mobile-settings)"
