#!/bin/sh
# ack-foot-open.sh — start a foot terminal in the existing phosh session (detached)
# and record its pid(s) in /tmp/ack-foot-pids so ack-restore.sh kills only ours.
U=xuqianhui1001
UDIR=/run/user/1001
runu() { runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" "$@"; }
n0=$(ps -eo comm | grep -cx foot)
setsid runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
  DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" foot --working-directory=/tmp \
  >/tmp/ack-foot.log 2>&1 &
sleep 4
n1=$(ps -eo comm | grep -cx foot)
echo "foot_before=$n0 foot_after=$n1"
echo "toplevels=$(runu wlrctl toplevel list 2>&1 | tr '\n' '|')"
: > /tmp/ack-foot-pids
for p in $(ps -eo pid,comm | awk '$2=="foot" {print $1}'); do
    if [ "$p" != "${KEEP_FOOT_PID:-}" ]; then echo "$p" >> /tmp/ack-foot-pids; fi
done
echo "foot_pids_all=$(ps -eo pid,comm | awk '$2=="foot" {print $1}' | tr '\n' ',')"
echo "foot_pids_ours=$(tr '\n' ',' < /tmp/ack-foot-pids)"
