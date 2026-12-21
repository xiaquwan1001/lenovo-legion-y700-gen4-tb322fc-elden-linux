#!/bin/bash
# build-cursor-capture.sh — build device/scripts/tools/cursor-capture (T127 G4-a).
#
#   device/scripts/build-cursor-capture.sh          # host build → device/scripts/tools/cursor-capture
#   device/scripts/build-cursor-capture.sh --cross  # aarch64 → device/out/tools-r79/cursor-capture
#
# Sources: device/scripts/tools/cursor-capture.c + wayland-scanner codegen from the *installed*
# wayland-protocols (staging/ext-image-capture-source-v1.xml,
# staging/ext-image-copy-capture-v1.xml, staging/ext-foreign-toplevel-list-v1.xml
# — the last one only because ext-image-capture-source references
# ext_foreign_toplevel_handle_v1_interface; dropping it is an unresolved symbol).
# Generated code lands in device/out/gen/cursor-capture/ (regenerated every run).
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
OUT_HOST="$REPO/device/scripts/tools/cursor-capture"
OUT_CROSS="$REPO/device/out/tools-r79/cursor-capture"
GEN="$REPO/device/out/gen/cursor-capture"
SRC="$REPO/device/scripts/tools/cursor-capture.c"

WP_DATADIR=${WP_DATADIR:-$(pkg-config --variable=pkgdatadir wayland-protocols 2>/dev/null || echo /usr/share/wayland-protocols)}
STAGING="$WP_DATADIR/staging"
SCANNER=${SCANNER:-$(pkg-config --variable=wayland_scanner wayland-scanner 2>/dev/null || echo wayland-scanner)}
CROSS=0
[ "${1:-}" = "--cross" ] && CROSS=1

for f in ext-image-capture-source/ext-image-capture-source-v1.xml \
         ext-image-copy-capture/ext-image-copy-capture-v1.xml \
         ext-foreign-toplevel-list/ext-foreign-toplevel-list-v1.xml; do
	[ -f "$STAGING/$f" ] || { echo "FATAL: missing $STAGING/$f (wayland-protocols too old?)" >&2; exit 1; }
done

mkdir -p "$GEN"
GEN_SRCS=()
for base in ext-image-capture-source-v1 ext-image-copy-capture-v1 ext-foreign-toplevel-list-v1; do
	dir=$(case "$base" in
		ext-image-capture-source-v1) echo ext-image-capture-source ;;
		ext-image-copy-capture-v1)   echo ext-image-copy-capture ;;
		*)                           echo ext-foreign-toplevel-list ;;
	esac)
	"$SCANNER" client-header "$STAGING/$dir/$base.xml" "$GEN/$base-client-protocol.h"
	"$SCANNER" private-code  "$STAGING/$dir/$base.xml" "$GEN/$base-protocol.c"
	GEN_SRCS+=("$GEN/$base-protocol.c")
done
echo "== generated ${#GEN_SRCS[@]} protocol sources in $GEN"

if [ "$CROSS" = 1 ]; then
	SYSROOT="$REPO/device/out/sysroot-sid-arm64"
	CC=${CC:-aarch64-linux-gnu-gcc}
	[ -d "$SYSROOT" ] || { echo "FATAL: no sysroot $SYSROOT" >&2; exit 1; }
	mkdir -p "$(dirname "$OUT_CROSS")"
	echo "== $CC --sysroot=$SYSROOT → $OUT_CROSS"
	"$CC" -Wall -Wextra -O2 --sysroot="$SYSROOT" -I"$GEN" \
		-o "$OUT_CROSS" "$SRC" "${GEN_SRCS[@]}" \
		-L"$SYSROOT/usr/lib/aarch64-linux-gnu" -lwayland-client -lz
	file -b "$OUT_CROSS"
	echo "== sha256 $(sha256sum "$OUT_CROSS" | cut -d' ' -f1)"
else
	CC=${CC:-cc}
	echo "== $CC — $OUT_HOST"
	# shellcheck disable=SC2046
	"$CC" -Wall -Wextra -O2 -I"$GEN" -o "$OUT_HOST" "$SRC" "${GEN_SRCS[@]}" \
		$(pkg-config --cflags --libs wayland-client zlib)
	file -b "$OUT_HOST"
	echo "== self-check: $OUT_HOST --selftest"
	"$OUT_HOST" --selftest
fi
