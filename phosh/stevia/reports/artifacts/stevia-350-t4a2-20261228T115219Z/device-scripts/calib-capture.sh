#!/bin/sh
# calib-capture.sh <px> <py> <tag> — long-press 4000ms + grim -a/-b during hold (POSIX sh)
px=$1
py=$2
tag=$3
U=xuqianhui1001
UDIR=/run/user/1001
runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
	VS_W=1904 VS_H=3040 /usr/local/bin/uinput-touch long-press "$px" "$py" 4000 \
	>/dev/null 2>&1 &
sleep 1.3
runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
	grim "/tmp/tcal-$tag-a.png" || echo "grim-a fail" >&2
sleep 0.8
runuser -u "$U" -- env XDG_RUNTIME_DIR="$UDIR" WAYLAND_DISPLAY=wayland-0 \
	grim "/tmp/tcal-$tag-b.png" || echo "grim-b fail" >&2
wait
