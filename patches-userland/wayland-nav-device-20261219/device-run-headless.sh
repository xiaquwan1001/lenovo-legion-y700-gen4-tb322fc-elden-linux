#!/bin/sh
# Device-side headless phoc (aarch64 nav-v2 build) + nav-toy-gtk + virtual-pointer edge swipe.
# POSIX sh; runs entirely under /tmp/navtest-intent. Does not touch /usr/bin/phoc or the live session.
set -u
BASE=/tmp/navtest-intent
RUN=$BASE/run
rm -rf "$RUN"
mkdir -p "$RUN/xdg"
chmod 700 "$RUN/xdg"
export XDG_RUNTIME_DIR="$RUN/xdg"
export WAYLAND_DISPLAY=navtest-1
export WLR_BACKENDS=headless
export WLR_HEADLESS_OUTPUTS=1
export GSETTINGS_BACKEND=memory
export GSETTINGS_SCHEMA_DIR="$BASE/schemas"
export G_MESSAGES_DEBUG=phoc-navigation-intent
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/nobus
env -u DISPLAY timeout -k 5 30 "$BASE/phoc" -v --socket navtest-1 > "$RUN/phoc.log" 2>&1 &
PHOC=$!
sleep 3
env -u DISPLAY WAYLAND_DEBUG=1 timeout -k 2 14 "$BASE/nav-toy-gtk" > "$RUN/toy.log" 2>&1 &
TOY=$!
sleep 3
env -u DISPLAY timeout -k 2 8 "$BASE/inject-virtual-swipe" > "$RUN/inject.log" 2>&1
echo "inject_rc=$?" >> "$RUN/inject.log"
sleep 2
kill "$TOY" 2>/dev/null
wait "$TOY" 2>/dev/null
kill "$PHOC" 2>/dev/null
wait "$PHOC" 2>/dev/null
echo "headless-run-done"
