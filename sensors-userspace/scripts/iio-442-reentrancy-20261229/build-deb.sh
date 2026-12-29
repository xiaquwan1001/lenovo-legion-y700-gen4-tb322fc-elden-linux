#!/bin/bash
# build-deb.sh — cross-build iio-sensor-proxy 3.9-6elden for Debian trixie arm64.
#
# 3.9-6elden = upstream tag 3.9 + the 5-patch elden stack
#   (kernel/sensors/patches/iio-sensor-proxy-20261128/{0001,0002,0003} +
#    ...-v2/{0001,0002})
#   + candidate #442 patch
#   (sensors-userspace/patches/iio-442-20261229/0001-main-fail-delayed-claims-when-last-client-releases.patch)
#   + re-entrancy guard patch (7th)
#   (sensors-userspace/patches/iio-442-reentrancy-20261229/0001-drivers-defer-reentrant-set-polling.patch).
#
# Host-side only, no root, no chroot.
#
# Usage: bash build-deb.sh [work-dir]     (default /tmp/iio-442-reentrancy-deb-20261229)
#   env overrides:
#     SRC_TREE  pristine upstream 3.9 git checkout (default /tmp/iio-fdo)
#     DEB_DIR   dir with the arm64 debs overlaid into the merged sysroot; missing
#               ones are downloaded from deb.debian.org (default /tmp/b34-fix/debs)
#     SYSROOT   trixie arm64 sysroot (default $HOME/elden-cache/sysroot/trixie/root)
#     JOBS      default 8
#     OUT_DIR   deb output dir (default <repo>/device/out/iio-442-20261229)
set -euo pipefail

SELF="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$SELF/../../.." && pwd)"
WORK="${1:-/tmp/iio-442-reentrancy-deb-20261229}"
SRC_TREE="${SRC_TREE:-/tmp/iio-fdo}"
BASE_DIR="${BASE_DIR:-$ROOT/kernel/sensors/patches/iio-sensor-proxy-20261128}"
V2_DIR="${V2_DIR:-$ROOT/kernel/sensors/patches/iio-sensor-proxy-20261128-v2}"
CANDIDATE="${CANDIDATE:-$ROOT/sensors-userspace/patches/iio-442-20261229/0001-main-fail-delayed-claims-when-last-client-releases.patch}"
REENTRANCY="${REENTRANCY:-$ROOT/sensors-userspace/patches/iio-442-reentrancy-20261229/0001-drivers-defer-reentrant-set-polling.patch}"
SYSROOT="${SYSROOT:-/opt/elden/arm64-trixie}"
DEB_DIR="${DEB_DIR:-/tmp/b34-fix/debs}"
OUT_DIR="${OUT_DIR:-$ROOT/device/out/iio-442-reentrancy-20261229}"
JOBS="${JOBS:-8}"
VERSION="3.9-6elden"
TAG="3.9"
BASE_COMMIT=0085ddf8ecb173a1c5fcf2344aa40e561125354f

DEBS=(
  libg/libgudev/libgudev-1.0-dev_238-6_arm64.deb
  libg/libgudev/libgudev-1.0-0_238-6_arm64.deb
  p/policykit-1/libpolkit-gobject-1-dev_126-2_arm64.deb
  p/policykit-1/libpolkit-gobject-1-0_126-2_arm64.deb
  libq/libqmi/libqmi-glib-dev_1.36.0-1_arm64.deb
  libq/libqmi/libqmi-glib5_1.36.0-1_arm64.deb
  libq/libqrtr-glib/libqrtr-glib-dev_1.2.2-1+b2_arm64.deb
  libq/libqrtr-glib/libqrtr-glib0_1.2.2-1+b2_arm64.deb
  libm/libmbim/libmbim-glib-dev_1.32.0-1_arm64.deb
  libm/libmbim/libmbim-glib4_1.32.0-1_arm64.deb
  p/protobuf-c/libprotobuf-c-dev_1.5.1-1_arm64.deb
  p/protobuf-c/libprotobuf-c1_1.5.1-1_arm64.deb
  libs/libssc/libssc-dev_0.4.4-2.1_arm64.deb
  libs/libssc/libssc2_0.4.4-2.1_arm64.deb
)

[ -d "$SRC_TREE/.git" ] || { echo "!! no git checkout at $SRC_TREE" >&2; exit 1; }
got_commit="$(git -C "$SRC_TREE" rev-parse --verify "refs/tags/${TAG}^{commit}")"
[ "$got_commit" = "$BASE_COMMIT" ] || { echo "!! unexpected tag $TAG: $got_commit" >&2; exit 1; }
[ -d "$SYSROOT/usr/lib/aarch64-linux-gnu/pkgconfig" ] || { echo "!! bad SYSROOT: $SYSROOT" >&2; exit 1; }
[ -f "$CANDIDATE" ] || { echo "!! missing candidate patch: $CANDIDATE" >&2; exit 1; }
[ -f "$REENTRANCY" ] || { echo "!! missing reentrancy patch: $REENTRANCY" >&2; exit 1; }

mkdir -p "$WORK" "$DEB_DIR" "$OUT_DIR"
cd "$WORK"

echo "=== 1/6 source: $SRC_TREE @ tag $TAG ($got_commit)"
rm -rf src
mkdir src
git -C "$SRC_TREE" archive --format=tar "$TAG" | tar -x -C src
[ -f src/meson.build ] || { echo "!! source extraction failed" >&2; exit 1; }
PATCHES=(
  "$BASE_DIR/0001-claim-race-defer-Claim-until-discovery-finished.patch"
  "$BASE_DIR/0002-light-deadband-rate-limit-light-level-reports.patch"
  "$BASE_DIR/0003-light-smoothing-median-ema.patch"
  "$V2_DIR/0001-ssc-guard-null-error-message.patch"
  "$V2_DIR/0002-main-claim-during-driver-open.patch"
  "$CANDIDATE"
  "$REENTRANCY"
)
: > "$WORK/patches.sha256"
EXPECT_SHA=(
  581966cd35eade0c0a0c3c7491ec9bbd53cd8ae92b0a55a5bfd288d24f5fc980
  a8723217ed0c2c182d88468c972780387b33a57d8e0311a52705ad636672fb84
  65a353daf7280667f7c465c9647ebf9e12866b3b2426870c28829f035b213bdc
  2eabcc0a1a5487e40296a63019285f855e7fb01b0e197ef6f0a0b0ecee6a60fa
  8516810a03c673b799dea0a3536debd1cf8bf6bcffc584aa1b26f05457af97c2
  cec41f373de454b46908c1e7873042cbe9ba37023883ff0e52d9b8e99cc51ce4
  9e1322b737d8c76278f93355744df54489a1f38298e69e031123ed197bce14e7
)
for i in "${!PATCHES[@]}"; do
	p="${PATCHES[$i]}"
	got_sha="$(sha256sum "$p" | cut -d' ' -f1)"
	[ "$got_sha" = "${EXPECT_SHA[$i]}" ] || { echo "!! patch sha256 mismatch: $p got=$got_sha expect=${EXPECT_SHA[$i]}" >&2; exit 1; }
	echo "  apply $(basename "$p") [sha256 ok ${got_sha:0:12}]"
	patch -p1 -d src -s <"$p"
	echo "$got_sha  $p" >> "$WORK/patches.sha256"
done
echo "-- patch count: $(wc -l < "$WORK/patches.sha256")"
[ "$(wc -l < "$WORK/patches.sha256")" -eq 7 ] || { echo "!! expected 7 patches" >&2; exit 1; }

echo "=== 2/6 merged sysroot (symlink farm of $SYSROOT + arm64 debs)"
for d in "${DEBS[@]}"; do
	n="$(basename "$d")"
	[ -f "$DEB_DIR/$n" ] || timeout 60 curl -sS -o "$DEB_DIR/$n" "https://deb.debian.org/debian/pool/main/$d"
done
# Minimal overlay: symlink only the toolchain-visible trees of SYSROOT
# (a full `cp -as` trips over unreadable /var,/root dirs in the rootfs).
rm -rf sysroot debs-x
mkdir -p sysroot/usr/include sysroot/usr/lib/aarch64-linux-gnu/pkgconfig debs-x
ln -s usr/lib sysroot/lib
ln -s "$SYSROOT/usr/bin" sysroot/bin
ln -s "$SYSROOT/usr/share" sysroot/usr/share
ln -s "$SYSROOT/etc" sysroot/etc
ln -s aarch64-linux-gnu/ld-linux-aarch64.so.1 sysroot/usr/lib/ld-linux-aarch64.so.1
for e in "$SYSROOT"/usr/include/*; do ln -s "$e" "sysroot/usr/include/$(basename "$e")"; done
for e in "$SYSROOT"/usr/lib/aarch64-linux-gnu/*; do
	b=$(basename "$e"); [ "$b" = pkgconfig ] && continue
	ln -s "$e" "sysroot/usr/lib/aarch64-linux-gnu/$b"
done
for e in "$SYSROOT"/usr/lib/aarch64-linux-gnu/pkgconfig/*; do ln -s "$e" "sysroot/usr/lib/aarch64-linux-gnu/pkgconfig/$(basename "$e")"; done
for d in "${DEBS[@]}"; do dpkg-deb -x "$DEB_DIR/$(basename "$d")" debs-x; done
for e in debs-x/usr/include/*; do
	b=$(basename "$e"); [ -L "sysroot/usr/include/$b" ] && rm "sysroot/usr/include/$b"; cp -a "$e" "sysroot/usr/include/$b"
done
for e in debs-x/usr/lib/aarch64-linux-gnu/*; do
	b=$(basename "$e"); [ "$b" = pkgconfig ] && continue
	[ -L "sysroot/usr/lib/aarch64-linux-gnu/$b" ] && rm "sysroot/usr/lib/aarch64-linux-gnu/$b"; cp -a "$e" "sysroot/usr/lib/aarch64-linux-gnu/$b"
done
for e in debs-x/usr/lib/aarch64-linux-gnu/pkgconfig/*; do
	b=$(basename "$e"); [ -L "sysroot/usr/lib/aarch64-linux-gnu/pkgconfig/$b" ] && rm "sysroot/usr/lib/aarch64-linux-gnu/pkgconfig/$b"; cp -a "$e" "sysroot/usr/lib/aarch64-linux-gnu/pkgconfig/$b"
done
sed -i -e 's|^Requires:.*|Requires: glib-2.0, gobject-2.0, gio-2.0|' \
       -e 's|^Libs: -L${libdir} -lssc|Libs: -L${libdir} -lssc|' \
       sysroot/usr/lib/aarch64-linux-gnu/pkgconfig/libssc.pc

echo "=== 3/6 meson setup (cross)"
cat >"$WORK/cross-aarch64-trixie.ini" <<EOF
[binaries]
c = 'aarch64-linux-gnu-gcc'
cpp = 'aarch64-linux-gnu-g++'
ar = 'aarch64-linux-gnu-ar'
strip = 'aarch64-linux-gnu-strip'
objcopy = 'aarch64-linux-gnu-objcopy'
ld = 'aarch64-linux-gnu-ld'
pkgconfig = 'pkg-config'
exe_wrapper = ''

[host_machine]
system = 'linux'
cpu_family = 'aarch64'
cpu = 'aarch64'
endian = 'little'

[properties]
needs_exe_wrapper = true
sys_root = '$WORK/sysroot'
pkg_config_libdir = '$WORK/sysroot/usr/lib/aarch64-linux-gnu/pkgconfig:$WORK/sysroot/usr/share/pkgconfig'
EOF
rm -rf build
timeout -k 10 300 meson setup build src \
	--cross-file cross-aarch64-trixie.ini \
	--prefix=/usr --libdir=lib/aarch64-linux-gnu --buildtype=release \
	-Dssc-support=enabled -Dtests=false -Dgtk-tests=false \
	-Dudevrulesdir=/usr/lib/udev/rules.d -Dsystemdsystemunitdir=/usr/lib/systemd/system \
	-Dc_link_args="-Wl,--allow-shlib-undefined"

echo "=== 4/6 compile (-j$JOBS)"
timeout -k 10 600 meson compile -C build -j "$JOBS"

echo "=== 5/6 stage + assemble $VERSION deb"
rm -rf stage debbuild
timeout -k 10 300 meson install -C build --destdir "$WORK/stage" >/dev/null
D="debbuild/iio-sensor-proxy"
mkdir -p "$D/DEBIAN" "$D/usr/libexec" "$D/usr/share/polkit-1/actions" "$D/usr/share/lintian/overrides"
cp -a stage/usr/libexec/iio-sensor-proxy "$D/usr/libexec/"
mkdir -p "$D/usr/bin" "$D/usr/share/dbus-1/system.d" "$D/usr/lib/udev/rules.d" "$D/usr/lib/systemd/system"
cp -a stage/usr/bin/monitor-sensor "$D/usr/bin/"
cp -a stage/usr/share/dbus-1/system.d/net.hadess.SensorProxy.conf "$D/usr/share/dbus-1/system.d/"
cp -a stage/usr/lib/udev/rules.d/80-iio-sensor-proxy.rules "$D/usr/lib/udev/rules.d/"
cp -a stage/usr/lib/systemd/system/iio-sensor-proxy.service "$D/usr/lib/systemd/system/"
cp -a "$(find stage -name net.hadess.SensorProxy.policy | head -1)" \
      "$D/usr/share/polkit-1/actions/"
printf '%s\n' 'iio-sensor-proxy: binary-without-manpage usr/bin/monitor-sensor' \
	> "$D/usr/share/lintian/overrides/iio-sensor-proxy"
cat >"$D/DEBIAN/control" <<EOF
Package: iio-sensor-proxy
Version: $VERSION
Architecture: arm64
Maintainer: y700-elden local build <nobody@localhost>
Installed-Size: $(du -sk "$D/usr" | cut -f1)
Depends: libc6 (>= 2.38), libglib2.0-0t64 (>= 2.68.0), libgudev-1.0-0 (>= 234), libpolkit-gobject-1-0 (>= 0.99), libssc2 (>= 0.4.2)
Section: utils
Priority: optional
Homepage: https://gitlab.freedesktop.org/hadess/iio-sensor-proxy
Description: IIO sensors to D-Bus proxy (local cross build, elden patches)
 Upstream 3.9 plus local patches: Claim() deferral until sensor discovery
 finished, rate limiting of LightLevel reports, median+EMA smoothing,
 NULL-safe error->message logging in the SSC drivers, Claim() handling
 while a driver is still opening, failing pending Claim() invocations
 when the last client releases before the first reading (#442), and
 deferring re-entrant driver set_polling() requests (SSC sync re-entrancy).
 Built for Debian trixie arm64 from tag $TAG.
EOF
cat >"$D/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if command -v udevadm >/dev/null; then udevadm control --reload || true; fi
if command -v systemctl >/dev/null && [ -d /run/systemd/system ]; then systemctl daemon-reload || true; fi
exit 0
EOF
chmod 0755 "$D/DEBIAN/postinst"
# The cross sysroot leaks its absolute pkg-config libdir into RUNPATH; strip it
# so the device resolves libssc/libgudev/libpolkit from /usr/lib (same as the
# 3.9-4elden deb payload, which shows an equal-length XXXX .dynstr remnant).
for b in "$D/usr/libexec/iio-sensor-proxy" "$D/usr/bin/monitor-sensor"; do
	patchelf --remove-rpath "$b"
done
DEB="$OUT_DIR/iio-sensor-proxy_${VERSION}_arm64.deb"
dpkg-deb --root-owner-group -b "$D" "$DEB" >/dev/null

echo "=== 6/6 ABI + artifact check"
B="$WORK/build/src/iio-sensor-proxy"
timeout -k 3 20 file "$B"
echo "-- max GLIBC symbol version:"; timeout -k 3 20 aarch64-linux-gnu-objdump -T "$B" \
	| grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -3
echo "-- NEEDED:"; timeout -k 3 20 aarch64-linux-gnu-objdump -p "$B" | grep NEEDED
echo "-- RUNPATH/RPATH (expect none):"; aarch64-linux-gnu-objdump -p "$D/usr/libexec/iio-sensor-proxy" | grep -E 'RUNPATH|RPATH' || echo none
echo "-- artifact: $DEB"
sha256sum "$DEB"
echo "-- payload sha256:"; sha256sum "$D/usr/libexec/iio-sensor-proxy"
echo "-- content:"; dpkg-deb -c "$DEB" | awk '{print $6}'
echo "-- patches (7):"; cat "$WORK/patches.sha256"
echo "-- deb sha256: $(sha256sum "$DEB" | cut -d' ' -f1)"
echo "-- payload sha256: $(sha256sum "$D/usr/libexec/iio-sensor-proxy" | cut -d' ' -f1)"
