#!/bin/sh
BASE=/tmp/navtest-intent
export VS_W=1904 VS_H=3040
say() { echo "$*"; }
say "toy_before=$(ps -eo comm | grep -cx nav-toy-gtk)"
"$BASE/uinput-touch" swipe 64 1600 1280 1600 20 > "$BASE/run-live2/swipe1.log" 2>&1
say "swipe1_left_navonly_rc=$?"
sleep 2
"$BASE/uinput-touch" swipe 1840 1600 640 1600 20 > "$BASE/run-live2/swipe2.log" 2>&1
say "swipe2_right_navonly_rc=$?"
sleep 2
"$BASE/uinput-touch" swipe 64 1600 1280 1600 20 > "$BASE/run-live2/swipe3.log" 2>&1
say "swipe3_left_navonly_rc=$?"
sleep 2
say "toy_after=$(ps -eo comm | grep -cx nav-toy-gtk)"
say "===TOY_EVENTS"
grep -aE 'Message|intent\(|set_availability|intent:' "$BASE/run-live2/toy.log" | tail -40
setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 \
  XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 \
  timeout -k 2 10 grim /tmp/navshotC.png > /dev/null 2>&1
say "grim_rc=$?"
