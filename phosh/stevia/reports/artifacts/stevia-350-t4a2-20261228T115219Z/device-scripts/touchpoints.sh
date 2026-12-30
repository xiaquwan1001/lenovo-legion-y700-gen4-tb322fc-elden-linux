#!/bin/sh
# touchpoints.sh on|off|get — phoc DebugControl TouchPoints
U=xuqianhui1001
UDIR=/run/user/1001
case "${1:-}" in
	on) v=true ;;
	off) v=false ;;
	*) echo "usage: touchpoints.sh on|off" >&2; exit 2 ;;
esac
runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
	DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" \
	busctl --user set-property mobi.phosh.Phoc.DebugControl \
	/mobi/phosh/Phoc/DebugControl mobi.phosh.Phoc.DebugControl TouchPoints b "$v"
sleep 0.4
runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
	DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" \
	busctl --user get-property mobi.phosh.Phoc.DebugControl \
	/mobi/phosh/Phoc/DebugControl mobi.phosh.Phoc.DebugControl TouchPoints
