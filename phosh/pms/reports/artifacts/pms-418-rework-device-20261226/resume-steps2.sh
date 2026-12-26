#!/bin/sh
# pms !418 rework device re-test (2026-12-26 resume): sidebar switch, scroll, Reset to default click
USERENV="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
gs() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV gsettings "$@"; }
USER() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV "$@"; }
LOGF=/tmp/pms-rework2.log

# sidebar Top Bar logical (117,145) -> 8071,15971
/tmp/uiclickabs 8071 15971; echo "click_topbar_rc=$?"
sleep 2
printf 'after_topbar last-panel='; gs get mobi.phosh.MobileSettings last-panel
USER grim /tmp/r2-06-topbar.png

# sidebar Applications logical (117,235) -> 8071,25884
/tmp/uiclickabs 8071 25884; echo "click_apps_side_rc=$?"
sleep 2
printf 'after_apps_side last-panel='; gs get mobi.phosh.MobileSettings last-panel
USER grim /tmp/r2-07-apps-again.png
echo "pms_procs=$(ps -eo comm | grep -cx phosh-mobile-se)"

# scroll down inside content area logical (600,300) -> 41391,33043, -30 ticks
/tmp/uiwheel 41391 33043 -30; echo "wheel_rc=$?"
sleep 2
printf 'pre_reset force-adaptive='; gs get mobi.phosh.shell force-adaptive
USER grim /tmp/r2-08-resetrow.png; echo "grim_resetrow_rc=$?"
timeout -k 5 60 python3 /tmp/atspi-probe.py list --app phosh-mobile-settings --max-depth 32 > /tmp/r2-atspi-reset.txt 2>/tmp/r2-atspi-reset.err
echo "atspi_reset_rc=$?"

# Reset to default row logical (589,525) -> 40632,57825
/tmp/uiclickabs 40632 57825; echo "click_reset_rc=$?"
sleep 2
printf 'after_reset force-adaptive='; gs get mobi.phosh.shell force-adaptive
USER grim /tmp/r2-09-after-reset.png; echo "grim_after_reset_rc=$?"
timeout -k 5 60 python3 /tmp/atspi-probe.py list --app phosh-mobile-settings --max-depth 32 > /tmp/r2-atspi-after-reset.txt 2>/tmp/r2-atspi-after-reset.err
echo "atspi_after_reset_rc=$?"
echo "--- log Reset line"
grep -n "Resetting 'force-adaptive'" "$LOGF" | tail -3
echo "--- reset button counts"
printf 'reset_button_after='; grep -c '|button|Reset to default|' /tmp/r2-atspi-after-reset.txt
printf 'reset_button_before='; grep -c '|button|Reset to default|' /tmp/r2-atspi-reset.txt
printf 'pms_procs='; ps -eo comm | grep -cx phosh-mobile-se
