#!/bin/sh
# pms !418 rework device re-test (2026-12-26 resume): back from accidentally opened app page, scroll to real bottom
USERENV="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
gs() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV gsettings "$@"; }
USER() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV "$@"; }

# back arrow logical (259,55) -> 17867,6058
/tmp/uiclickabs 17867 6058; echo "click_back_rc=$?"
sleep 2
printf 'after_back last-panel='; gs get mobi.phosh.MobileSettings last-panel

# scroll to bottom: 200 wheel ticks down at content center logical (600,300) -> 41391,33043
/tmp/uiwheel 41391 33043 -200; echo "wheel_bottom_rc=$?"
sleep 2
printf 'pre_reset force-adaptive='; gs get mobi.phosh.shell force-adaptive
USER grim /tmp/r2-08b-resetrow.png; echo "grim_resetrow_rc=$?"
timeout -k 5 60 python3 /tmp/atspi-probe.py list --app phosh-mobile-settings --max-depth 32 > /tmp/r2-atspi-resetb.txt 2>/tmp/r2-atspi-resetb.err
echo "atspi_reset_rc=$?"
printf 'reset_button_before='; grep -c '|button|Reset to default|' /tmp/r2-atspi-resetb.txt
echo "pms_procs=$(ps -eo comm | grep -cx phosh-mobile-se)"
