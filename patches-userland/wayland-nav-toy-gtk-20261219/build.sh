#!/bin/sh
# Build nav-toy-gtk against the canonical wp_navigation_intent_v1 XML.
# Usage: sh build.sh  (run from repo root; output goes to out/wayland-nav-toy-gtk-20261219/)
set -eu
XML=${XML:-patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml}
OUT=${OUT:-out/wayland-nav-toy-gtk-20261219}
SRC=patches-userland/wayland-nav-toy-gtk-20261219

mkdir -p "$OUT"
wayland-scanner client-header "$XML" "$OUT/nav-client.h"
wayland-scanner private-code "$XML" "$OUT/nav-code.c"
cc -std=c11 -Wall -Wextra -Wno-unused-parameter -O2 \
   $(pkg-config --cflags gtk4 wayland-client) -I"$OUT" \
   "$SRC/main.c" "$OUT/nav-code.c" \
   $(pkg-config --libs gtk4 wayland-client) \
   -o "$OUT/nav-toy-gtk"
echo "built $OUT/nav-toy-gtk"
