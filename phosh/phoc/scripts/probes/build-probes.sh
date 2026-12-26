#!/bin/bash
# build-probes.sh — host cross-compile wrapper for the phoc !838 multi-output
# fixture probes (phoc-layer-stall, wlr-ftl-close).
#
# Probes are cross-compiled on the host (aarch64-linux-gnu toolchain + arm64
# sysroot); nothing is compiled on the device. Protocol bindings are generated
# with wayland-scanner from a phoc/wlroots protocol xml directory.
#
# Usage:
#   bash phosh/phoc/scripts/probes/build-probes.sh [--dry-run] [--selftest]
#
# Env overrides (all optional):
#   SYSROOT        arm64 sysroot            (default /opt/elden/arm64-sid)
#   CC             cross compiler           (default aarch64-linux-gnu-gcc)
#   SCANNER        wayland-scanner binary   (default wayland-scanner)
#   PROBES_XML_DIR dir with wlr-layer-shell-unstable-v1.xml and
#                  wlr-foreign-toplevel-management-unstable-v1.xml
#   XDG_SHELL_XML  xdg-shell.xml (wlr-layer-shell's get_popup links
#                  xdg_popup_interface) (default: wayland-protocols stable path)
#   GEN_DIR        generated protocol code  (default <repo>/device/out/gen/phoc-838-mo-probes)
#   PROBE_OUT      probe binaries           (default <repo>/device/out/phoc-838-mo-probes)
#
# --selftest checks toolchain/sysroot/xml availability and exits (no compile).
# --dry-run prints the commands it would run.
set -u
SELF_DIR=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$SELF_DIR/../../../.." && pwd)
SRC_DIR=$SELF_DIR
SYSROOT=${SYSROOT:-/opt/elden/arm64-sid}
CC=${CC:-aarch64-linux-gnu-gcc}
SCANNER=${SCANNER:-wayland-scanner}
GEN_DIR=${GEN_DIR:-$REPO/device/out/gen/phoc-838-mo-probes}
PROBE_OUT=${PROBE_OUT:-$REPO/device/out/phoc-838-mo-probes}
MODE=build

case "${1:-}" in
'') MODE=build ;;
--dry-run) MODE=dry ;;
--selftest) MODE=selftest ;;
-h|--help) sed -n '2,22p' "$0"; exit 0 ;;
*) echo "build-probes.sh: unknown argument: $1" >&2; exit 2 ;;
esac

xml_candidates=()
[ -n "${PROBES_XML_DIR:-}" ] && xml_candidates+=("$PROBES_XML_DIR")
xml_candidates+=(
	/tmp/phoc-838-rework-20261226/protocols
	/opt/elden/arm64-sid/build-phoc-mr-20261128/subprojects/wlroots-0.20.x/protocol
)
XML_DIR=
for d in "${xml_candidates[@]}"; do
	if [ -f "$d/wlr-layer-shell-unstable-v1.xml" ] &&
	   [ -f "$d/wlr-foreign-toplevel-management-unstable-v1.xml" ]; then
		XML_DIR=$d
		break
	fi
done

XDG_SHELL_XML=${XDG_SHELL_XML:-}
if [ -z "$XDG_SHELL_XML" ]; then
	for d in /usr/share/wayland-protocols/stable/xdg-shell/xdg-shell.xml \
	         "$SYSROOT/usr/share/wayland-protocols/stable/xdg-shell/xdg-shell.xml"; do
		[ -f "$d" ] && { XDG_SHELL_XML=$d; break; }
	done
fi

problem() { echo "build-probes: $*" >&2; }

if [ "$MODE" = selftest ]; then
	missing=0
	command -v "$CC" >/dev/null 2>&1 || { problem "missing cross compiler $CC"; missing=1; }
	command -v "$SCANNER" >/dev/null 2>&1 || { problem "missing $SCANNER"; missing=1; }
	[ -f "$SYSROOT/usr/include/wayland-client.h" ] || { problem "missing $SYSROOT/usr/include/wayland-client.h"; missing=1; }
	[ -e "$SYSROOT/usr/lib/aarch64-linux-gnu/libwayland-client.so" ] || { problem "missing $SYSROOT/usr/lib/aarch64-linux-gnu/libwayland-client.so"; missing=1; }
	[ -n "$XML_DIR" ] || { problem "no protocol xml dir (set PROBES_XML_DIR)"; missing=1; }
	[ -n "$XDG_SHELL_XML" ] || { problem "missing xdg-shell.xml (set XDG_SHELL_XML)"; missing=1; }
	[ -f "$SRC_DIR/phoc-layer-stall.c" ] || { problem "missing phoc-layer-stall.c"; missing=1; }
	[ -f "$SRC_DIR/wlr-ftl-close.c" ] || { problem "missing wlr-ftl-close.c"; missing=1; }
	if [ "$missing" = 0 ]; then
		echo "selftest: OK cc=$CC sysroot=$SYSROOT xml=$XML_DIR xdg_shell=$XDG_SHELL_XML"
		exit 0
	fi
	exit 3
fi

[ -n "$XML_DIR" ] || { problem "no protocol xml dir (set PROBES_XML_DIR)"; exit 3; }
[ -n "$XDG_SHELL_XML" ] || { problem "missing xdg-shell.xml (set XDG_SHELL_XML)"; exit 3; }
[ -f "$SYSROOT/usr/include/wayland-client.h" ] || { problem "missing sysroot $SYSROOT"; exit 3; }

run_cmd() {
	if [ "$MODE" = dry ]; then
		printf '[dry-run] %s\n' "$*"
	else
		"$@" || exit 1
	fi
}

run_cmd mkdir -p "$GEN_DIR" "$PROBE_OUT"

build_one() { # name xml gen_base [extra_gen_protocol_c]
	local name=$1 xml=$2 gen=$3 extra=${4:-}
	run_cmd "$SCANNER" client-header "$xml" "$GEN_DIR/$gen-client-protocol.h"
	run_cmd "$SCANNER" private-code "$xml" "$GEN_DIR/$gen-protocol.c"
	run_cmd "$CC" -Wall -Wextra -O2 --sysroot="$SYSROOT" -I"$GEN_DIR" -I"$SRC_DIR" \
		-o "$PROBE_OUT/$name" \
		"$SRC_DIR/$name.c" "$GEN_DIR/$gen-protocol.c" $extra \
		-L"$SYSROOT/usr/lib/aarch64-linux-gnu" -lwayland-client
}

# xdg-shell: only needed to satisfy wlr-layer-shell's get_popup(xdg_popup) symbol
run_cmd "$SCANNER" client-header "$XDG_SHELL_XML" "$GEN_DIR/xdg-shell-client-protocol.h"
run_cmd "$SCANNER" private-code "$XDG_SHELL_XML" "$GEN_DIR/xdg-shell-protocol.c"

build_one phoc-layer-stall "$XML_DIR/wlr-layer-shell-unstable-v1.xml" wlr-layer-shell \
	"$GEN_DIR/xdg-shell-protocol.c"
build_one wlr-ftl-close "$XML_DIR/wlr-foreign-toplevel-management-unstable-v1.xml" wlr-ftl

if [ "$MODE" = dry ]; then
	echo "[dry-run] xml-dir=$XML_DIR out=$PROBE_OUT"
	exit 0
fi

for p in phoc-layer-stall wlr-ftl-close; do
	echo "== $PROBE_OUT/$p $(file -b "$PROBE_OUT/$p") sha256=$(sha256sum "$PROBE_OUT/$p" | cut -d' ' -f1)"
done
