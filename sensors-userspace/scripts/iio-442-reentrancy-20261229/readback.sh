#!/bin/sh
# readback.sh — read-only state readback (package, binary, process, unit, props,
# 5 s CPU sample, journal assertion counts, coredump count, boot_id). ON THE DEVICE.
set -u
BIN=/usr/libexec/iio-sensor-proxy
echo "== date/boot"
date -Is; uptime
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
echo "== package"
dpkg-query -W -f='${Package} ${Version}\n' iio-sensor-proxy libssc2
dpkg -V iio-sensor-proxy; echo "dpkg_V_rc=$?"
echo "apt_hold=$(apt-mark showhold | tr '\n' ' ')"
echo "== binary"
sha256sum "$BIN" /usr/bin/monitor-sensor
echo "== unit"
systemctl is-active iio-sensor-proxy
systemctl show iio-sensor-proxy -p MainPID -p NRestarts -p SubState -p ActiveState
p=$(systemctl show iio-sensor-proxy -p MainPID --value)
if [ -n "$p" ] && [ "$p" != 0 ] && [ -r "/proc/$p/exe" ]; then
	echo "proc_exe=$(readlink -f "/proc/$p/exe")"
	echo "proc_exe_sha=$(sha256sum "/proc/$p/exe" | cut -d' ' -f1)"
	ticks0=$(awk '{print $14+$15}' "/proc/$p/stat" 2>/dev/null)
	sleep 5
	ticks5=$(awk '{print $14+$15}' "/proc/$p/stat" 2>/dev/null)
	echo "cpu_ticks_5s: before=$ticks0 after=$ticks5 delta=$(( ${ticks5:-0} - ${ticks0:-0} ))"
fi
echo "== props"
busctl --system call net.hadess.SensorProxy /net/hadess/SensorProxy org.freedesktop.DBus.Properties GetAll s net.hadess.SensorProxy 2>&1
echo "== journal assertions since boot (all units, iio only)"
journalctl -u iio-sensor-proxy -b --no-pager 2>&1 | grep -cE "assertion|rarray|sensor_device" || true
journalctl -u iio-sensor-proxy -b --no-pager 2>&1 | grep -E "assertion|rarray|sensor_device" || true
echo "== coredumps for iio-sensor-proxy (all boots)"
ls -l /var/lib/systemd/coredump/ 2>/dev/null | grep iio-sensor-pro || echo "none"
echo "== journal claim/release counters since boot (debug logging windows only)"
journalctl -u iio-sensor-proxy -b --no-pager 2>&1 | grep -c "Handling driver refcounting method" || true
journalctl -u iio-sensor-proxy -b --no-pager 2>&1 | grep -c "Enabling sensor" || true
journalctl -u iio-sensor-proxy -b --no-pager 2>&1 | grep -c "Disabling sensor" || true
echo "== env G_MESSAGES_DEBUG in manager"
systemctl show-environment | grep G_MESSAGES_DEBUG || echo "unset"
echo "== failed units"
systemctl --failed --no-pager 2>&1
echo "== screen dpms"
cat /sys/class/drm/*/dpms 2>/dev/null
