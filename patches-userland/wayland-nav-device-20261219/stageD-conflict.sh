#!/bin/sh
BASE=/tmp/navtest-intent
export VS_W=1904 VS_H=3040
echo "toy_before=$(ps -eo comm | grep -cx nav-toy-gtk)"
"$BASE/uinput-touch" swipe 26 1600 1280 1600 20 > "$BASE/run-live2/swipe4.log" 2>&1
echo "swipe4_left_edgeconflict_rc=$?"
sleep 2
echo "toy_after=$(ps -eo comm | grep -cx nav-toy-gtk)"
echo "===TOY_EVENTS"
grep -aE 'Message|intent\(|set_availability|intent:|xdg_toplevel.*close' "$BASE/run-live2/toy.log" | tail -25
setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 \
  XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 \
  timeout -k 2 10 grim /tmp/navshotD.png > /dev/null 2>&1
echo "grim_rc=$?"
