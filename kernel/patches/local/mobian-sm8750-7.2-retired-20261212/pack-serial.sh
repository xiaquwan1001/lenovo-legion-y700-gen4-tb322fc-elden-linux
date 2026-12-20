#!/bin/bash
set -uo pipefail
TREE=/home/xuqianhui/elden-cache/build/mobian-lts-deb2-20261203/pristine-7.2.15
export PATH="/tmp/dhlocal/root/usr/bin:$PATH"
export PERL5LIB="/tmp/dhlocal/root/usr/share/perl5${PERL5LIB:+:$PERL5LIB}"
export ARCH=arm64
export DEB_HOST_GNU_TYPE=aarch64-linux-gnu
export CROSS_COMPILE=aarch64-linux-gnu-
export CC=aarch64-linux-gnu-gcc CXX=aarch64-linux-gnu-g++ LD=aarch64-linux-gnu-ld
export OBJCOPY=aarch64-linux-gnu-objcopy OBJDUMP=aarch64-linux-gnu-objdump NM=aarch64-linux-gnu-nm AR=aarch64-linux-gnu-ar
export STRIP=aarch64-linux-gnu-strip READELF=aarch64-linux-gnu-readelf HOSTCC=gcc
export KBUILD_BUILD_USER=elden KBUILD_BUILD_HOST=y700
export DEB_BUILD_PROFILES="cross nocheck" DEB_HOST_ARCH=arm64
export CCACHE_DIR="$HOME/.cache/ccache-elden"
cd "$TREE" || exit 1
rm -f ../linux-image-7.2-sm8750_7.2.15-2_arm64.deb ../linux-headers-7.2-sm8750_7.2.15-2_arm64.deb
echo "=== $(date -Iseconds) PACK START (serial: dtbinst race, see archive/20261219-reports-old/kbuild-dtbinst-race-20261129.md) ==="
fakeroot debian/rules binary-arch DEB_BUILD_OPTIONS=parallel=1
rc=$?
echo "=== $(date -Iseconds) PACK rc=$rc ==="
exit $rc
