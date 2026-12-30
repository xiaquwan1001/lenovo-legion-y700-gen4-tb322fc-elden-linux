#!/bin/sh
# POSIX sh; uploaded as one file and run from /tmp on TB322FC only.
set -u
D=/tmp/libssc2-pathb-20261228
B=/root/libssc2-pathb-backup-20261228
BIN=/usr/lib/aarch64-linux-gnu/libssc.so.2
STOCK=$D/libssc2_0.4.4-2.1_arm64.deb
PATHB=$D/libssc2_0.4.4-2.1+0001-0003b_arm64.deb
fail=0
say() { printf '%s\n' "$*"; }
need() { if [ ! -e "$1" ]; then say "MISSING $1"; fail=1; fi; }
say "=== base-and-backup $(date -Is) ==="
say "hostname=$(hostname)"
say "uname=$(uname -a)"
say "arch=$(uname -m)"
say "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
say "root_fstype=$(findmnt -n -T / -o FSTYPE 2>/dev/null || true)"
say "tmp_fstype=$(findmnt -n -T /tmp -o FSTYPE 2>/dev/null || true)"
need "$BIN"; need "$STOCK"; need "$PATHB"
[ "$(uname -m)" = aarch64 ] || fail=1
say "=== package baseline ==="
dpkg-query -W -f='${Package} ${Version} ${Status}\n' libssc2 libssc-dev libssc-bin gir1.2-ssc-2 iio-sensor-proxy 2>&1 || true
say "libssc_so_sha=$(sha256sum "$BIN" 2>/dev/null | awk '{print $1}')"
say "libssc_so_size=$(stat -c '%s' "$BIN" 2>/dev/null || echo missing)"
say "dpkg_V_libssc2_begin"
dpkg -V libssc2 2>&1; say "dpkg_V_libssc2_rc=$?"
say "apt_hold=$(apt-mark showhold 2>/dev/null | tr '\n' ' ')"
say "=== diversion baseline ==="
dpkg-divert --list 2>&1 | grep -F '/usr/lib/aarch64-linux-gnu/libssc.so.2' || say "no_libssc2_diversion"
say "=== dependency baseline ==="
dpkg-query -W -f='${Package} ${Version}\n' libglib2.0-0t64 libprotobuf-c1 libqrtr-glib0 libqmi-glib5 libqmi-proxy 2>&1 || true
say "=== iio baseline ==="
systemctl is-active iio-sensor-proxy 2>&1 || true
systemctl show iio-sensor-proxy -p MainPID -p NRestarts -p SubState -p ActiveState 2>&1 || true
p=$(systemctl show iio-sensor-proxy -p MainPID --value 2>/dev/null || true)
[ -n "$p" ] && [ "$p" != 0 ] && [ -r "/proc/$p/exe" ] && say "iio_proc_sha=$(sha256sum /proc/$p/exe | awk '{print $1}')"
say "=== source deb hashes on device ==="
sha256sum "$STOCK" "$PATHB" 2>&1 || true
dpkg-deb -f "$STOCK" Package Version Architecture 2>&1 || true
dpkg-deb -f "$PATHB" Package Version Architecture 2>&1 || true
if [ "$fail" -ne 0 ]; then say "BASE_GATE=FAIL"; exit 3; fi
if [ -e "$B" ]; then
  say "backup_dir_exists=$B"
  say "BACKUP_GATE=REFUSE_EXISTING_BACKUP"
  exit 4
fi
mkdir -p "$B"
cp -a "$BIN" "$B/libssc.so.2.orig"
cp -a "$STOCK" "$B/libssc2_0.4.4-2.1_arm64.deb"
for f in /var/lib/dpkg/status /var/lib/dpkg/diversions /var/lib/dpkg/info/libssc2*.md5sums; do
  [ -e "$f" ] && cp -a "$f" "$B/$(basename "$f")" || true
done
{
  echo "backup_time=$(date -Is)"
  echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
  echo "source_sha=$(sha256sum "$STOCK" | awk '{print $1}')"
  echo "source_bin_sha=$(sha256sum "$BIN" | awk '{print $1}')"
  echo "source_pkg=$(dpkg-query -W -f='${Package} ${Version}\n' libssc2)"
  echo "hold=$(apt-mark showhold 2>/dev/null | tr '\n' ' ')"
  echo "diversions=$(dpkg-divert --list | grep -F '/usr/lib/aarch64-linux-gnu/libssc.so.2' || true)"
} > "$B/backup-meta.txt"
sha256sum "$B/libssc.so.2.orig" "$B/libssc2_0.4.4-2.1_arm64.deb" > "$B/SHA256SUMS"
say "backup_dir=$B"
say "backup_sha=$(cat "$B/SHA256SUMS")"
say "BACKUP_GATE=PASS"
