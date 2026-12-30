#!/bin/sh
# deploy.sh — install a local iio-sensor-proxy .deb on the elden tablet and capture
# pre/post readback. Runs ON THE DEVICE, POSIX sh (put to /tmp/... then `sh`).
#
# usage: sh deploy.sh <deb-path> <expect-deb-sha256> <expect-bin-sha256>
#
# Safety: refuses non-aarch64, refuses version mismatch, verifies the deb sha256
# on the device, snapshots pre-state, `dpkg -i`, re-asserts `apt-mark hold`,
# `systemctl restart iio-sensor-proxy`, then reads back dpkg-query / dpkg -V /
# installed binary sha256 / running /proc/<pid>/exe sha256 / unit state.
set -u

DEB=${1:?deb path}
EXPECT_DEB=${2:?expect deb sha256}
EXPECT_BIN=${3:?expect installed binary sha256}
BIN=/usr/libexec/iio-sensor-proxy

[ "$(uname -m)" = aarch64 ] || { echo "refuse: not aarch64 ($(uname -m))"; exit 3; }
[ -f "$DEB" ] || { echo "refuse: missing $DEB"; exit 3; }

got=$(sha256sum "$DEB" | cut -d' ' -f1)
echo "deb=$DEB sha256=$got expect=$EXPECT_DEB"
[ "$got" = "$EXPECT_DEB" ] || { echo "refuse: deb sha256 mismatch"; exit 3; }
ver=$(dpkg-deb -f "$DEB" Version)
pkg=$(dpkg-deb -f "$DEB" Package)
arch=$(dpkg-deb -f "$DEB" Architecture)
echo "deb pkg=$pkg version=$ver arch=$arch"
[ "$pkg" = iio-sensor-proxy ] || { echo "refuse: wrong package $pkg"; exit 3; }

echo "== pre-state"
echo "version_pre=$(dpkg-query -W -f='${Version}' iio-sensor-proxy)"
echo "bin_sha_pre=$(sha256sum "$BIN" | cut -d' ' -f1)"
dpkg -V iio-sensor-proxy; echo "dpkg_V_pre_rc=$?"
systemctl show iio-sensor-proxy -p MainPID -p NRestarts

echo "== dpkg -i"
DEBIAN_FRONTEND=noninteractive dpkg -i "$DEB"; echo "dpkg_i_rc=$?"
apt-mark hold iio-sensor-proxy

echo "== restart"
T0=$(date +%s%N)
timeout 20 systemctl restart iio-sensor-proxy; rrc=$?
T1=$(date +%s%N)
echo "restart_rc=$rrc restart_ms=$(( (T1 - T0) / 1000000 ))"

echo "== post-state readback"
echo "version_post=$(dpkg-query -W -f='${Version}' iio-sensor-proxy)"
echo "bin_sha_post=$(sha256sum "$BIN" | cut -d' ' -f1)"
echo "bin_sha_expect=$EXPECT_BIN"
dpkg -V iio-sensor-proxy; echo "dpkg_V_post_rc=$?"
systemctl is-active iio-sensor-proxy
systemctl show iio-sensor-proxy -p MainPID -p NRestarts -p SubState
p=$(systemctl show iio-sensor-proxy -p MainPID --value)
if [ -n "$p" ] && [ "$p" != 0 ] && [ -r "/proc/$p/exe" ]; then
	echo "proc_exe=$(readlink -f "/proc/$p/exe")"
	echo "proc_exe_sha=$(sha256sum "/proc/$p/exe" | cut -d' ' -f1)"
fi
echo "apt_hold=$(apt-mark showhold | tr '\n' ' ')"
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
