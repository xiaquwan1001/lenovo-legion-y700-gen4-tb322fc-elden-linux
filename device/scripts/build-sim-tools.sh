#!/bin/bash
# build-sim-tools.sh — cross-compile T127 D1 tools (r78 lane A).
#   ds-probe  : zphoc_device_state_v1 capabilities one-shot reader
#               (needs glibc sysroot + libwayland-client → aarch64-linux-gnu-gcc)
#   uhid-kbd  : /dev/uhid fake physical keyboard (no deps → musl static preferred)
# Outputs: device/out/tools-r78/{ds-probe,uhid-kbd}. Idempotent: regenerates every run.
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
OUT="$REPO/device/out/tools-r78"
GEN="$OUT/gen"
XML="${PHOC_PROTO_XML:-$REPO/kernel/cache/wt/phoc-pointer-drag-r77/protocols/phoc-device-state-unstable-v1.xml}"
SYSROOT="$REPO/device/out/sysroot-sid-arm64"
mkdir -p "$OUT" "$GEN"

CC=""
for cand in aarch64-linux-gnu-gcc \
            "$HOME/toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc"; do
	if command -v "$cand" >/dev/null 2>&1 || [ -x "$cand" ]; then
		CC="$cand"; break
	fi
done
[ -n "$CC" ] || { echo "FATAL: no aarch64 cross gcc found (gnu or musl)" >&2; exit 1; }
echo "== selected cross compiler: $CC"

# 1) generate wayland protocol header (host wayland-scanner)
SCANNER=$(pkg-config --variable=wayland_scanner wayland-scanner 2>/dev/null || echo wayland-scanner)
echo "== $SCANNER client-header $XML -> $GEN/phoc-device-state-unstable-v1-client-protocol.h"
"$SCANNER" client-header "$XML" "$GEN/phoc-device-state-unstable-v1-client-protocol.h"
echo "== $SCANNER private-code $XML -> $GEN/phoc-device-state-unstable-v1-client-protocol.c"
"$SCANNER" private-code "$XML" "$GEN/phoc-device-state-unstable-v1-client-protocol.c"

# 2) ds-probe — dynamic, linked against the on-device libwayland via the sid sysroot
echo "== $CC --sysroot=$SYSROOT -I$GEN -o $OUT/ds-probe $REPO/phosh/scripts/tools/ds-probe.c -lwayland-client"
"$CC" -Wall -O2 --sysroot="$SYSROOT" -I"$GEN" \
	-o "$OUT/ds-probe" "$REPO/phosh/scripts/tools/ds-probe.c" \
	"$GEN/phoc-device-state-unstable-v1-client-protocol.c" -lwayland-client
file -b "$OUT/ds-probe"

# 3) uhid-kbd — prefer musl static (no runtime deps on device)
MUSL="$HOME/toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc"
if [ -x "$MUSL" ]; then
	echo "== $MUSL -static -o $OUT/uhid-kbd $REPO/phosh/scripts/tools/uhid-kbd.c"
	"$MUSL" -Wall -O2 -static -o "$OUT/uhid-kbd" "$REPO/phosh/scripts/tools/uhid-kbd.c"
else
	echo "== $CC -O2 -o $OUT/uhid-kbd $REPO/phosh/scripts/tools/uhid-kbd.c (musl missing, dynamic)"
	"$CC" -Wall -O2 -o "$OUT/uhid-kbd" "$REPO/phosh/scripts/tools/uhid-kbd.c"
fi
file -b "$OUT/uhid-kbd"

echo "== sha256:"
sha256sum "$OUT/ds-probe" "$OUT/uhid-kbd"
echo "== done."
