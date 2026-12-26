#!/bin/sh
# pms !418 rework device re-test: stop pms, reset settings, restore stock pms binary & verify
# args: $1 = auto-maximize value to restore
USERENV="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
gs() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV gsettings "$@"; }
AM=${1:-false}

pkill -TERM -x phosh-mobile-se 2>/dev/null || true
sleep 1
echo "pms_procs=$(ps -eo comm | grep -cx phosh-mobile-se)"
gs reset mobi.phosh.shell force-adaptive
printf 'force-adaptive='; gs get mobi.phosh.shell force-adaptive
gs set mobi.phosh.MobileSettings last-panel 'applications'
printf 'last-panel='; gs get mobi.phosh.MobileSettings last-panel
gs set sm.puri.phoc auto-maximize "$AM"
printf 'auto-maximize='; gs get sm.puri.phoc auto-maximize

apt-mark unhold phosh-mobile-settings
rm -f /usr/bin/phosh-mobile-settings
dpkg-divert --rename --remove /usr/bin/phosh-mobile-settings
ls -la /usr/bin/phosh-mobile-settings /usr/bin/phosh-mobile-settings.dpkg-dist 2>&1
sha256sum /usr/bin/phosh-mobile-settings
dpkg-divert --list /usr/bin/phosh-mobile-settings; echo "divert_rc=$?"
apt-mark showhold
dpkg -V phosh-mobile-settings; echo "dpkg_pms_rc=$?"
dpkg -V phosh phoc phosh-osk-stevia; echo "dpkg_core_rc=$?"
echo "phosh=$(ps -eo comm | grep -cx phosh) phoc=$(ps -eo comm | grep -cx phoc) pms=$(ps -eo comm | grep -cx phosh-mobile-se)"

rm -f /tmp/phosh-mobile-settings.new /tmp/mr418-install.sh /tmp/uiclickabs /tmp/uiwheel \
  /tmp/shot-01-apps.png /tmp/shot-02-apppage.png /tmp/shot-03-back.png /tmp/shot-04-switch-on.png \
  /tmp/shot-05-switch-off.png /tmp/shot-06-topbar.png /tmp/shot-07-applications-again.png \
  /tmp/shot-08-resetrow.png /tmp/shot-09-after-reset.png /tmp/shot-10-wifi-cc.png \
  /tmp/shot-11-apps-after-cc.png /tmp/shot-12-apppage2.png /tmp/shot-13-back2.png \
  /tmp/pms-rework.log /tmp/pms-rework-prestate.sh /tmp/pms-rework-launch.sh /tmp/pms-rework-restore.sh
echo "--- tmp"
ls /tmp | head -30
