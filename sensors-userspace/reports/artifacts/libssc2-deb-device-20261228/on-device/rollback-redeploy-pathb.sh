#!/bin/sh
# POSIX sh; rollback drill and final Path B redeploy on TB322FC.
set -u
D=/tmp/libssc2-pathb-20261228
B=/root/libssc2-pathb-backup-20261228
NEW=$D/libssc2_0.4.4-2.1+0001-0003b_arm64.deb
OLD=$B/libssc2_0.4.4-2.1_arm64.deb
BIN=/usr/lib/aarch64-linux-gnu/libssc.so.2
DIST=$BIN.dpkg-dist
OLD_SO=c45bc140ff26598c7ce315cad81cec8fe711dc02d70dc7788abc009a9ec88ac9
NEW_SO=2a010d56810131c64fc61cba5f0760cb368b42f5d0dc7f6caa84dc962839e8d0
NEW_DEB=e5f6f791ccf7a524617124a00f725a4dd56d221817cd9bac6670799113398b63
sha() { sha256sum "$1" | awk '{print $1}'; }
say() { printf '%s\n' "$*"; }
check() { if [ "$1" = "$2" ]; then say "PASS $3"; else say "FAIL $3 got=$1 expect=$2"; return 1; fi; }
md5_gate() {
  cd / || return 1
  f=/var/lib/dpkg/info/libssc2:arm64.md5sums
  [ -f "$f" ] || f=/var/lib/dpkg/info/libssc2.md5sums
  md5sum -c "$f"
}
restart_iio() {
  t0=$(date +%s%N)
  timeout 30 systemctl restart iio-sensor-proxy
  r=$?
  t1=$(date +%s%N)
  say "restart_rc=$r restart_ms=$(( (t1-t0)/1000000 ))"
  return "$r"
}
say "=== rollback-redeploy-pathb $(date -Is) ==="
boot=$(cat /proc/sys/kernel/random/boot_id); say "boot_id_before=$boot"
[ -f "$OLD" ] || { say "FAIL missing_old=$OLD"; exit 3; }
[ -f "$NEW" ] || { say "FAIL missing_new=$NEW"; exit 3; }
[ -f "$DIST" ] || { say "FAIL missing_divert_target=$DIST"; exit 3; }
old_deb_sha=$(sha "$OLD"); say "old_deb_sha=$old_deb_sha"
[ "$old_deb_sha" = a05d3fb33323183b847e9264f57485b278fbc42f9854119edfdcd20db1b589d0 ] || { say "FAIL old_deb_sha"; exit 3; }
[ "$(dpkg-divert --list | grep -F "$BIN" | wc -l)" -eq 1 ] || { say "FAIL diversion_count"; exit 3; }
say "== rollback to distro 0.4.4-2.1"
apt-mark unhold libssc2 >/dev/null 2>&1; say "unhold_rc=$?"
DEBIAN_FRONTEND=noninteractive dpkg -i "$OLD"; r=$?; say "rollback_dpkg_i_rc=$r"; [ "$r" -eq 0 ] || exit 4
check "$(dpkg-query -W -f='${Version}' libssc2)" 0.4.4-2.1 rollback_version || exit 4
check "$(sha "$DIST")" "$OLD_SO" rollback_divert_sha || exit 4
cp -a "$DIST" "$BIN.new" && mv -f "$BIN.new" "$BIN"
check "$(sha "$BIN")" "$OLD_SO" rollback_active_sha || exit 4
if dpkg -V libssc2; then say "rollback_dpkg_V_rc=0"; else say "rollback_dpkg_V_rc=$?"; exit 4; fi
if md5_gate; then say "rollback_md5sums_rc=0"; else say "rollback_md5sums_rc=$?"; exit 4; fi
restart_iio || exit 4
if systemctl is-active iio-sensor-proxy; then say "rollback_iio_active_rc=0"; else say "rollback_iio_active_rc=$?"; exit 4; fi
systemctl show iio-sensor-proxy -p MainPID -p NRestarts -p SubState
say "rollback_boot_id=$(cat /proc/sys/kernel/random/boot_id)"
say "ROLLBACK_GATE=PASS"
say "== redeploy Path B final"
DEBIAN_FRONTEND=noninteractive dpkg -i "$NEW"; r=$?; say "redeploy_dpkg_i_rc=$r"; [ "$r" -eq 0 ] || exit 5
check "$(dpkg-query -W -f='${Version}' libssc2)" 0.4.4-2.1+0001-0003b redeploy_version || exit 5
check "$(sha "$DIST")" "$NEW_SO" redeploy_divert_sha || exit 5
cp -a "$DIST" "$BIN.new" && mv -f "$BIN.new" "$BIN"
check "$(sha "$BIN")" "$NEW_SO" redeploy_active_sha || exit 5
apt-mark hold libssc2 >/dev/null 2>&1; r=$?; say "rehold_rc=$r"; [ "$r" -eq 0 ] || exit 5
if dpkg -V libssc2; then say "redeploy_dpkg_V_rc=0"; else say "redeploy_dpkg_V_rc=$?"; exit 5; fi
if md5_gate; then say "redeploy_md5sums_rc=0"; else say "redeploy_md5sums_rc=$?"; exit 5; fi
restart_iio || exit 5
if systemctl is-active iio-sensor-proxy; then say "redeploy_iio_active_rc=0"; else say "redeploy_iio_active_rc=$?"; exit 5; fi
systemctl show iio-sensor-proxy -p MainPID -p NRestarts -p SubState -p ActiveState
p=$(systemctl show iio-sensor-proxy -p MainPID --value 2>/dev/null || true)
[ -n "$p" ] && [ "$p" != 0 ] && [ -r "/proc/$p/exe" ] && say "iio_proc_sha=$(sha /proc/$p/exe)"
say "redeploy_boot_id=$(cat /proc/sys/kernel/random/boot_id)"
check "$(cat /proc/sys/kernel/random/boot_id)" "$boot" boot_id_unchanged || exit 5
say "apt_hold=$(apt-mark showhold | tr '\n' ' ')"
say "FINAL_VERSION=$(dpkg-query -W -f='${Version}' libssc2)"
say "FINAL_SO_SHA=$(sha "$BIN")"
say "REDEPLOY_GATE=PASS"
