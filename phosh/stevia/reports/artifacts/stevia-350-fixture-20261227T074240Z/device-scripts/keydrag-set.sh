#!/bin/sh
# keydrag-set.sh on|off — set mobi.phosh.osk osk-features (online session bus)
U=xuqianhui1001
UDIR=/run/user/1001
case "${1:-}" in
	on) v="['key-indicator', 'key-drag']" ;;
	off) v="['key-indicator']" ;;
	*) echo "usage: keydrag-set.sh on|off" >&2; exit 2 ;;
esac
runuser -u "$U" -- env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR="$UDIR" \
	WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" \
	gsettings set mobi.phosh.osk osk-features "$v"
runuser -u "$U" -- env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR="$UDIR" \
	WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" \
	gsettings get mobi.phosh.osk osk-features
