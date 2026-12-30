#!/bin/sh
# POSIX sh; no system path writes. Validates Path B deb before deployment.
set -u
D=/tmp/libssc2-pathb-20261228
DEB=$D/libssc2_0.4.4-2.1+0001-0003b_arm64.deb
EXPECT=e5f6f791ccf7a524617124a00f725a4dd56d221817cd9bac6670799113398b63
EXPECT_SO=2a010d56810131c64fc61cba5f0760cb368b42f5d0dc7f6caa84dc962839e8d0
fail=0
sha() { sha256sum "$1" | awk '{print $1}'; }
say() { printf '%s\n' "$*"; }
say "=== preflight-pathb $(date -Is) ==="
[ -f "$DEB" ] || { say "FAIL missing_deb"; exit 3; }
got=$(sha "$DEB"); say "deb_sha=$got"; [ "$got" = "$EXPECT" ] || { say "FAIL deb_sha"; exit 3; }
[ "$(dpkg-deb -f "$DEB" Package)" = libssc2 ] || { say "FAIL package"; exit 3; }
[ "$(dpkg-deb -f "$DEB" Architecture)" = arm64 ] || { say "FAIL arch"; exit 3; }
[ "$(dpkg-deb -f "$DEB" Version)" = 0.4.4-2.1+0001-0003b ] || { say "FAIL version"; exit 3; }
P=$D/preflight-standalone
rm -rf "$P"; mkdir -p "$P/root" "$P/control"
dpkg-deb -x "$DEB" "$P/root"; dpkg-deb -e "$DEB" "$P/control"
(cd "$P/root" && md5sum -c "$P/control/md5sums")
rc=$?; say "preflight_md5sums_rc=$rc"; [ "$rc" -eq 0 ] || { say "PREFLIGHT_GATE=FAIL"; exit 1; }
so=$(sha "$P/root/usr/lib/aarch64-linux-gnu/libssc.so.2"); say "payload_so_sha=$so"; [ "$so" = "$EXPECT_SO" ] || { say "PREFLIGHT_GATE=FAIL"; exit 1; }
if readelf -d "$P/root/usr/lib/aarch64-linux-gnu/libssc.so.2" | grep -E 'RPATH|RUNPATH'; then say "FAIL rpath"; exit 1; else say "RPATH_RUNPATH=absent"; fi
say "PREFLIGHT_GATE=PASS"
rm -rf "$P"
