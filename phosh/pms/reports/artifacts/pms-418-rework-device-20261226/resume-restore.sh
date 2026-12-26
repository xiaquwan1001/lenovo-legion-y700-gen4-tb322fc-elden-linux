#!/bin/sh
# pms !418 rework device re-test (2026-12-26 resume): stop pms, reset settings, restore stock pms, verify readback
USERENV="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
gs() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV gsettings "$@"; }

pids=$(ps -eo pid=,comm= | awk '$2=="phosh-mobile-se"{print $1}')
if [ -n "$pids" ]; then kill -TERM $pids; sleep 1; fi
echo "pms_after_kill=$(ps -eo comm | grep -cx phosh-mobile-se)"

gs reset mobi.phosh.shell force-adaptive
gs set mobi.phosh.MobileSettings last-panel 'osk'
gs set sm.puri.phoc auto-maximize false
printf 'force-adaptive='; gs get mobi.phosh.shell force-adaptive
printf 'last-panel='; gs get mobi.phosh.MobileSettings last-panel
printf 'auto-maximize='; gs get sm.puri.phoc auto-maximize

apt-mark unhold phosh-mobile-settings
rm -f /usr/bin/phosh-mobile-settings
dpkg-divert --rename --remove /usr/bin/phosh-mobile-settings
echo "--- readback"
ls -la /usr/bin/phosh-mobile-settings /usr/bin/phosh-mobile-settings.dpkg-dist 2>&1
sha256sum /usr/bin/phosh-mobile-settings
dpkg-divert --list /usr/bin/phosh-mobile-settings; echo "divert_rc=$?"
echo "--- hold"; apt-mark showhold
dpkg -V phosh-mobile-settings; echo "dpkg_pms_rc=$?"
dpkg -V phosh phoc phosh-osk-stevia; echo "dpkg_core_rc=$?"
echo "phosh=$(ps -eo comm | grep -cx phosh) phoc=$(ps -eo comm | grep -cx phoc) pms=$(ps -eo comm | grep -cx phosh-mobile-se)"

rm -f /tmp/pms-rework-precheck2.sh /tmp/pms-resume-launch.sh /tmp/pms-resume-steps1.sh \
  /tmp/pms-resume-steps2.sh /tmp/pms-resume-steps2b.sh /tmp/pms-resume-reset-click.sh \
  /tmp/uiclickabs /tmp/uiwheel /tmp/atspi-probe.py \
  /tmp/r2-01-apps.png /tmp/r2-01b-unlocked.png /tmp/r2-01c-unlocked.png /tmp/r2-02-apppage.png \
  /tmp/r2-03-back.png /tmp/r2-04-switch-on.png /tmp/r2-05-switch-off.png /tmp/r2-06-switch-on2.png \
  /tmp/r2-06-topbar.png /tmp/r2-07-apps-again.png /tmp/r2-08-resetrow.png /tmp/r2-08b-resetrow.png \
  /tmp/r2-09-after-reset.png /tmp/r2-atspi-apps.txt /tmp/r2-atspi-apps.err \
  /tmp/r2-atspi-apppage.txt /tmp/r2-atspi-apppage.err /tmp/r2-atspi-reset.txt /tmp/r2-atspi-reset.err \
  /tmp/r2-atspi-resetb.txt /tmp/r2-atspi-resetb.err /tmp/r2-atspi-after-reset.txt /tmp/r2-atspi-after-reset.err \
  /tmp/pms-rework2.log
echo "--- tmp residue"
ls -la /tmp | grep -E 'pms|r2-|uiclick|uiwheel|atspi|shot' || echo "none"
echo "--- display"
cat /sys/class/drm/card0-DSI-1/dpms
head -3 /sys/class/backlight/aw99706-backlight/bl_power
