#!/bin/sh
# d2-restore.sh — return the device to its as-found state after the D2 attribution run.
# Removes the temporary OSK drop-in (done by d2-stevia-probe-off.sh before this),
# closes the foot window we opened, restores Transform 270, deletes /tmp scratch.
U=xuqianhui1001
UDIR=/run/user/1001
runu() { runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
  DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" "$@"; }

echo "== foot pids before: $(ps -eo pid,comm | awk '$2=="foot" {print $1}' | tr '\n' ',')"
for p in $(ps -eo pid,comm | awk '$2=="foot" {print $1}'); do
    if [ "$p" != "145691" ]; then
        cmd=$(tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null)
        echo "killing foot pid=$p cmd=$cmd"
        kill "$p" 2>/dev/null
    fi
done
sleep 2
echo "== foot pids after: $(ps -eo pid,comm | awk '$2=="foot" {print $1}' | tr '\n' ',')"
echo "== transform back to 270"
runu wlr-randr --output DSI-1 --transform 270
sleep 2
echo "transform=$(runu wlr-randr 2>/dev/null | sed -n 's/^ *Transform: //p' | tr '\n' ',')"
echo "toplevels=$(runu wlrctl toplevel list 2>&1 | tr '\n' '|')"
echo "== cleanup device /tmp scratch"
rm -rf /tmp/d2-data /tmp/d2-stevia.log /tmp/d2-foot.log /tmp/d2-probe.sh /tmp/d2-probe2.sh \
       /tmp/d2-state.sh /tmp/d2-seq.sh /tmp/d2-foot-open.sh /tmp/d2-stevia-probe-on.sh \
       /tmp/d2-stevia-probe-off.sh /tmp/d2-restore.sh
ls -d /tmp/d2* 2>&1 | head -5
echo "== dropin dir"
ls -la /home/xuqianhui1001/.config/systemd/user/mobi.phosh.OSK.service.d/
echo "== end"
