#!/bin/sh
# POSIX sh; uploaded as one file and run from /tmp on TB322FC only.
# Install Path B first, then divert the package-owned path and keep an identical
# active copy at the original path. The diversion target remains the package's
# recorded file so dpkg -V is meaningful; the stock rollback deb is in backup.
set -u
D=/tmp/libssc2-pathb-20261228
B=/root/libssc2-pathb-backup-20261228
DEB=$D/libssc2_0.4.4-2.1+0001-0003b_arm64.deb
BIN=/usr/lib/aarch64-linux-gnu/libssc.so.2
DIST=$BIN.dpkg-dist
PKG=elden-libssc2-pathb
EXPECT_DEB=e5f6f791ccf7a524617124a00f725a4dd56d221817cd9bac6670799113398b63
EXPECT_SO=2a010d56810131c64fc61cba5f0760cb368b42f5d0dc7f6caa84dc962839e8d0
EXPECT_OLD_SO=c45bc140ff26598c7ce315cad81cec8fe711dc02d70dc7788abc009a9ec88ac9
fail=0
say() { printf '%s\n' "$*"; }
check_eq() { if [ "$1" = "$2" ]; then say "PASS $3"; else say "FAIL $3 got=$1 expect=$2"; fail=1; fi; }
sha() { sha256sum "$1" | awk '{print $1}'; }
say "=== deploy-pathb $(date -Is) ==="
say "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
[ "$(uname -m)" = aarch64 ] || { say "FAIL wrong_arch=$(uname -m)"; exit 3; }
[ -f "$DEB" ] || { say "FAIL missing_deb=$DEB"; exit 3; }
[ -d "$B" ] || { say "FAIL missing_backup=$B"; exit 3; }
check_eq "$(sha "$DEB")" "$EXPECT_DEB" deb_sha
check_eq "$(dpkg-deb -f "$DEB" Package)" libssc2 deb_package
check_eq "$(dpkg-deb -f "$DEB" Architecture)" arm64 deb_arch
check_eq "$(dpkg-deb -f "$DEB" Version)" 0.4.4-2.1+0001-0003b deb_version
# Fail closed before any system path write: verify the payload against its own
# control md5sums from / (not the current shell directory).
PRE=$D/preflight
rm -rf "$PRE"
mkdir -p "$PRE/root" "$PRE/control"
dpkg-deb -x "$DEB" "$PRE/root"
dpkg-deb -e "$DEB" "$PRE/control"
(cd "$PRE/root" && md5sum -c "$PRE/control/md5sums")
pre_md5rc=$?
say "preflight_md5sums_rc=$pre_md5rc"
[ "$pre_md5rc" -eq 0 ] || { say "FAIL preflight_package_md5sums"; exit 5; }
check_eq "$(sha "$PRE/root/usr/lib/aarch64-linux-gnu/libssc.so.2")" "$EXPECT_SO" preflight_so_sha
rm -rf "$PRE"
if [ "$fail" -ne 0 ]; then say "PRE_WRITE_GATE=FAIL"; exit 1; fi
if dpkg-divert --list | grep -Fq "diversion of $BIN"; then
  say "FAIL preexisting_libssc2_diversion"
  exit 4
fi
[ ! -e "$DIST" ] || { say "FAIL preexisting_diversion_target=$DIST"; exit 4; }
say "== establish diversion before package write"
dpkg-divert --package "$PKG" --add --rename --divert "$DIST" "$BIN"
rc=$?
say "dpkg_divert_rc=$rc"
[ "$rc" -eq 0 ] || exit 5
check_eq "$(sha "$DIST")" "$EXPECT_OLD_SO" diverted_backup_stock_sha
say "== dpkg -i Path B"
DEBIAN_FRONTEND=noninteractive dpkg -i "$DEB"
rc=$?
say "dpkg_i_rc=$rc"
[ "$rc" -eq 0 ] || exit 6
check_eq "$(dpkg-query -W -f='${Version}' libssc2)" 0.4.4-2.1+0001-0003b version_after_dpkg
check_eq "$(sha "$DIST")" "$EXPECT_SO" diverted_payload_sha
cp -a "$DIST" "$BIN.new" && mv -f "$BIN.new" "$BIN"
check_eq "$(sha "$BIN")" "$EXPECT_SO" active_payload_sha
if apt-mark hold libssc2 >/dev/null 2>&1; then
  say "apt_hold_command=PASS"
else
  say "apt_hold_command=FAIL"; fail=1
fi
apt_hold_now=$(apt-mark showhold 2>/dev/null | tr '\n' ' ')
say "apt_hold=$apt_hold_now"
echo "$apt_hold_now" | tr ' ' '\n' | grep -qx libssc2 || { say "FAIL libssc2_not_held"; fail=1; }
dpkg -V libssc2; dpkgv=$?; say "dpkg_V_rc=$dpkgv"
[ "$dpkgv" -eq 0 ] || fail=1
cd / || { say "FAIL cannot_cd_root_for_md5"; fail=1; }
md5file=/var/lib/dpkg/info/libssc2:arm64.md5sums
[ -f "$md5file" ] || md5file=/var/lib/dpkg/info/libssc2.md5sums
if [ "$fail" -eq 0 ]; then
  md5sum -c "$md5file"
  md5rc=$?
  say "md5sums_rc=$md5rc"
  [ "$md5rc" -eq 0 ] || fail=1
else
  say "md5sums_rc=SKIPPED"
fi
if readelf -d "$BIN" | grep -E 'RPATH|RUNPATH'; then say "FAIL pathb_so_has_rpath"; fail=1; else say "RUNPATH_RPATH=absent"; fi
sym=$(nm -D --defined-only --with-symbol-versions "$BIN" | wc -l)
say "nm_defined_symbol_lines=$sym"
[ "$sym" -eq 69 ] || { say "FAIL unexpected_symbol_count"; fail=1; }
lddline=$(ldd /usr/libexec/iio-sensor-proxy 2>&1 | grep libssc || true)
say "ldd_libssc=$lddline"
echo "$lddline" | grep -q 'libssc.so.2 => /usr/lib/aarch64-linux-gnu/libssc.so.2' || { say "FAIL ldd_libssc_resolution"; fail=1; }
say "dpkg_audit_begin"; dpkg --audit 2>&1; auditrc=$?; say "dpkg_audit_rc=$auditrc"; [ "$auditrc" -eq 0 ] || fail=1
if [ "$fail" -ne 0 ]; then say "PRE_RESTART_GATE=FAIL"; exit 1; fi
say "PRE_RESTART_GATE=PASS"
say "== restart iio-sensor-proxy"
T0=$(date +%s%N)
timeout 30 systemctl restart iio-sensor-proxy
rrc=$?
T1=$(date +%s%N)
say "restart_rc=$rrc restart_ms=$(( (T1 - T0) / 1000000 ))"
[ "$rrc" -eq 0 ] || fail=1
say "== post-deploy readback"
say "version=$(dpkg-query -W -f='${Version}' libssc2)"
say "active_sha=$(sha "$BIN")"
say "divert_sha=$(sha "$DIST")"
say "dpkg_V_begin"; dpkg -V libssc2 2>&1; say "dpkg_V_post_rc=$?"
systemctl is-active iio-sensor-proxy; say "iio_active_rc=$?"
systemctl show iio-sensor-proxy -p MainPID -p NRestarts -p SubState -p ActiveState
p=$(systemctl show iio-sensor-proxy -p MainPID --value 2>/dev/null || true)
if [ -n "$p" ] && [ "$p" != 0 ] && [ -r "/proc/$p/exe" ]; then
  say "iio_pid=$p"
  say "iio_proc_sha=$(sha "/proc/$p/exe")"
fi
say "apt_hold=$(apt-mark showhold 2>/dev/null | tr '\n' ' ')"
say "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
if [ "$fail" -ne 0 ]; then say "DEPLOY_GATE=FAIL"; exit 1; fi
say "DEPLOY_GATE=PASS"
