#!/bin/sh
# backup.sh — snapshot the currently installed iio-sensor-proxy for rollback.
# Runs ON THE DEVICE (elden), POSIX sh. Read-only wrt the running system.
# usage: sh backup.sh <backup-dir>
set -u
BK=${1:-/root/iio-442-backup-20261229}
BIN=/usr/libexec/iio-sensor-proxy
mkdir -p "$BK" || exit 3

cp -a "$BIN" "$BK/iio-sensor-proxy.bin"
cp -a /usr/bin/monitor-sensor "$BK/monitor-sensor.bin"
for f in /var/lib/dpkg/info/iio-sensor-proxy.list \
         /var/lib/dpkg/info/iio-sensor-proxy.md5sums \
         /var/lib/dpkg/info/iio-sensor-proxy.postinst \
         /var/lib/dpkg/info/iio-sensor-proxy.conffiles; do
	[ -f "$f" ] && cp -a "$f" "$BK/"
done
for f in /usr/lib/systemd/system/iio-sensor-proxy.service \
         /usr/lib/udev/rules.d/80-iio-sensor-proxy.rules \
         /usr/share/dbus-1/system.d/net.hadess.SensorProxy.conf \
         /usr/share/polkit-1/actions/net.hadess.SensorProxy.policy; do
	[ -f "$f" ] && cp -a "$f" "$BK/"
done

{
	echo "date=$(date -Is)"
	echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
	dpkg-query -W -f='${Package} ${Version} ${Architecture}\n' iio-sensor-proxy
	dpkg -V iio-sensor-proxy; echo "dpkg_V_rc=$?"
	systemctl is-active iio-sensor-proxy
	systemctl show iio-sensor-proxy -p MainPID -p NRestarts
	echo "apt_hold=$(apt-mark showhold | tr '\n' ' ')"
	sha256sum "$BIN" /usr/bin/monitor-sensor
} > "$BK/state.txt"
ls -l "$BK"
echo "backup_ok=$BK"
