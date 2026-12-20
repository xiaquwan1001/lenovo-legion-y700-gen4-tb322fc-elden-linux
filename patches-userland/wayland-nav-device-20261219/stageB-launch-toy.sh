#!/bin/sh
BASE=/tmp/navtest-intent
R=$BASE/run-live2
mkdir -p "$R"; chown 1001:1001 "$R"
setsid setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 \
  XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus \
  WAYLAND_DEBUG=1 GSETTINGS_BACKEND=memory \
  "$BASE/nav-toy-gtk" > "$R/toy.log" 2>&1 < /dev/null &
sleep 4
echo "toy_proc=$(ps -eo comm | grep -cx nav-toy-gtk)"
setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 \
  XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 \
  timeout -k 2 10 grim /tmp/navshotB.png > /dev/null 2>&1
echo "grim_rc=$?"
