#!/bin/sh
# build.sh — cross-build popup-probe (aarch64) against DEVICE libwayland-client 1.23.1
# sysroot: out/sysroot-trixie-arm64 (no sid libs, no RPATH)
set -e
cd "$(dirname "$0")"

XML=/opt/elden/arm64-sid/build-phoc-mr-20261128/protocols/input-method-unstable-v2.xml
REPO=$(cd ../../.. && pwd)
SYSROOT=$REPO/out/sysroot-trixie-arm64
CC=aarch64-linux-gnu-gcc
SCANNER=wayland-scanner
OUT=popup-probe

[ -f "$XML" ] || { echo "missing protocol XML: $XML" >&2; exit 1; }
[ -e "$SYSROOT/usr/lib/aarch64-linux-gnu/libwayland-client.so.0" ] || { echo "missing sysroot" >&2; exit 1; }

SLOT_LABEL=${SLOT_LABEL:-y700-elden}
SLOT_NAME="$SLOT_LABEL:popup-probe"
SLOT_PAT="$(printf '%s' "$SLOT_LABEL" | tr ':' '_')_popup-probe"
SLOT=$(~/.pi/boot-agents/build-slot take "$SLOT_NAME" --jobs 2 | grep -o "[0-9]*-[0-9]*-${SLOT_PAT}" | head -1) || true
echo "slot=$SLOT"
trap '[ -n "$SLOT" ] && ~/.pi/boot-agents/build-slot drop "$SLOT" >/dev/null 2>&1; true' EXIT

mkdir -p gen
"$SCANNER" client-header "$XML" gen/input-method-unstable-v2-client-protocol.h
"$SCANNER" private-code "$XML" gen/input-method-unstable-v2-protocol.c

$CC --sysroot="$SYSROOT" -O2 -Wall -Wextra -o $OUT popup-probe.c \
    gen/input-method-unstable-v2-protocol.c \
    -I gen -I "$SYSROOT/usr/include" \
    -L "$SYSROOT/usr/lib/aarch64-linux-gnu" -lwayland-client

# no RPATH / RUNPATH: must resolve libwayland-client at runtime from device system
patchelf --remove-rpath $OUT 2>/dev/null || true

file $OUT
sha256sum $OUT
readelf -d $OUT | grep -E 'NEEDED|RPATH|RUNPATH'
echo "build OK"
