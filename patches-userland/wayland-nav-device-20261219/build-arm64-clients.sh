#!/bin/bash
# Cross-build aarch64 nav-toy-gtk + inject-virtual-swipe against out/sysroot-sid-arm64.
# Usage: bash out/device-nav-intent-test-20261219/build-arm64-clients.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
D=out/device-nav-intent-test-20261219
SYS=$PWD/out/sysroot-sid-arm64
OUT=$PWD/$D/arm64
mkdir -p "$OUT"

export PKG_CONFIG_SYSROOT_DIR="$SYS"
export PKG_CONFIG_LIBDIR="$SYS/usr/lib/aarch64-linux-gnu/pkgconfig:$SYS/usr/share/pkgconfig"
export PKG_CONFIG_ALLOW_CROSS=1
CC="aarch64-linux-gnu-gcc --sysroot=$SYS"

XML=patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v2.xml
wayland-scanner client-header "$XML" "$OUT/nav-client.h"
wayland-scanner private-code "$XML" "$OUT/nav-code.c"

# shellcheck disable=SC2086
$CC -std=c11 -Wall -Wextra -Wno-unused-parameter -O2 \
    $(pkg-config --cflags gtk4 wayland-client) -I"$OUT" \
    patches-userland/wayland-nav-toy-gtk-20261219/main.c "$OUT/nav-code.c" \
    $(pkg-config --libs gtk4 wayland-client) \
    -o "$OUT/nav-toy-gtk"

# inject-virtual-swipe: headers/code already generated in r142 out dir (read-only use)
TOOLS=out/phoc-nav-v2-20261219/tools
# shellcheck disable=SC2086
$CC -std=c11 -D_GNU_SOURCE -Wall -Wextra -Wno-unused-parameter -O2 \
    $(pkg-config --cflags wayland-client) -I"$TOOLS" \
    "$TOOLS/inject-virtual-swipe.c" "$TOOLS/wlr-virtual-pointer-code.c" \
    $(pkg-config --libs wayland-client) \
    -o "$OUT/inject-virtual-swipe"

file "$OUT/nav-toy-gtk" "$OUT/inject-virtual-swipe"
sha256sum "$OUT/nav-toy-gtk" "$OUT/inject-virtual-swipe"
