#!/bin/sh
# pms !418 rework retest (commit 4e27a1b2): sidebar switch, scroll to bottom, Reset click + toast capture
USERENV="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
gs() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV gsettings "$@"; }
USER() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV "$@"; }
LOGF=/tmp/pms3.log

# sidebar Top Bar logical (117,145) -> 8071,15971
/tmp/uiclickabs 8071 15971; echo "click_topbar_rc=$?"
sleep 2
printf 'after_topbar last-panel='; gs get mobi.phosh.MobileSettings last-panel
USER grim /tmp/r3-06-topbar.png

# sidebar Applications logical (117,235) -> 8071,25884
/tmp/uiclickabs 8071 25884; echo "click_apps_side_rc=$?"
sleep 2
printf 'after_apps_side last-panel='; gs get mobi.phosh.MobileSettings last-panel
USER grim /tmp/r3-07-apps-again.png
echo "pms_procs=$(ps -eo comm | grep -cx phosh-mobile-se)"

# scroll to real bottom: 200 ticks down at logical (600,300) -> 41391,33043
/tmp/uiwheel 41391 33043 -200; echo "wheel_rc=$?"
sleep 2
printf 'pre_reset force-adaptive='; gs get mobi.phosh.shell force-adaptive
USER grim /tmp/r3-08-resetrow.png; echo "grim_resetrow_rc=$?"
timeout -k 5 60 python3 /tmp/atspi-probe.py list --app phosh-mobile-settings --max-depth 32 > /tmp/r3-atspi-reset.txt 2>/tmp/r3-atspi-reset.err
echo "atspi_reset_rc=$?"
printf 'reset_button_before='; grep -c '|button|Reset to default|' /tmp/r3-atspi-reset.txt

# Reset to default row logical (589,525) -> normalized 40632,57825
/tmp/uiclickabs 40632 57825; echo "click_reset_rc=$?"
sleep 1
USER grim /tmp/r3-09-toast.png; echo "grim_toast_rc=$?"
sleep 2
printf 'after_reset force-adaptive='; gs get mobi.phosh.shell force-adaptive
USER grim /tmp/r3-10-after-reset.png; echo "grim_after_reset_rc=$?"
timeout -k 5 60 python3 /tmp/atspi-probe.py list --app phosh-mobile-settings --max-depth 32 > /tmp/r3-atspi-after-reset.txt 2>/tmp/r3-atspi-after-reset.err
echo "atspi_after_reset_rc=$?"
echo "--- log Reset line"
grep -n "Resetting 'force-adaptive'" "$LOGF" | tail -3
printf 'reset_button_after='; grep -c '|button|Reset to default|' /tmp/r3-atspi-after-reset.txt
printf 'pms_procs='; ps -eo comm | grep -cx phosh-mobile-se
