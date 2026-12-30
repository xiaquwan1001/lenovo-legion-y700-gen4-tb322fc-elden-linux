#!/bin/sh
# rot.sh 0|90|180|270 — set DSI-1 transform and read back
T=${1:?usage: rot.sh 0|90|180|270}
case "$T" in
	0) wt=normal ;;
	90|180|270) wt=$T ;;
	*) echo "rot.sh: bad transform $T" >&2; exit 2 ;;
esac
U=xuqianhui1001
UDIR=/run/user/1001
runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
	wlr-randr --output DSI-1 --transform "$wt" || exit 1
sleep 1.0
runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
	wlr-randr | grep -E 'px,|Transform|Scale|Enabled'
