#!/bin/sh
# pms !418 rework retest (commit 4e27a1b2): app page + adaptive switch + back
USERENV="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
gs() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV gsettings "$@"; }
USER() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV "$@"; }
LOGF=/tmp/pms3.log

printf 'start force-adaptive='; gs get mobi.phosh.shell force-adaptive
printf 'start last-panel='; gs get mobi.phosh.MobileSettings last-panel

# logical (584,185) -> normalized 40287,20376 : first app row (Advanced Network Configuration)
/tmp/uiclickabs 40287 20376; echo "click_approw_rc=$?"
sleep 2
printf 'after_approw last-panel='; gs get mobi.phosh.MobileSettings last-panel
USER grim /tmp/r3-02-apppage.png; echo "grim_apppage_rc=$?"
timeout -k 5 60 python3 /tmp/atspi-probe.py list --app phosh-mobile-settings --max-depth 32 > /tmp/r3-atspi-apppage.txt 2>/tmp/r3-atspi-apppage.err
echo "atspi_apppage_rc=$?"
grep -n "Opening per application page" "$LOGF" | tail -3

# logical (834,211) -> normalized 57533,23240 : Treat as adaptive switch
/tmp/uiclickabs 57533 23240; echo "click_switch_on_rc=$?"
sleep 2
printf 'switch_on force-adaptive='; gs get mobi.phosh.shell force-adaptive
USER grim /tmp/r3-04-switch-on.png; echo "grim_switch_on_rc=$?"
grep -n "Treating\|Resetting\|application.*adaptive\|adaptive.*application" "$LOGF" | tail -5

/tmp/uiclickabs 57533 23240; echo "click_switch_off_rc=$?"
sleep 2
printf 'switch_off force-adaptive='; gs get mobi.phosh.shell force-adaptive
USER grim /tmp/r3-05-switch-off.png

/tmp/uiclickabs 57533 23240; echo "click_switch_on2_rc=$?"
sleep 2
printf 'switch_on2 force-adaptive='; gs get mobi.phosh.shell force-adaptive
USER grim /tmp/r3-06-switch-on2.png

# logical (259,55) -> normalized 17867,6058 : back arrow
/tmp/uiclickabs 17867 6058; echo "click_back_rc=$?"
sleep 2
printf 'after_back last-panel='; gs get mobi.phosh.MobileSettings last-panel
USER grim /tmp/r3-03-back.png; echo "grim_back_rc=$?"
echo "pms_procs=$(ps -eo comm | grep -cx phosh-mobile-se)"
