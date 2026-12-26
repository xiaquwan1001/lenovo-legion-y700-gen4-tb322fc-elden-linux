#!/bin/sh
# Build nav-gdk-client against the patched GTK host build (out/wayland-nav-gdk-20261219/build-host).
# Usage: sh patches-userland/wayland-nav-gdk-client-20261219/build.sh  (run from repo root)
# Output: out/wayland-nav-gdk-client-20261219/nav-gdk-client
set -eu

SRC=patches-userland/wayland-nav-gdk-client-20261219
OUT=${OUT:-out/wayland-nav-gdk-client-20261219}
BUILD=${BUILD:-out/wayland-nav-gdk-20261219/build-host}
GTK_SRC=${GTK_SRC:-$HOME/src/gtk10010}

if [ ! -f "$BUILD/gtk/libgtk-4.so.1.2502.0" ]; then
  echo "missing patched GTK build: $BUILD/gtk/libgtk-4.so.1.2502.0" >&2
  exit 1
fi
if [ ! -f "$GTK_SRC/gdk/gdksurface.h" ]; then
  echo "missing GTK source tree: $GTK_SRC" >&2
  exit 1
fi
if ! grep -q "gdk_surface_set_navigation_availability" "$GTK_SRC/gdk/gdksurface.h"; then
  echo "GTK source tree $GTK_SRC is not patched (no gdk_surface_set_navigation_availability)" >&2
  exit 1
fi

mkdir -p "$OUT"

export PKG_CONFIG_PATH="$BUILD/meson-uninstalled${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
CFLAGS_PKG=$(pkg-config --cflags gtk4-uninstalled)
LIBS_PKG=$(pkg-config --libs gtk4-uninstalled)

RPATH="$BUILD/gtk:$BUILD/subprojects/glib/glib:$BUILD/subprojects/glib/gobject:$BUILD/subprojects/glib/gio:$BUILD/subprojects/glib/gmodule:$BUILD/subprojects/pango/pango:$BUILD/subprojects/fontconfig"

# shellcheck disable=SC2086
cc -std=c11 -Wall -Wextra -Werror=implicit-function-declaration -O2 \
   $CFLAGS_PKG \
   "$SRC/main.c" \
   $LIBS_PKG \
   -Wl,-rpath,"$RPATH" \
   -o "$OUT/nav-gdk-client"

echo "built $OUT/nav-gdk-client"
