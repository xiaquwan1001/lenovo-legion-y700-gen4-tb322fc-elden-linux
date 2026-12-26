#!/bin/sh
# pms !418 rework device re-test (2026-12-26): pre-deployment state snapshot (read-only)
date
uname -a
USERENV="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
gs() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV gsettings "$@"; }
echo "--- binary"
sha256sum /usr/bin/phosh-mobile-settings
ls -la /usr/bin/phosh-mobile-settings /usr/bin/phosh-mobile-settings.dpkg-dist 2>&1
echo "--- dpkg"
dpkg -V phosh phoc phosh-osk-stevia; echo "dpkg_core_rc=$?"
dpkg -V phosh-mobile-settings; echo "dpkg_pms_rc=$?"
dpkg-divert --list /usr/bin/phosh-mobile-settings; echo "divert_rc=$?"
echo "--- hold"
apt-mark showhold
echo "--- procs"
echo "pms=$(ps -eo comm | grep -cx phosh-mobile-se)"
echo "phosh=$(ps -eo comm | grep -cx phosh)"
echo "phoc=$(ps -eo comm | grep -cx phoc)"
echo "--- gsettings"
printf 'force-adaptive='; gs get mobi.phosh.shell force-adaptive
printf 'last-panel='; gs get mobi.phosh.MobileSettings last-panel
printf 'auto-maximize='; gs get sm.puri.phoc auto-maximize
echo "--- display"
cat /sys/class/drm/card0-DSI-1/dpms
head -3 /sys/class/backlight/aw99706-backlight/bl_power
echo "--- wlr-randr"
setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV wlr-randr 2>&1 | head -20
echo "--- tmp"
ls /tmp | head -40
