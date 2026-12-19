#!/bin/bash
# t101: Mobian debian 打包路径重编 LTS 7.2.15（deb2 = 7.2.15-2）
# 主机侧 only。上一轮口径 = archive/20261219-reports-old/mobian-lts-mr-prep-20261129.md §3/§5
set -uo pipefail
TREE=/home/xuqianhui/elden-cache/build/mobian-lts-deb2-20261203/pristine-7.2.15
JOBS=${JOBS:-12}
OUTLOG=/tmp/t101log
mkdir -p "$OUTLOG"

# 用户态 debhelper（本机无 sudo，无 debhelper 包）= 上一轮同一手法
export PATH="/tmp/dhlocal/root/usr/bin:$PATH"
export PERL5LIB="/tmp/dhlocal/root/usr/share/perl5${PERL5LIB:+:$PERL5LIB}"

export ARCH=arm64
export CROSS_COMPILE=aarch64-linux-gnu-
export KBUILD_BUILD_USER=elden KBUILD_BUILD_HOST=y700
export DEB_BUILD_PROFILES="cross nocheck"
export DEB_BUILD_OPTIONS="parallel=$JOBS"
export DEB_HOST_ARCH=arm64
export CCACHE_DIR="$HOME/.cache/ccache-elden"

cd "$TREE" || exit 1
echo "=== $(date -Iseconds) START slot-jobs=$JOBS HEAD=$(git rev-parse HEAD) ==="
echo "=== debhelper: $(command -v dh) ==="
dpkg-buildpackage -a arm64 -b -Pcross,nocheck -us -uc -d -j"$JOBS"
rc=$?
echo "=== $(date -Iseconds) dpkg-buildpackage rc=$rc ==="

# 打包段串行补跑（PITFALLS: scripts/Makefile.dtbinst 高并行 mkdir 竞态
#  → scripts/package/builddeb `set -eu` 首步即退 → 出废包；见
#    archive/20261219-reports-old/kbuild-dtbinst-race-20261129.md）。上一轮同法 = parallel=1。
if [ $rc -ne 0 ]; then
  echo "=== dpkg-buildpackage failed rc=$rc; stopping ==="
  exit $rc
fi
rm -f ../linux-image-7.2-sm8750_7.2.15-2_arm64.deb ../linux-headers-7.2-sm8750_7.2.15-2_arm64.deb
fakeroot debian/rules binary-arch DEB_BUILD_OPTIONS=parallel=1
rc2=$?
echo "=== $(date -Iseconds) binary-arch rc=$rc2 ==="
exit $rc2
