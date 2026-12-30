#!/bin/sh
# rollback.sh — rollback drill: reinstall the backed-up distro 3.9-1 .deb and read
# back version/binary sha/dpkg -V/active/pid. Runs ON THE DEVICE (POSIX sh).
# usage: sh rollback.sh
set -u
DEB1=/root/iio-3.9-1-backup-20261228/iio-sensor-proxy_3.9-1_arm64.deb
BIN=/usr/libexec/iio-sensor-proxy
EXPECT_BIN_1=dbe9ee038ce5811417fc4f5c1f302c4961c279da26cafb92fee607572ecc69e6

[ -f "$DEB1" ] || { echo "refuse: backup deb missing: $DEB1"; exit 3; }
sha256sum "$DEB1"
echo "== dpkg -i (rollback to 3.9-1)"
DEBIAN_FRONTEND=noninteractive dpkg -i "$DEB1"; echo "dpkg_i_rc=$?"
apt-mark hold iio-sensor-proxy >/dev/null 2>&1 || true
T0=$(date +%s%N)
timeout 20 systemctl restart iio-sensor-proxy; rrc=$?
T1=$(date +%s%N)
echo "restart_rc=$rrc restart_ms=$(( (T1 - T0) / 1000000 ))"
echo "== rollback readback"
echo "version=$(dpkg-query -W -f='${Version}' iio-sensor-proxy)"
got=$(sha256sum "$BIN" | cut -d' ' -f1)
echo "bin_sha=$got expect=$EXPECT_BIN_1"
[ "$got" = "$EXPECT_BIN_1" ] && echo "bin_sha_match=YES" || echo "bin_sha_match=NO"
dpkg -V iio-sensor-proxy; echo "dpkg_V_rc=$?"
echo "active=$(systemctl is-active iio-sensor-proxy)"
p=$(systemctl show iio-sensor-proxy -p MainPID --value)
echo "pid=$p proc_sha=$(sha256sum "/proc/$p/exe" 2>/dev/null | cut -d' ' -f1)"
systemctl show iio-sensor-proxy -p NRestarts -p SubState
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
