#!/bin/sh
# osk-set.sh on|off — toggle org.gnome.desktop.a11y.applications screen-keyboard-enabled
U=xuqianhui1001
UDIR=/run/user/1001
case "${1:-}" in
	on|true) v=true ;;
	off|false) v=false ;;
	*) echo "usage: osk-set.sh on|off" >&2; exit 2 ;;
esac
runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
	DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" \
	gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled "$v"
runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
	DBUS_SESSION_BUS_ADDRESS="unix:path=$UDIR/bus" \
	gsettings get org.gnome.desktop.a11y.applications screen-keyboard-enabled
