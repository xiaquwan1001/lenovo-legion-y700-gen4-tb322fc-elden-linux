#!/usr/bin/env bash
# Usage: sync-wait-ab.sh LOCAL_LIBSSC_GIT [UNPACKED_DEV_USR_INCLUDE]
# Extract only two files from a pinned main commit. No changes to the checkout.
set -euo pipefail
repo=$(realpath "${1:?pass a libssc git checkout}")
inc=${2:-/usr/include}
root=$(cd "$(dirname "$0")/../../.." && pwd)
patchfile=$root/kernel/sensors/patches/libssc-20261221/0003-common-block-in-main-context-while-waiting.patch
probe=$root/sensors-userspace/scripts/libssc2-deb-20261228/sync-wait-probe.c
pin=61d3f4676e2bc88f2b1465bba8c411abd96d6764
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/A"
git -C "$repo" archive "$pin" src/libssc-common{.c,-private.h} | tar -xf - -C "$work/A"
cp -a "$work/A" "$work/B"
patch --batch --fuzz=0 -d "$work/B" -p1 < "$patchfile"
flags=$(pkg-config --cflags --libs gio-2.0)
read -ra gio <<< "$flags"
echo "source=$pin host=$(uname -m) gio=$(pkg-config --modversion gio-2.0) delay_ms=250"
sha256sum "$patchfile" "$probe"
for name in A B; do
    src=$work/$name/src
    cc -O2 -Wall -Wextra -Wno-unused-parameter -I"$src" -I"$inc/libqmi-glib" -I"$inc/libqrtr-glib" \
        -I"$inc/libmbim-glib" "$probe" "$src/libssc-common.c" "${gio[@]}" -o "$work/run$name"
    echo "$name common_sha256=$(sha256sum < "$src/libssc-common.c" | cut -d' ' -f1)"
done
for name in A B B A; do
    printf 'arm=%s ' "$name"
    timeout 4 "$work/run$name"
done
