#!/bin/sh
# pms !418 rework device re-test (2026-12-26 resume): click Reset to default at verified bottom position
USERENV="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
gs() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV gsettings "$@"; }
USER() { setpriv --reuid=1001 --regid=1001 --init-groups env $USERENV "$@"; }
LOGF=/tmp/pms-rework2.log

printf 'pre_click force-adaptive='; gs get mobi.phosh.shell force-adaptive
# Reset to default row logical (589,525) -> normalized 40632,57825
/tmp/uiclickabs 40632 57825; echo "click_reset_rc=$?"
sleep 2
printf 'after_reset force-adaptive='; gs get mobi.phosh.shell force-adaptive
USER grim /tmp/r2-09-after-reset.png; echo "grim_after_reset_rc=$?"
timeout -k 5 60 python3 /tmp/atspi-probe.py list --app phosh-mobile-settings --max-depth 32 > /tmp/r2-atspi-after-reset.txt 2>/tmp/r2-atspi-after-reset.err
echo "atspi_after_reset_rc=$?"
echo "--- log Reset line"
grep -n "Resetting 'force-adaptive'" "$LOGF" | tail -3
printf 'reset_button_after='; grep -c '|button|Reset to default|' /tmp/r2-atspi-after-reset.txt
echo "pms_procs=$(ps -eo comm | grep -cx phosh-mobile-se)"
