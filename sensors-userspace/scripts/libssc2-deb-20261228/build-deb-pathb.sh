#!/bin/bash
# Path B: cross-build libssc 0.4.4-2.1 (Debian source, incl. debian/patches)
# plus elden patches 0001-0003 into arm64 .debs (libssc2 + libssc-dev),
# and run the host QEMU mock suites.
#
# Supersedes the Path A script (build-deb.sh, upstream v0.4.4 tag only, which
# lacked Debian 0.4.4-2's discovery-timeout backport).
#
# Host-only: no device access, no git commit/push, no outbound mail.
# Network: only fetches the Debian source package if it is missing from SRC_DL.
# Output: $OUT_DIR/*.deb (default device/out/libssc2-deb-pathb-20261228, gitignored)
#         $EVIDENCE_DIR/*.txt
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../.." && pwd)

# ---- inputs (override through the environment) ----
SRC_DL=${SRC_DL:-/tmp/libssc-pathb-20261228/src-dl}
SRC_URL=${SRC_URL:-https://deb.debian.org/debian/pool/main/libs/libssc}
DSC=libssc_0.4.4-2.1.dsc
ORIG_TAR=libssc_0.4.4.orig.tar.gz
DEBIAN_TAR=libssc_0.4.4-2.1.debian.tar.xz
ORIG_TAR_SHA=716d6bd6b34d2d753060c6b54c9a87e34fae75b724c763bf9ef487efa3621587
DEBIAN_TAR_SHA=8c1c4623366a25c62e1fbdcef3242504b56751746feaafb48160feb1eca343c8
PATCH_DIR=${PATCH_DIR:-$repo/kernel/sensors/patches/libssc-20261221}
SYSROOT_BASE=${SYSROOT_BASE:-/opt/elden/arm64-trixie}   # full Debian trixie arm64 rootfs
DEB_POOL=${DEB_POOL:-/tmp/b34-fix/debs}                 # arm64 runtime/-dev debs to overlay
REF_DIR=${REF_DIR:-$DEB_POOL}                           # in-machine 0.4.4-2.1 debs
REF_VERSION=${REF_VERSION:-0.4.4-2.1}
QRTR_DEB=${QRTR_DEB:-/tmp/hostqrtr/libqrtr1_1.1-2ubuntu2_amd64.deb}
PROTOC_GEN_C_DIR=${PROTOC_GEN_C_DIR:-/tmp/b34-fix/hostbin/usr/bin}
DEB_VERSION=${DEB_VERSION:-0.4.4-2.1+0001-0003b}
DISABLE_SRC=${DISABLE_SRC:-/tmp/libssc-disable-src}
DISABLE_BUILD=${DISABLE_BUILD:-/tmp/libssc-disable-build}
WORK=${WORK:-/tmp/libssc-pathb-20261228/work}
OUT_DIR=${OUT_DIR:-$repo/device/out/libssc2-deb-pathb-20261228}
EVIDENCE_DIR=${EVIDENCE_DIR:-$OUT_DIR/evidence}

PATCHES=(
	0001-sensor-fix-use-after-free-on-failed-enable-disable.patch
	0002-sensor-propagate-GError-from-open-close-ready.patch
	0003-common-block-in-main-context-while-waiting.patch
)
OVERLAY_DEBS=(
	libqmi-glib5_1.36.0-1_arm64.deb libqmi-glib-dev_1.36.0-1_arm64.deb
	libqrtr-glib0_1.2.2-1+b2_arm64.deb libqrtr-glib-dev_1.2.2-1+b2_arm64.deb
	libprotobuf-c1_1.5.1-1_arm64.deb libprotobuf-c-dev_1.5.1-1_arm64.deb
	libmbim-glib4_1.32.0-1_arm64.deb libmbim-glib-dev_1.32.0-1_arm64.deb
	libgudev-1.0-0_238-6_arm64.deb libgudev-1.0-dev_238-6_arm64.deb
)
TESTS=(tests-general tests-proximity tests-light tests-accelerometer
	tests-compass tests-magnetometer tests-no-service)

SYS=$WORK/sysroot
SO_SHA=$EVIDENCE_DIR/sha256s.txt
mkdir -p "$OUT_DIR" "$EVIDENCE_DIR"
exec > >(tee "$EVIDENCE_DIR/build.log") 2>&1
echo "=== build-deb-pathb.sh $(date -u +%FT%TZ) ==="

rm -rf "$WORK"
mkdir -p "$WORK"

# ---- 1. Debian source package: fetch if missing, verify sha256, unpack ----
mkdir -p "$SRC_DL"
fetch() {
	local f=$1
	if [[ ! -f $SRC_DL/$f ]]; then
		echo "FETCH $SRC_URL/$f @ $(date -u +%FT%TZ)"
		curl -fsSL --retry 3 --max-time 180 -o "$SRC_DL/$f" "$SRC_URL/$f"
	fi
}
fetch "$DSC"; fetch "$ORIG_TAR"; fetch "$DEBIAN_TAR"
echo "$ORIG_TAR_SHA  $SRC_DL/$ORIG_TAR" | sha256sum -c -
echo "$DEBIAN_TAR_SHA  $SRC_DL/$DEBIAN_TAR" | sha256sum -c -
DSC_SHA=$(sha256sum "$SRC_DL/$DSC" | cut -d' ' -f1)
ORIG_SHA=$(sha256sum "$SRC_DL/$ORIG_TAR" | cut -d' ' -f1)
DEBIAN_SHA=$(sha256sum "$SRC_DL/$DEBIAN_TAR" | cut -d' ' -f1)
{
	echo "# Debian source package (path B)"
	echo "dsc: $SRC_URL/$DSC  sha256: $DSC_SHA"
	echo "orig tar: $ORIG_TAR  sha256: $ORIG_SHA  size: $(stat -c%s "$SRC_DL/$ORIG_TAR")"
	echo "debian tar: $DEBIAN_TAR  sha256: $DEBIAN_SHA  size: $(stat -c%s "$SRC_DL/$DEBIAN_TAR")"
	echo "unpack: dpkg-source -x $DSC (applies debian/patches/series)"
	if [[ -f $SRC_DL/fetch.txt ]]; then cat "$SRC_DL/fetch.txt"; fi
	grep -E '^Version:|^Maintainer:' "$SRC_DL/$DSC"
} > "$EVIDENCE_DIR/source-info.txt"
dpkg-source -x "$SRC_DL/$DSC" "$WORK/src-debian" 2>&1 | sed 's/^/dpkg-source: /'
echo "debian/patches applied:"
cat "$WORK/src-debian/debian/patches/series"
echo "debian source patch chain sha256:"
sha256sum "$WORK/src-debian/debian/patches/"*.patch
# control tree = Debian source (with debian/patches, WITHOUT elden 0001-0003)
cp -a "$WORK/src-debian" "$WORK/src"
rm -rf "$WORK/src/.pc"
# remove quilt metadata from control tree copy for a clean diff baseline
rm -rf "$WORK/src-debian/.pc"

# ---- 2. apply the three B34 patches on top of Debian source ----
for p in "${PATCHES[@]}"; do
	(cd "$WORK/src" && patch -p1 --forward --batch < "$PATCH_DIR/$p")
done

# ---- 3. overlay build sysroot ----
mkdir -p "$SYS/usr/include" "$SYS/usr/lib/aarch64-linux-gnu/pkgconfig" "$WORK/debs-x"
ln -s usr/lib "$SYS/lib"
ln -s "$SYSROOT_BASE/usr/bin" "$SYS/bin"
ln -s "$SYSROOT_BASE/usr/share" "$SYS/usr/share"
ln -s "$SYSROOT_BASE/etc" "$SYS/etc"
ln -s aarch64-linux-gnu/ld-linux-aarch64.so.1 "$SYS/usr/lib/ld-linux-aarch64.so.1"
for e in "$SYSROOT_BASE"/usr/include/*; do
	ln -s "$e" "$SYS/usr/include/$(basename "$e")"
done
for e in "$SYSROOT_BASE"/usr/lib/aarch64-linux-gnu/*; do
	b=$(basename "$e"); [[ $b == pkgconfig ]] && continue
	ln -s "$e" "$SYS/usr/lib/aarch64-linux-gnu/$b"
done
for e in "$SYSROOT_BASE"/usr/lib/aarch64-linux-gnu/pkgconfig/*; do
	ln -s "$e" "$SYS/usr/lib/aarch64-linux-gnu/pkgconfig/$(basename "$e")"
done
# introspection is skipped in this cross build (no g-ir-scanner/vapigen); hide the pc
rm -f "$SYS/usr/lib/aarch64-linux-gnu/pkgconfig/gobject-introspection-1.0.pc" \
	"$SYS/usr/lib/aarch64-linux-gnu/pkgconfig/gobject-introspection-no-export-1.0.pc"
for d in "${OVERLAY_DEBS[@]}"; do
	dpkg-deb -x "$DEB_POOL/$d" "$WORK/debs-x"
done
for e in "$WORK/debs-x/usr/include"/*; do
	b=$(basename "$e")
	[[ -L $SYS/usr/include/$b ]] && rm "$SYS/usr/include/$b"
	cp -a "$e" "$SYS/usr/include/$b"
done
for e in "$WORK/debs-x/usr/lib/aarch64-linux-gnu"/*; do
	b=$(basename "$e"); [[ $b == pkgconfig ]] && continue
	[[ -L $SYS/usr/lib/aarch64-linux-gnu/$b ]] && rm "$SYS/usr/lib/aarch64-linux-gnu/$b"
	cp -a "$e" "$SYS/usr/lib/aarch64-linux-gnu/$b"
done
for e in "$WORK/debs-x/usr/lib/aarch64-linux-gnu/pkgconfig"/*; do
	b=$(basename "$e")
	[[ -L $SYS/usr/lib/aarch64-linux-gnu/pkgconfig/$b ]] && rm "$SYS/usr/lib/aarch64-linux-gnu/pkgconfig/$b"
	cp -a "$e" "$SYS/usr/lib/aarch64-linux-gnu/pkgconfig/$b"
done
# host libqrtr for the python mock server (extracted, never installed system-wide)
mkdir -p "$WORK/hostqrtr-x"
dpkg-deb -x "$QRTR_DEB" "$WORK/hostqrtr-x"

cat > "$WORK/cross-aarch64.ini" <<EOF
[binaries]
c = 'aarch64-linux-gnu-gcc'
cpp = 'aarch64-linux-gnu-g++'
ar = 'aarch64-linux-gnu-ar'
strip = 'aarch64-linux-gnu-strip'
objcopy = 'aarch64-linux-gnu-objcopy'
ld = 'aarch64-linux-gnu-ld'
pkgconfig = 'pkg-config'

[host_machine]
system = 'linux'
cpu_family = 'aarch64'
cpu = 'aarch64'
endian = 'little'

[properties]
needs_exe_wrapper = true
sys_root = '$SYS'
pkg_config_libdir = '$SYS/usr/lib/aarch64-linux-gnu/pkgconfig:$SYS/usr/share/pkgconfig'
EOF

# ---- 4. cross build (Debian+0001-0003, and Debian-only control) ----
export PATH="$PROTOC_GEN_C_DIR:$PATH"
export LDFLAGS="-Wl,-z,relro -Wl,-z,now"
for tree in patched debian; do
	srcdir=$WORK/src
	[[ $tree == debian ]] && srcdir=$WORK/src-debian
	export CFLAGS="-O2 -g -fstack-protector-strong -ffile-prefix-map=$srcdir=/build/libssc-0.4.4"
	rm -rf "$WORK/build-$tree"
	meson setup "$WORK/build-$tree" "$srcdir" --cross-file "$WORK/cross-aarch64.ini" \
		--prefix=/usr --libdir=lib/aarch64-linux-gnu --buildtype=plain
	ninja -C "$WORK/build-$tree"
	mkdir -p "$WORK/build-$tree/mocking/ssc_server/qrtr/_build/lib"
	cp "$WORK/hostqrtr-x/usr/lib/x86_64-linux-gnu/libqrtr.so.1" \
		"$WORK/build-$tree/mocking/ssc_server/qrtr/_build/lib/libqrtr.so"
done

# ---- 5. upstream mock tests on the path-B patched build ----
(
	cd "$WORK/build-patched"
	export QEMU_LD_PREFIX=$SYS
	fail=0
	for t in "${TESTS[@]}"; do
		echo "=== $t"
		set +e
		timeout 120 ./mocking/ssc_server/ssc-server "./tests/$t" > "$WORK/test-$t.log" 2>&1
		rc=$?
		set -e
		echo "tests-rc=$t rc=$rc ok=$(grep -c '^ok ' "$WORK/test-$t.log" || true) notok=$(grep -c '^not ok' "$WORK/test-$t.log" || true)"
		grep -E '^(ok|not ok) ' "$WORK/test-$t.log" || true
		[[ $rc -eq 0 ]] || fail=1
	done
	[[ $fail -eq 0 ]]
) > "$EVIDENCE_DIR/upstream-tests.txt" 2>&1
grep -E '^tests-rc=|^ok ' "$EVIDENCE_DIR/upstream-tests.txt"

# ---- 6. disable-response mock replay (14 cases x 3, existing PR #143 build) ----
if [[ -d $DISABLE_SRC && -d $DISABLE_BUILD ]]; then
	(
		cd "$repo/sensors-userspace/patches/libssc-disable-response-20261228"
		LIBSSC_SRC=$DISABLE_SRC LIBSSC_BUILD=$DISABLE_BUILD \
			QEMU_SYSROOT=$SYS REPEATS=3 bash replay.sh
	) > "$EVIDENCE_DIR/mock-disable-replay.txt" 2>&1
	tail -3 "$EVIDENCE_DIR/mock-disable-replay.txt"
else
	echo "SKIPPED: $DISABLE_SRC or $DISABLE_BUILD missing" > "$EVIDENCE_DIR/mock-disable-replay.txt"
fi

# ---- 7. stage + package ----
rm -rf "$WORK/stage"
DESTDIR="$WORK/stage" meson install -C "$WORK/build-patched" > /dev/null
# reference docs/metadata come from the Debian source tree itself
rm -rf "$WORK/ref-x"; mkdir -p "$WORK/ref-x"
dpkg-deb -x "$REF_DIR/libssc2_${REF_VERSION}_arm64.deb" "$WORK/ref-x"
rm -rf "$WORK/ref-ctrl2"; mkdir -p "$WORK/ref-ctrl2"
dpkg-deb -e "$REF_DIR/libssc2_${REF_VERSION}_arm64.deb" "$WORK/ref-ctrl2"

P2=$WORK/pkg-libssc2
PD=$WORK/pkg-libssc-dev
mkdir -p "$P2/DEBIAN" "$P2/usr/lib/aarch64-linux-gnu" "$P2/usr/share/doc/libssc2"
mkdir -p "$PD/DEBIAN" "$PD/usr/include" "$PD/usr/lib/aarch64-linux-gnu/pkgconfig" \
	"$PD/usr/share/doc/libssc-dev"

# Strip the meson-INSTALLED copy, not the build-tree one: the build-tree .so
# carries RUNPATH=/tmp/.../sysroot/usr/lib/aarch64-linux-gnu (cross build rpath),
# which `meson install` sanitizes.  Packaging the build-tree copy leaks a host
# build path into the shipped library (defect found in the Path A package).
aarch64-linux-gnu-strip --strip-unneeded -o "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2" \
	"$WORK/stage/usr/lib/aarch64-linux-gnu/libssc.so.2"
chmod 0644 "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2"
install -m0644 "$WORK/src-debian/debian/copyright" "$P2/usr/share/doc/libssc2/copyright"
gzip -9n -c "$WORK/src-debian/CHANGELOG.md" > "$P2/usr/share/doc/libssc2/changelog.gz"
chmod 0644 "$P2/usr/share/doc/libssc2/changelog.gz"
cat > "$WORK/changelog.Debian" <<EOF
libssc (${DEB_VERSION}) unstable; urgency=medium

  * Local deployment preparation build (path B): Debian 0.4.4-2.1 source
    package (libssc_0.4.4.orig.tar.gz + libssc_0.4.4-2.1.debian.tar.xz,
    retaining debian/patches discovery-timeout backport) plus elden patches
    0001-0003 (UAF logging, GError propagation, may_block=TRUE sync wait).
    Not a Debian upload.

 -- elden local build <elden@localhost>  $(date -u -R -d '2026-12-28 09:00:00 UTC')
EOF
gzip -9n -c "$WORK/changelog.Debian" > "$P2/usr/share/doc/libssc2/changelog.Debian.gz"
chmod 0644 "$P2/usr/share/doc/libssc2/changelog.Debian.gz"
cp -a "$P2/usr/share/doc/libssc2/copyright" "$P2/usr/share/doc/libssc2/changelog.gz" \
	"$P2/usr/share/doc/libssc2/changelog.Debian.gz" "$PD/usr/share/doc/libssc-dev/"

cp -a "$WORK/stage/usr/include/libssc" "$PD/usr/include/"
install -m0644 "$WORK/stage/usr/lib/aarch64-linux-gnu/pkgconfig/libssc.pc" \
	"$PD/usr/lib/aarch64-linux-gnu/pkgconfig/libssc.pc"
ln -s libssc.so.2 "$PD/usr/lib/aarch64-linux-gnu/libssc.so"

installed_size() {
	du -sk --exclude=DEBIAN "$1" | cut -f1
}

cat > "$P2/DEBIAN/control" <<EOF
Package: libssc2
Source: libssc
Version: ${DEB_VERSION}
Architecture: arm64
Maintainer: Guido Günther <agx@sigxcpu.org>
Installed-Size: $(installed_size "$P2")
Depends: libc6 (>= 2.17), libglib2.0-0t64 (>= 2.80.0), libprotobuf-c1 (>= 1.0.1), libqmi-glib5 (>= 1.34.0), libqmi-proxy, libqrtr-glib0 (>= 1.0.0)
Section: libs
Priority: optional
Multi-Arch: same
Homepage: https://codeberg.org/DylanVanAssche/libssc.git
Description: Qualcomm sensor core library - shared library
 libssc is a library to expose the sensors managed by the Qualcomm Sensor Core
 found in many Qualcomm System-on-Chips (SoCs) from 2018 and onwards.
 .
 This package contains the shared library.
EOF
cat > "$PD/DEBIAN/control" <<EOF
Package: libssc-dev
Source: libssc
Version: ${DEB_VERSION}
Architecture: arm64
Maintainer: Guido Günther <agx@sigxcpu.org>
Installed-Size: $(installed_size "$PD")
Depends: gir1.2-ssc-2 (>= ${REF_VERSION}), libglib2.0-dev, libprotobuf-c-dev, libqmi-glib-dev, libssc2 (= ${DEB_VERSION})
Provides: gir1.2-ssc-2-dev (= ${DEB_VERSION})
Section: libdevel
Priority: optional
Multi-Arch: same
Homepage: https://codeberg.org/DylanVanAssche/libssc.git
Description: Qualcomm sensor core library - development headers
 libssc is a library to expose the sensors managed by the Qualcomm Sensor Core
 found in many Qualcomm System-on-Chips (SoCs) from 2018 and onwards.
 .
 This package contains the development headers.
EOF

# Debian-generated control metadata: symbols from debian/libssc2.symbols; shlibs/triggers from ref package
cp "$WORK/src-debian/debian/libssc2.symbols" "$P2/DEBIAN/symbols"
cp "$WORK/ref-ctrl2/shlibs" "$WORK/ref-ctrl2/triggers" "$P2/DEBIAN/"
for t in "$P2" "$PD"; do
	(cd "$t" && find . -path ./DEBIAN -prune -o -type f -print | sed 's|^\./||' \
		| LC_ALL=C sort | xargs -d '\n' md5sum) > "$t/DEBIAN/md5sums"
done

DEB2=$OUT_DIR/libssc2_${DEB_VERSION}_arm64.deb
DEBD=$OUT_DIR/libssc-dev_${DEB_VERSION}_arm64.deb
dpkg-deb --root-owner-group -Zxz -b "$P2" "$DEB2" > /dev/null
dpkg-deb --root-owner-group -Zxz -b "$PD" "$DEBD" > /dev/null

# ---- 8. checks + evidence ----
{
	echo "# source / build (path B: Debian 0.4.4-2.1 source + 0001-0003)"
	echo "debian dsc sha256: $DSC_SHA"
	echo "debian orig tar sha256: $ORIG_SHA"
	echo "debian debian tar sha256: $DEBIAN_SHA"
	echo "debian/patches applied at unpack: $(tr '\n' ' ' < "$WORK/src-debian/debian/patches/series")"
	for p in "${PATCHES[@]}"; do
		echo "elden patch $p sha256: $(sha256sum "$PATCH_DIR/$p" | cut -d' ' -f1)"
	done
	echo "cross gcc: $(aarch64-linux-gnu-gcc --version | head -1)"
	echo "meson: $(meson --version)  ninja: $(ninja --version)"
	echo "CFLAGS: -O2 -g -fstack-protector-strong -ffile-prefix-map=<src>=/build/libssc-0.4.4"
	echo "LDFLAGS: -Wl,-z,relro -Wl,-z,now  (buildtype=plain, prefix=/usr, libdir=lib/aarch64-linux-gnu)"
	echo "sysroot base: $SYSROOT_BASE  overlay debs: ${OVERLAY_DEBS[*]}"
	echo
	echo "# artifacts"
	echo "build src/libssc.so.2 sha256: $(sha256sum "$WORK/build-patched/src/libssc.so.2" | cut -d' ' -f1)"
	echo "staged libssc.so.2 pre-strip sha256: $(sha256sum "$WORK/stage/usr/lib/aarch64-linux-gnu/libssc.so.2" | cut -d' ' -f1)"
	echo "packaged libssc.so.2 sha256: $(sha256sum "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2" | cut -d' ' -f1)  (stripped)"
	echo "debian-only control libssc.so.2 sha256: $(sha256sum "$WORK/build-debian/src/libssc.so.2" | cut -d' ' -f1)"
	echo "libssc2 deb sha256: $(sha256sum "$DEB2" | cut -d' ' -f1)  size: $(stat -c%s "$DEB2")"
	echo "libssc-dev deb sha256: $(sha256sum "$DEBD" | cut -d' ' -f1)  size: $(stat -c%s "$DEBD")"
} > "$SO_SHA"

# deb content vs build artifact (source of truth: acceptance "deb 内 .so sha 与构建产物一致")
rm -rf "$WORK/deb-x"; mkdir -p "$WORK/deb-x/2" "$WORK/deb-x/d"
dpkg-deb -x "$DEB2" "$WORK/deb-x/2"; dpkg-deb -x "$DEBD" "$WORK/deb-x/d"
OBJ=aarch64-linux-gnu-objdump
OURS=$WORK/deb-x/2/usr/lib/aarch64-linux-gnu/libssc.so.2
REF=$WORK/ref-so/usr/lib/aarch64-linux-gnu/libssc.so.2
mkdir -p "$WORK/ref-so"
dpkg-deb -x "$REF_DIR/libssc2_${REF_VERSION}_arm64.deb" "$WORK/ref-so"
{
	echo "# deb payload verification"
	echo "deb libssc.so.2 sha256: $(sha256sum "$OURS" | cut -d' ' -f1)"
	echo "staged libssc.so.2 sha256: $(sha256sum "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2" | cut -d' ' -f1)"
	if cmp -s "$OURS" "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2"; then
		echo "deb .so == packaged artifact: YES"
	else
		echo "deb .so == packaged artifact: NO"; exit 1
	fi
	echo "unstripped build .so vs staged pre-strip: $(cmp -s "$WORK/build-patched/src/libssc.so.2" "$WORK/stage/usr/lib/aarch64-linux-gnu/libssc.so.2" && echo IDENTICAL || echo 'DIFFER (meson install sanitizes build RUNPATH)')"
	echo "build .so RUNPATH:  $(readelf -d "$WORK/build-patched/src/libssc.so.2" | grep -E 'RPATH|RUNPATH' | sed 's/.*Library \\(rpath\|runpath\\): //' || echo none)"
	echo "staged .so RUNPATH: $(readelf -d "$WORK/stage/usr/lib/aarch64-linux-gnu/libssc.so.2" | grep -E 'RPATH|RUNPATH' | sed 's/.*Library \\(rpath\|runpath\\): //' || echo none)"
	echo "packaged .so RUNPATH: $(readelf -d "$OURS" | grep -E 'RPATH|RUNPATH' | sed 's/.*Library \\(rpath\|runpath\\): //' || echo none)"
	if readelf -d "$OURS" | grep -qE 'RPATH|RUNPATH'; then
		echo "FAIL: packaged .so contains RUNPATH/RPATH"; exit 1
	fi
	echo "packaged .so has no RUNPATH/RPATH: YES"
	echo
	echo "# source patch chain check (Debian source + 0001-0003)"
	echo "control (Debian only) strings check:"
	aarch64-linux-gnu-strip --strip-unneeded -o "$WORK/debian-stripped.so" "$WORK/build-debian/src/libssc.so.2"
	echo "  discovery-timeout strings in Debian control (stripped):"
	LC_ALL=C strings -n 8 "$WORK/debian-stripped.so" | grep -E 'discovery_timeout|discovery timed out|hexagonrpcd' | sort -u | sed 's/^/    /'
	echo "  discovery-timeout strings in OURS (path B, stripped):"
	LC_ALL=C strings -n 8 "$OURS" | grep -E 'discovery_timeout|discovery timed out|hexagonrpcd' | sort -u | sed 's/^/    /'
	echo "  discovery-timeout strings in in-machine ${REF_VERSION}:"
	LC_ALL=C strings -n 8 "$REF" | grep -E 'discovery_timeout|discovery timed out|hexagonrpcd' | sort -u | sed 's/^/    /'
	echo
	echo "# dpkg -V equivalent on host (md5sums from DEBIAN/control vs extracted tree)"
	for pkg in 2 d; do
		(cd "$WORK/deb-x/$pkg" && (cd "$WORK/pkg-libssc$( [[ $pkg == 2 ]] && echo 2 || echo -dev )" && cat DEBIAN/md5sums) | md5sum -c -) \
			|| exit 1
	done
	echo "md5sums check: OK (all files match control md5sums)"
	echo
	echo "# deb control"
	dpkg-deb -I "$DEB2"
	dpkg-deb -I "$DEBD"
	echo "# contents"
	dpkg-deb -c "$DEB2"
	dpkg-deb -c "$DEBD"
	echo "# control field set diff vs in-machine ${REF_VERSION} (libssc2)"
	diff <(dpkg-deb -f "$REF_DIR/libssc2_${REF_VERSION}_arm64.deb" | cut -d: -f1 | sort) \
		<(dpkg-deb -f "$DEB2" | cut -d: -f1 | sort) && echo "same field set" || true
	echo
	echo "# delta vs in-machine ${REF_VERSION} .so (reference is stripped, built by Debian)"
	echo "reference .so sha256: $(sha256sum "$REF" | cut -d' ' -f1)"
	echo "ours .so sha256:      $(sha256sum "$OURS" | cut -d' ' -f1)"
	echo "debian-only .so sha256: $(sha256sum "$WORK/debian-stripped.so" | cut -d' ' -f1)"
	echo "bl g_task_return_error: ref=$($OBJ -d "$REF" | grep -c 'bl.*<g_task_return_error@plt>') debian-control=$($OBJ -d "$WORK/debian-stripped.so" | grep -c 'bl.*<g_task_return_error@plt>') ours=$($OBJ -d "$OURS" | grep -c 'bl.*<g_task_return_error@plt>')"
	echo "reference ELF FLAGS/sections:"
	readelf -d "$REF" | grep -E 'FLAGS|BIND_NOW' || true
	readelf -S "$REF" | grep -E 'gnu_debuglink|note.gnu.property' || true
	echo "ours ELF FLAGS/sections:"
	readelf -d "$OURS" | grep -E 'FLAGS|BIND_NOW' || true
	readelf -S "$OURS" | grep -E 'gnu_debuglink|note.gnu.property' || true
	echo
	echo "# dependency check"
	echo "our NEEDED: $(readelf -d "$OURS" | grep NEEDED | sed 's/.*\[\(.*\)\]/\1/' | tr '\n' ' ')"
	echo "our .gnu.version_r: $(readelf -V "$OURS" | grep -E '文件|File:' | tr '\n' ' ')"
	pc() { PKG_CONFIG_LIBDIR=$SYS/usr/lib/aarch64-linux-gnu/pkgconfig PKG_CONFIG_SYSROOT_DIR=$SYS pkg-config --modversion "$1"; }
	echo "link-time pkg-config: glib-2.0 $(pc glib-2.0), qmi-glib $(pc qmi-glib), qrtr-glib $(pc qrtr-glib), libprotobuf-c $(pc libprotobuf-c)"
	for lib in libqmi-glib.so.5 libqrtr-glib.so.0 libprotobuf-c.so.1 libmbim-glib.so.4 libglib-2.0.so.0 libgio-2.0.so.0 libgobject-2.0.so.0; do
		f=$SYS/usr/lib/aarch64-linux-gnu/$lib
		echo "  $lib -> $(readlink -f "$f" 2>/dev/null || echo MISSING)"
	done
	echo
	echo "# dynamic symbol set (nm -D --defined-only --with-symbol-versions)"
	syms() { aarch64-linux-gnu-nm -D --defined-only --with-symbol-versions "$1" | awk '{print $2, $3}' | sort; }
	echo "symbols ours=$(syms "$OURS" | wc -l) ref=$(syms "$REF" | wc -l)"
	if diff -q <(syms "$OURS") <(syms "$REF") > /dev/null; then
		echo "symbol set identical to in-machine ${REF_VERSION}: YES"
	else
		echo "symbol set identical to in-machine ${REF_VERSION}: NO"; exit 1
	fi
	echo
	echo "# binary checks for the three patches"
	echo "-- bl g_task_return_error (pristine upstream=15, Debian ref=16, path A=27, path B expect 16+12=28):"
	for f in "$WORK/build-debian/src/libssc.so.2" "$OURS"; do
		echo "   $f: $($OBJ -d "$f" | grep -c 'bl.*<g_task_return_error@plt>')"
	done
	echo "-- 0003 wait loop (must be mov w1,#0x1 in ours; #0x0 in Debian control and in-machine ref):"
	echo "   debian-control: $($OBJ -d "$WORK/build-debian/src/libssc.so.2" | grep -B1 'bl.*<g_main_context_iteration@plt>' | grep -o 'mov.*w1.*' | tail -1)"
	echo "   ref:            $($OBJ -d "$REF" | grep -B1 'bl.*<g_main_context_iteration@plt>' | grep -o 'mov.*w1.*' | tail -1)"
	echo "   ours:           $($OBJ -d "$OURS" | grep -B1 'bl.*<g_main_context_iteration@plt>' | grep -o 'mov.*w1.*' | tail -1)"
	echo "-- 0001 order in sensor_close_ready / sensor_open_ready (ours; g_log must precede g_task_return_error):"
	$OBJ -d "$WORK/build-patched/src/libssc.so.2" | awk '/<sensor_(open|close)_ready>:/,/^$/' \
		| grep -E '>:|bl\s+[0-9a-f]+ <(g_log|g_task_return_error)@plt>'
} > "$EVIDENCE_DIR/deb-verify.txt"

# comparison with Path A build (if still present)
A_DIR=$repo/device/out/libssc2-deb-20261228
if [[ -f $A_DIR/libssc2_0.4.4-2.1+0001-0003_arm64.deb ]]; then
	rm -rf "$WORK/a-x"; mkdir -p "$WORK/a-x"
	dpkg-deb -x "$A_DIR/libssc2_0.4.4-2.1+0001-0003_arm64.deb" "$WORK/a-x"
	A_SO=$WORK/a-x/usr/lib/aarch64-linux-gnu/libssc.so.2
	{
		echo "# path A vs path B (.so)"
		echo "path A .so sha256: $(sha256sum "$A_SO" | cut -d' ' -f1)"
		echo "path B .so sha256: $(sha256sum "$OURS" | cut -d' ' -f1)"
		echo "path A deb sha256: $(sha256sum "$A_DIR/libssc2_0.4.4-2.1+0001-0003_arm64.deb" | cut -d' ' -f1)"
		echo "bl g_task_return_error: pathA=$($OBJ -d "$A_SO" | grep -c 'bl.*<g_task_return_error@plt>') pathB=$($OBJ -d "$OURS" | grep -c 'bl.*<g_task_return_error@plt>')"
		echo "discovery-timeout strings pathA: $(LC_ALL=C strings -n 8 "$A_SO" | grep -cE 'discovery_timeout|discovery timed out|hexagonrpcd') pathB: $(LC_ALL=C strings -n 8 "$OURS" | grep -cE 'discovery_timeout|discovery timed out|hexagonrpcd')"
		echo "strings only in pathB (vs pathA):"
		comm -13 <(LC_ALL=C strings -n 8 "$A_SO" | LC_ALL=C sort -u) \
			<(LC_ALL=C strings -n 8 "$OURS" | LC_ALL=C sort -u) | grep -E 'discovery|hexagon' || true
		echo "RUNPATH pathA: $(readelf -d "$A_SO" | grep -E 'RPATH|RUNPATH' | sed 's/.*Library \\(rpath\|runpath\\): //' || echo none)"
		echo "RUNPATH pathB: $(readelf -d "$OURS" | grep -E 'RPATH|RUNPATH' | sed 's/.*Library \\(rpath\|runpath\\): //' || echo none)"
		echo "RUNPATH ref:   $(readelf -d "$REF" | grep -E 'RPATH|RUNPATH' | sed 's/.*Library \\(rpath\|runpath\\): //' || echo none)"
	} > "$EVIDENCE_DIR/diff-pathA.txt"
fi

echo "=== outputs ==="
cat "$SO_SHA"
ls -la "$DEB2" "$DEBD"
