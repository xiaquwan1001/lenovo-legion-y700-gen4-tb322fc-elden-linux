#!/bin/sh
# d2-foot-open.sh — start a foot terminal in the existing phosh session (detached)
U=xuqianhui1001
UDIR=/run/user/1001
runu() { runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" "$@"; }
n0=$(ps -eo comm | grep -cx foot)
setsid runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
  DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" foot --working-directory=/tmp \
  >/tmp/d2-foot.log 2>&1 &
sleep 4
n1=$(ps -eo comm | grep -cx foot)
echo "foot_before=$n0 foot_after=$n1"
echo "toplevels=$(runu wlrctl toplevel list 2>&1 | tr '\n' '|')"
echo "foot_pids=$(ps -eo pid,comm | awk '$2=="foot" {print $1}' | tr '\n' ',')"
