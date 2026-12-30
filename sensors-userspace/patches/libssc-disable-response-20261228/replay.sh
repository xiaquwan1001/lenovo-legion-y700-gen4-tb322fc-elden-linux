#!/bin/bash
# Rerun the disable TLV 0x11 mock cases on the host. No device access.
set -euo pipefail
sc=$(cd "$(dirname "$0")" && pwd)
src=$(realpath "${LIBSSC_SRC:?PR source tree}")
build=$(realpath "${LIBSSC_BUILD:?patched Meson cross build}")
root=$(realpath "${QEMU_SYSROOT:?Debian arm64 sysroot}")
base=
if [[ -n ${LIBSSC_BASE_BUILD:-} ]]; then
    base=$(realpath "$LIBSSC_BASE_BUILD")
fi
repeats=${REPEATS:-3}
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export LC_ALL=C.UTF-8
lib=$root/usr/lib/aarch64-linux-gnu
cc=(aarch64-linux-gnu-gcc -O2 -Wall -Wextra -Werror -I"$src/src" -I"$build/data"
    -I"$root/usr/include/glib-2.0" -I"$lib/glib-2.0/include" -I"$root/usr/include/libqmi-glib"
    -I"$root/usr/include/libqrtr-glib" -I"$root/usr/include/libmbim-glib" -I"$root/usr/include"
    "-Wl,-rpath-link,$lib")
libs=("$lib"/lib{qmi-glib,glib-2.0,gobject-2.0,gio-2.0}.so)

"${cc[@]}" "$sc/close-probe.c" "$build/src/libssc.so.2" "${libs[@]}" -o "$work/close-probe-new"
sha256sum "$build/src/libssc.so.2"
python3 -B "$sc/mock-disable.py" "$build" "$root" "$work/close-probe-new" new "$repeats"

if [[ -n $base ]]; then
    "${cc[@]}" "$sc/close-probe.c" "$base/src/libssc.so.2" "${libs[@]}" -o "$work/close-probe-old"
    sha256sum "$base/src/libssc.so.2"
    python3 -B "$sc/mock-disable.py" "$base" "$root" "$work/close-probe-old" old "$repeats"
fi
