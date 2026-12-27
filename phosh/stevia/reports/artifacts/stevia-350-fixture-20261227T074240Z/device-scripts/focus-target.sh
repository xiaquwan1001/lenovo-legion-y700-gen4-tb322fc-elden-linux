#!/bin/sh
# focus-target.sh — bring the fixture target toplevel to front
U=xuqianhui1001
UDIR=/run/user/1001
runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
	wlrctl toplevel focus python3
sleep 0.4
runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
	wlrctl toplevel list
