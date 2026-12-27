#!/bin/sh
# restart-target.sh [TEXT] — kill + relaunch elden-osk-flow-target (app-id fixture)
TEXT=${1:-}
U=xuqianhui1001
UDIR=/run/user/1001
pids=$(ps -eo pid=,args= | grep '[e]lden-osk-flow-target --entry --app-id fixture' | awk '{print $1}')
if [ -n "$pids" ]; then kill $pids 2>/dev/null || true; fi
sleep 0.5
rm -f /tmp/elden-osk-flow-fixture.state /tmp/elden-osk-flow-fixture.ctl
runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 HOME="$UDIR" \
	DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" \
	nohup /tmp/elden-osk-flow-target --entry --app-id fixture --text "$TEXT" \
	--purpose normal --completion never --settle 2 >/tmp/fixture-target.log 2>&1 &
sleep 2.5
/tmp/elden-osk-flow-target --dump --app-id fixture
