#!/bin/sh
# POSIX sh; read-only path-B post-deploy readback on TB322FC.
set -u
BIN=/usr/lib/aarch64-linux-gnu/libssc.so.2
DIST=$BIN.dpkg-dist
sha() { sha256sum "$1" | awk '{print $1}'; }
say() { printf '%s\n' "$*"; }
say "=== readback-pathb $(date -Is) ==="
say "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
say "package=$(dpkg-query -W -f='${Package} ${Version} ${Status}\n' libssc2)"
say "iio_package=$(dpkg-query -W -f='${Package} ${Version} ${Status}\n' iio-sensor-proxy)"
say "active_sha=$(sha "$BIN")"
say "divert_sha=$(sha "$DIST")"
say "active_size=$(stat -c %s "$BIN")"
say "divert_size=$(stat -c %s "$DIST")"
say "active_vs_divert=$(cmp -s "$BIN" "$DIST" && echo IDENTICAL || echo DIFFERENT)"
say "dpkg_V_begin"; dpkg -V libssc2 2>&1; say "dpkg_V_rc=$?"
say "md5sums_begin"
cd / || exit 2
md5file=/var/lib/dpkg/info/libssc2:arm64.md5sums
[ -f "$md5file" ] || md5file=/var/lib/dpkg/info/libssc2.md5sums
md5sum -c "$md5file" 2>&1; say "md5sums_rc=$?"
say "dpkg_audit_begin"; dpkg --audit 2>&1; say "dpkg_audit_rc=$?"
say "rpath_begin"; readelf -d "$BIN" | grep -E 'RPATH|RUNPATH' || say "RPATH_RUNPATH=absent"; say "rpath_end"
say "symbols=$(nm -D --defined-only --with-symbol-versions "$BIN" | wc -l)"
say "iio_ldd=$(ldd /usr/libexec/iio-sensor-proxy 2>&1 | grep libssc || true)"
say "diversion=$(dpkg-divert --list | grep -F "$BIN" || true)"
say "holds=$(apt-mark showhold | tr '\n' ' ')"
say "iio_state=$(systemctl is-active iio-sensor-proxy)"
systemctl show iio-sensor-proxy -p MainPID -p NRestarts -p SubState -p ActiveState
p=$(systemctl show iio-sensor-proxy -p MainPID --value 2>/dev/null || true)
if [ -n "$p" ] && [ "$p" != 0 ] && [ -r "/proc/$p/exe" ]; then
  say "iio_pid=$p"
  say "iio_proc_sha=$(sha /proc/$p/exe)"
  t0=$(awk '{print $14+$15}' "/proc/$p/stat" 2>/dev/null || echo 0)
  sleep 5
  t1=$(awk '{print $14+$15}' "/proc/$p/stat" 2>/dev/null || echo 0)
  say "cpu_ticks_5s_before=$t0 after=$t1 delta=$((t1-t0))"
fi
say "journal_assertions=$(journalctl -u iio-sensor-proxy -b --no-pager 2>&1 | grep -cE 'assertion|rarray|sensor_device' || true)"
say "screen_dpms=$(cat /sys/class/drm/*/dpms 2>/dev/null | tr '\n' ' ')"
say "failed_units=$(systemctl --failed --no-pager --plain 2>&1 | sed '/^0 loaded units listed/d' | wc -l)"
