#!/bin/bash
# build-arm64-deb.sh — cross-build patched iio-sensor-proxy 3.9 (3.9-4elden) for
#                      Debian trixie arm64 and assemble a dpkg-installable .deb.
# Host-side only, no root, no chroot.
#
# Usage: bash build-arm64-deb.sh [work-dir]      (default /tmp/iio-patch-20261128-v2)
#   env overrides:
#     SRC_TREE  pristine 3.9 git checkout (default /tmp/ssc-prep/iio-sensor-proxy)
#     BASE_DIR  dir holding the historical 0001..0003 patches (default ../iio-sensor-proxy-20261128)
#     SYSROOT   trixie arm64 sysroot (default $HOME/elden-cache/sysroot/trixie/root)
#     DEB_DIR   dir with the arm64 debs overlaid into the merged sysroot; missing
#               ones are downloaded from deb.debian.org (default $WORK/debs)
#     JOBS      default 8
#
# Patch order: BASE_DIR/0001..0003 (3.9-3elden) then this dir's
# 0001-ssc-guard-null-error-message.patch and 0002-main-claim-during-driver-open.patch.
#
# Sysroot: the in-repo/cached trixie sysroot has glib/gio but no gudev/polkit/
# libssc development files (trixie main has no libssc2 either; Debian pool does).
# A symlink farm of SYSROOT is created in the work dir, the needed arm64 debs
# (see DEBS below) are extracted on top of it, and libssc.pc is rewritten to
# drop its qmi-glib -> mbim-glib Requires chain (not needed to link the proxy).
# -Wl,--allow-shlib-undefined is kept: libssc.so.2's own NEEDED libraries
# (libqmi-glib.so.5, libmbim-glib.so.4, libprotobuf-c.so.1, libqrtr-glib.so.0)
# resolve on the device at run time.
set -euo pipefail

SELF="$(cd "$(dirname "$0")" && pwd)"
WORK="${1:-/tmp/iio-patch-20261128-v2}"
SRC_TREE="${SRC_TREE:-/tmp/ssc-prep/iio-sensor-proxy}"
BASE_DIR="${BASE_DIR:-$SELF/../iio-sensor-proxy-20261128}"
SYSROOT="${SYSROOT:-$HOME/elden-cache/sysroot/trixie/root}"
DEB_DIR="${DEB_DIR:-$WORK/debs}"
JOBS="${JOBS:-8}"
VERSION="3.9-4elden"
TAG="3.9"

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

[ -d "$SRC_TREE/.git" ] || { echo "!! no git checkout at $SRC_TREE (clone tag $TAG first)" >&2; exit 1; }
[ -d "$SYSROOT/usr/lib/aarch64-linux-gnu" ] || { echo "!! bad SYSROOT: $SYSROOT" >&2; exit 1; }
[ -d "$BASE_DIR" ] || { echo "!! bad BASE_DIR: $BASE_DIR" >&2; exit 1; }

mkdir -p "$WORK" "$DEB_DIR"
cd "$WORK"

echo "=== 1/6 source: $SRC_TREE @ tag $TAG + patches"
rm -rf src
mkdir src
git -C "$SRC_TREE" archive --format=tar "$TAG" | tar -x -C src
[ -f src/meson.build ] || { echo "!! source extraction failed" >&2; exit 1; }
for p in "$BASE_DIR"/0001-*.patch "$BASE_DIR"/0002-*.patch "$BASE_DIR"/0003-*.patch \
         "$SELF"/0001-ssc-guard-null-error-message.patch \
         "$SELF"/0002-main-claim-during-driver-open.patch; do
	echo "  apply $(basename "$p")"
	patch -p1 -d src -s <"$p"
done

echo "=== 2/6 merged sysroot (symlink farm of $SYSROOT + arm64 debs)"
for d in "${DEBS[@]}"; do
	n="$(basename "$d")"
	[ -f "$DEB_DIR/$n" ] || timeout 60 curl -sS -o "$DEB_DIR/$n" "https://deb.debian.org/debian/pool/main/$d"
done
rm -rf sysroot
mkdir sysroot
cp -as "$SYSROOT/." sysroot/
for d in "${DEBS[@]}"; do dpkg-deb -x "$DEB_DIR/$(basename "$d")" sysroot; done
# libssc.pc pulled in qmi-glib -> mbim-glib; the proxy only needs the ssc symbols.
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
# meson resolves the polkit policydir through the sysroot; keep the packaged path canonical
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
 NULL-safe error->message logging in the SSC drivers, and Claim() handling
 while a driver is still opening.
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
mkdir -p artifacts
dpkg-deb --root-owner-group -b "$D" "artifacts/iio-sensor-proxy_${VERSION}_arm64.deb" >/dev/null

echo "=== 6/6 ABI + artifact check"
B="$WORK/build/src/iio-sensor-proxy"
timeout -k 3 20 file "$B"
echo "-- max GLIBC symbol version:"; timeout -k 3 20 aarch64-linux-gnu-objdump -T "$B" \
	| grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -3
echo "-- NEEDED:"; timeout -k 3 20 aarch64-linux-gnu-objdump -p "$B" | grep NEEDED
echo "-- artifact:"; sha256sum "artifacts/iio-sensor-proxy_${VERSION}_arm64.deb"
echo "-- content:"; dpkg-deb -c "artifacts/iio-sensor-proxy_${VERSION}_arm64.deb" | awk '{print $6}'
