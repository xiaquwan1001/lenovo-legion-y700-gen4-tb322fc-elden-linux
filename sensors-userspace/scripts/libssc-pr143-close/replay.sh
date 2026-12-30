#!/bin/bash
# Rerun the two QEMU probes by default. Only --device OUT accesses the tablet.
set -euo pipefail
sc=$(cd "$(dirname "$0")" && pwd)
case "${1:-}" in
    '') [[ $# == 0 ]] ;;
    --device) [[ $# == 2 && ! -e $2 ]] || { echo 'require a fresh output directory' >&2; exit 2; } ;;
    *) echo 'usage: bash replay.sh [--device OUT]' >&2; exit 2 ;;
esac
src=$(realpath "${LIBSSC_SRC:?PR source tree}")
build=$(realpath "${LIBSSC_BUILD:?Meson cross build}")
root=$(realpath "${QEMU_SYSROOT:?Debian arm64 sysroot}")
lib=$root/usr/lib/aarch64-linux-gnu
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export LC_ALL=C.UTF-8
cc=(aarch64-linux-gnu-gcc -O2 -Wall -Wextra -Werror -I"$src/src" -I"$build/data"
    -I"$root/usr/include/glib-2.0" -I"$lib/glib-2.0/include" -I"$root/usr/include/libqmi-glib"
    -I"$root/usr/include/libqrtr-glib" -I"$root/usr/include/libmbim-glib" -I"$root/usr/include"
    "-Wl,-rpath-link,$lib")
libs=("$lib"/lib{qmi-glib,glib-2.0,gobject-2.0,gio-2.0}.so)
"${cc[@]}" "$sc/close-probe.c" "$build/src/libssc.so.2" "${libs[@]}" -o "$work/close-probe"
for n in 1 2 3; do
    echo "run $n"
    python3 -B "$sc/mock-close.py" "$build" "$root" "$work/close-probe"
done
# Preserve the order used by the tablet probe regardless of host LC_COLLATE.
obj=$build/src/libssc.so.2.p
"${cc[@]}" -Wl,--wrap=qmi_client_ssc_control_finish "$sc/device-probe.c" \
    "$obj"/libssc-{client,common,sensor-accelerometer,sensor,sensor-compass,sensor-gyroscope,sensor-light,sensor-magnetometer,sensor-proximity}.c.o \
    "$obj"/meson-generated_*.o "$lib"/lib{qmi-glib,qrtr-glib,protobuf-c,glib-2.0,gobject-2.0,gio-2.0}.so \
    -lm -o "$work/ssc143-observe"
sha256sum "$work/ssc143-observe"
python3 -B "$sc/mock-close.py" "$build" "$root" "$work/ssc143-observe"
if [[ ${1:-} == --device ]]; then
    "$sc/../../../device/scripts/device-lock.sh" bash "$sc/run-locked.sh" "$work/ssc143-observe" "$2"
    python3 -B "$sc/verify-device.py" "$2" > "$2/wire.tsv"
fi
