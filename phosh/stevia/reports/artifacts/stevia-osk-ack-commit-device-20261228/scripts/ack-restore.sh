#!/bin/sh
# ack-restore.sh — return the device to its as-found state after the test:
# close only the foot window(s) we opened (/tmp/ack-foot-pids), restore Transform to
# the as-found value (argument), delete /tmp scratch. Drop-in removal is done by
# ack-probe-off.sh before this. POSIX sh; run from /tmp on device.
U=xuqianhui1001
UDIR=/run/user/1001
TRANSFORM=${1:-270}
runu() { runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
  DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" "$@"; }

echo "== foot pids before: $(ps -eo pid,comm | awk '$2=="foot" {print $1}' | tr '\n' ',')"
if [ -f /tmp/ack-foot-pids ]; then
    for p in $(cat /tmp/ack-foot-pids); do
        cmd=$(tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null)
        echo "killing foot pid=$p cmd=$cmd"
        kill "$p" 2>/dev/null
    done
fi
sleep 2
echo "== foot pids after: $(ps -eo pid,comm | awk '$2=="foot" {print $1}' | tr '\n' ',')"
echo "== transform back to $TRANSFORM"
runu wlr-randr --output DSI-1 --transform "$TRANSFORM"
sleep 2
echo "transform=$(runu wlr-randr 2>/dev/null | sed -n 's/^ *Transform: //p' | tr '\n' ',')"
echo "toplevels=$(runu wlrctl toplevel list 2>&1 | tr '\n' '|')"
echo "== cleanup device /tmp scratch"
rm -rf /tmp/ack-data /tmp/ack-stevia.log /tmp/ack-foot.log /tmp/ack-foot-pids
rm -f /tmp/ack-state.sh /tmp/ack-seq.sh /tmp/ack-foot-open.sh /tmp/ack-probe-on.sh \
      /tmp/ack-probe-off.sh /tmp/ack-deploy.sh /tmp/ack-rollback.sh /tmp/ack-restore.sh
rm -f /tmp/stevia-ack-20261228
echo "tmp_leftover=$(ls -d /tmp/ack* /tmp/stevia-ack* 2>/dev/null | tr '\n' ',')"
echo "== dropin dir"
ls -la /home/xuqianhui1001/.config/systemd/user/mobi.phosh.OSK.service.d/
echo "== end"
