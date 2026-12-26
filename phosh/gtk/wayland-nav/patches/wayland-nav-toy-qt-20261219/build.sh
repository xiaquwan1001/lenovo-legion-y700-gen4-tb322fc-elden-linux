#!/bin/sh
# Build nav-toy-qt against the canonical wp_navigation_intent_v1 XML.
# Qt6 headers are taken from an unpacked qt6-base-dev/qt6-base-private-dev tree (no system install):
#   QTDEV=out/wayland-nav-toy-qt-20261219/qt-dev  (dpkg-deb -x output)
# Usage: sh patches-userland/wayland-nav-toy-qt-20261219/build.sh  (from repo root)
set -eu
XML=${XML:-patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml}
OUT=${OUT:-out/wayland-nav-toy-qt-20261219}
SRC=patches-userland/wayland-nav-toy-qt-20261219
QTDEV=${QTDEV:-$OUT/qt-dev}
QTINC=$QTDEV/usr/include/x86_64-linux-gnu/qt6

if [ ! -d "$QTINC/QtCore" ]; then
    echo "missing Qt6 headers under $QTINC (unpack qt6-base-dev/qt6-base-private-dev there)" >&2
    exit 1
fi

mkdir -p "$OUT"
wayland-scanner client-header "$XML" "$OUT/nav-client.h"
wayland-scanner private-code "$XML" "$OUT/nav-code.c"

cc -std=c11 -O2 -c $(pkg-config --cflags wayland-client) \
    "$OUT/nav-code.c" -o "$OUT/nav-code.o"
g++ -std=c++17 -fPIC -Wall -Wextra -Wno-unused-parameter -O2 \
    -I"$OUT" \
    -I"$QTINC" -I"$QTINC/QtCore" -I"$QTINC/QtGui" \
    -I"$QTINC/QtGui/6.10.2" -I"$QTINC/QtGui/6.10.2/QtGui" \
    -I"$QTINC/QtCore/6.10.2" -I"$QTINC/QtCore/6.10.2/QtCore" \
    $(pkg-config --cflags wayland-client) \
    "$SRC/main.cpp" "$OUT/nav-code.o" \
    -L/usr/lib/x86_64-linux-gnu -l:libQt6Core.so.6 -l:libQt6Gui.so.6 \
    $(pkg-config --libs wayland-client) \
    -o "$OUT/nav-toy-qt"
echo "built $OUT/nav-toy-qt"
