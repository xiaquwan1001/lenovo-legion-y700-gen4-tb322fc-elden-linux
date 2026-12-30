#!/bin/bash
# libssc2 0.4.4-2.1+0001-0004b arm64 deb candidate (host-only, rerunnable).
#
# Base = Path B (Debian libssc 0.4.4-2.1 source incl. debian/patches +
# elden 0001-0003) + ONLY clear-report-id.patch as 0004.
# Excluded by design: disable-response (PR #143) patches and any other change.
#
# Host-only: no device access, no git add/commit, no outbound mail.
# Network: only fetches the Debian source if missing from SRC_DL.
# Output: $OUT_DIR/*.deb, $EVIDENCE_DIR/*.txt (default under
#         device/out/libssc2-0004b-20261229, gitignored).
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../.." && pwd)

SRC_DL=${SRC_DL:-/tmp/libssc2-0004b-20261229/src-dl}
SRC_URL=${SRC_URL:-https://deb.debian.org/debian/pool/main/libs/libssc}
DSC=libssc_0.4.4-2.1.dsc
ORIG_TAR=libssc_0.4.4.orig.tar.gz
DEBIAN_TAR=libssc_0.4.4-2.1.debian.tar.xz
ORIG_TAR_SHA=716d6bd6b34d2d753060c6b54c9a87e34fae75b724c763bf9ef487efa3621587
DEBIAN_TAR_SHA=8c1c4623366a25c62e1fbdcef3242504b56751746feaafb48160feb1eca343c8
PATCH_DIR=${PATCH_DIR:-$repo/kernel/sensors/patches/libssc-20261221}
CLOSE_PATCH_DIR=${CLOSE_PATCH_DIR:-$repo/sensors-userspace/patches/libssc-close-retry-20261228}
SYSROOT_BASE=${SYSROOT_BASE:-/opt/elden/arm64-trixie}
DEB_POOL=${DEB_POOL:-/tmp/b34-fix/debs}
REF_DIR=${REF_DIR:-$DEB_POOL}
REF_VERSION=${REF_VERSION:-0.4.4-2.1}
QRTR_DEB=${QRTR_DEB:-/tmp/hostqrtr/libqrtr1_1.1-2ubuntu2_amd64.deb}
PROTOC_GEN_C_DIR=${PROTOC_GEN_C_DIR:-/tmp/b34-fix/hostbin/usr/bin}
DEB_VERSION=${DEB_VERSION:-0.4.4-2.1+0001-0004b}
WORK=${WORK:-/tmp/libssc2-0004b-20261229/work}
OUT_DIR=${OUT_DIR:-$repo/device/out/libssc2-0004b-20261229}
EVIDENCE_DIR=${EVIDENCE_DIR:-$OUT_DIR/evidence}
CLOSE_PROBE=${CLOSE_PROBE:-$repo/sensors-userspace/scripts/libssc-close-retry/reclose.c}

PATCHES=(
	0001-sensor-fix-use-after-free-on-failed-enable-disable.patch
	0002-sensor-propagate-GError-from-open-close-ready.patch
	0003-common-block-in-main-context-while-waiting.patch
)
PATCH4=clear-report-id.patch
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
echo "=== build-deb-0004b.sh $(date -u +%FT%TZ) ==="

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
	echo "# Debian source package (0004b base: path B)"
	echo "dsc: $SRC_URL/$DSC  sha256: $DSC_SHA"
	echo "orig tar: $ORIG_TAR  sha256: $ORIG_SHA  size: $(stat -c%s "$SRC_DL/$ORIG_TAR")"
	echo "debian tar: $DEBIAN_TAR  sha256: $DEBIAN_SHA  size: $(stat -c%s "$SRC_DL/$DEBIAN_TAR")"
	echo "unpack: dpkg-source -x $DSC (applies debian/patches/series)"
	echo "expected deb version: $DEB_VERSION"
	grep -E '^Version:|^Maintainer:' "$SRC_DL/$DSC"
} > "$EVIDENCE_DIR/source-info.txt"
dpkg-source -x "$SRC_DL/$DSC" "$WORK/src-debian" 2>&1 | sed 's/^/dpkg-source: /'
echo "debian/patches applied:"
cat "$WORK/src-debian/debian/patches/series"
echo "debian source patch chain sha256:"
sha256sum "$WORK/src-debian/debian/patches/"*.patch
cp -a "$WORK/src-debian" "$WORK/src"
rm -rf "$WORK/src/.pc" "$WORK/src-debian/.pc"

# ---- 2. apply 0001-0003 then 0004 (clear-report-id) in exact order ----
for p in "${PATCHES[@]}"; do
	(cd "$WORK/src" && patch -p1 --forward --batch < "$PATCH_DIR/$p")
done
(cd "$WORK/src" && patch -p1 --forward --batch < "$CLOSE_PATCH_DIR/$PATCH4")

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

# ---- 4. cross build (0004b patched + Debian-only control) ----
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

# ---- 5. upstream mock tests on the 0004b patched build ----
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

# ---- 6. disable-response / PR #143 replay intentionally EXCLUDED ----
{
	echo "EXCLUDED: disable-response (PR #143) replay not run."
	echo "Reason: this candidate is base 0001-0003 + ONLY clear-report-id.patch;"
	echo "PR #143 disable 0x11 changes must not be mixed into this package."
} > "$EVIDENCE_DIR/excluded-disable-replay.txt"

# ---- 7. stage + package ----
rm -rf "$WORK/stage"
DESTDIR="$WORK/stage" meson install -C "$WORK/build-patched" > /dev/null
rm -rf "$WORK/ref-x" "$WORK/ref-ctrl2"; mkdir -p "$WORK/ref-x" "$WORK/ref-ctrl2"
dpkg-deb -x "$REF_DIR/libssc2_${REF_VERSION}_arm64.deb" "$WORK/ref-x"
dpkg-deb -e "$REF_DIR/libssc2_${REF_VERSION}_arm64.deb" "$WORK/ref-ctrl2"

P2=$WORK/pkg-libssc2
PD=$WORK/pkg-libssc-dev
mkdir -p "$P2/DEBIAN" "$P2/usr/lib/aarch64-linux-gnu" "$P2/usr/share/doc/libssc2"
mkdir -p "$PD/DEBIAN" "$PD/usr/include" "$PD/usr/lib/aarch64-linux-gnu/pkgconfig" \
	"$PD/usr/share/doc/libssc-dev"

aarch64-linux-gnu-strip --strip-unneeded -o "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2" \
	"$WORK/stage/usr/lib/aarch64-linux-gnu/libssc.so.2"
chmod 0644 "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2"
install -m0644 "$WORK/src-debian/debian/copyright" "$P2/usr/share/doc/libssc2/copyright"
gzip -9n -c "$WORK/src-debian/CHANGELOG.md" > "$P2/usr/share/doc/libssc2/changelog.gz"
chmod 0644 "$P2/usr/share/doc/libssc2/changelog.gz"
cat > "$WORK/changelog.Debian" <<EOF
libssc (${DEB_VERSION}) unstable; urgency=medium

  * Local deployment preparation build (0004b): Debian 0.4.4-2.1 source
    package (retaining debian/patches discovery-timeout backport) plus elden
    patches 0001-0003 (UAF logging, GError propagation, may_block=TRUE sync
    wait) plus 0004 clear-report-id (g_clear_signal_handler in sensor close).
    Excludes disable-response / PR #143 changes. Not a Debian upload.

 -- elden local build <elden@localhost>  $(date -u -R -d '2026-12-29 09:00:00 UTC')
EOF
gzip -9n -c "$WORK/changelog.Debian" > "$P2/usr/share/doc/libssc2/changelog.Debian.gz"
chmod 0644 "$P2/usr/share/doc/libssc2/changelog.Debian.gz"
cp -a "$P2/usr/share/doc/libssc2/copyright" "$P2/usr/share/doc/libssc2/changelog.gz" \
	"$P2/usr/share/doc/libssc2/changelog.Debian.gz" "$PD/usr/share/doc/libssc-dev/"

cp -a "$WORK/stage/usr/include/libssc" "$PD/usr/include/"
install -m0644 "$WORK/stage/usr/lib/aarch64-linux-gnu/pkgconfig/libssc.pc" \
	"$PD/usr/lib/aarch64-linux-gnu/pkgconfig/libssc.pc"
ln -s libssc.so.2 "$PD/usr/lib/aarch64-linux-gnu/libssc.so"

installed_size() { du -sk --exclude=DEBIAN "$1" | cut -f1; }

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

cp "$WORK/src-debian/debian/libssc2.symbols" "$P2/DEBIAN/symbols"
cp "$WORK/ref-ctrl2/shlibs" "$WORK/ref-ctrl2/triggers" "$P2/DEBIAN/"
for t in "$P2" "$PD"; do
	(cd "$t" && find . -path ./DEBIAN -prune -o -type f -print | sed 's|^\./||' \
		| LC_ALL=C sort | xargs -d '\n' md5sum) > "$t/DEBIAN/md5sums"
done

DEB2=$OUT_DIR/libssc2_${DEB_VERSION}_arm64.deb
DEBD=$OUT_DIR/libssc-dev_${DEB_VERSION}_arm64.deb
rm -f "$DEB2" "$DEBD"
dpkg-deb --root-owner-group -Zxz -b "$P2" "$DEB2" > /dev/null
dpkg-deb --root-owner-group -Zxz -b "$PD" "$DEBD" > /dev/null

# ---- 8. checks + evidence ----
{
	echo "# source / build (0004b: Debian 0.4.4-2.1 + 0001-0003 + clear-report-id)"
	echo "debian dsc sha256: $DSC_SHA"
	echo "debian orig tar sha256: $ORIG_SHA"
	echo "debian debian tar sha256: $DEBIAN_SHA"
	echo "debian/patches applied at unpack: $(tr '\n' ' ' < "$WORK/src-debian/debian/patches/series")"
	for p in "${PATCHES[@]}"; do
		echo "elden patch $p sha256: $(sha256sum "$PATCH_DIR/$p" | cut -d' ' -f1)"
	done
	echo "elden patch $PATCH4 sha256: $(sha256sum "$CLOSE_PATCH_DIR/$PATCH4" | cut -d' ' -f1)"
	echo "patch order: debian/patches then 0001 0002 0003 $PATCH4"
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

rm -rf "$WORK/deb-x"; mkdir -p "$WORK/deb-x/2" "$WORK/deb-x/d" "$WORK/ref-so"
dpkg-deb -x "$DEB2" "$WORK/deb-x/2"; dpkg-deb -x "$DEBD" "$WORK/deb-x/d"
OBJ=aarch64-linux-gnu-objdump
OURS=$WORK/deb-x/2/usr/lib/aarch64-linux-gnu/libssc.so.2
REF=$WORK/ref-so/usr/lib/aarch64-linux-gnu/libssc.so.2
dpkg-deb -x "$REF_DIR/libssc2_${REF_VERSION}_arm64.deb" "$WORK/ref-so"
# previous path-B 0003b .so (optional, for delta evidence)
PREV=$WORK/prev-so/usr/lib/aarch64-linux-gnu/libssc.so.2
PREV_DEB=$repo/device/out/libssc2-deb-pathb-20261228/libssc2_0.4.4-2.1+0001-0003b_arm64.deb
if [[ -f $PREV_DEB ]]; then
	mkdir -p "$WORK/prev-so"
	dpkg-deb -x "$PREV_DEB" "$WORK/prev-so"
fi

{
	echo "# deb payload verification (0004b)"
	echo "deb libssc.so.2 sha256: $(sha256sum "$OURS" | cut -d' ' -f1)"
	echo "staged libssc.so.2 sha256: $(sha256sum "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2" | cut -d' ' -f1)"
	if cmp -s "$OURS" "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2"; then
		echo "deb .so == packaged artifact: YES"
	else
		echo "deb .so == packaged artifact: NO"; exit 1
	fi
	echo "build .so RUNPATH:  $(readelf -d "$WORK/build-patched/src/libssc.so.2" | grep -E 'RPATH|RUNPATH' | sed 's/.*Library \(rpath\|runpath\): //' || echo none)"
	echo "packaged .so RUNPATH: $(readelf -d "$OURS" | grep -E 'RPATH|RUNPATH' | sed 's/.*Library \(rpath\|runpath\): //' || echo none)"
	if readelf -d "$OURS" | grep -qE 'RPATH|RUNPATH'; then
		echo "FAIL: packaged .so contains RUNPATH/RPATH"; exit 1
	fi
	echo "packaged .so has no RUNPATH/RPATH: YES"
	echo "packaged .so machine: $(readelf -h "$OURS" | grep 'Machine:' | sed 's/.*Machine:[[:space:]]*//')"
	echo "deb architecture: $(dpkg-deb -f "$DEB2" Architecture) / $(dpkg-deb -f "$DEBD" Architecture)"
	echo "deb version: $(dpkg-deb -f "$DEB2" Version) / $(dpkg-deb -f "$DEBD" Version)"
	if [[ $(dpkg-deb -f "$DEB2" Architecture) != arm64 || $(dpkg-deb -f "$DEBD" Architecture) != arm64 ]]; then
		echo "FAIL: architecture not arm64"; exit 1
	fi
	if [[ $(dpkg-deb -f "$DEB2" Version) != "$DEB_VERSION" || $(dpkg-deb -f "$DEBD" Version) != "$DEB_VERSION" ]]; then
		echo "FAIL: unexpected version"; exit 1
	fi
	echo "version/architecture assertion: OK"
	echo
	echo "# source patch chain check"
	echo "discovery-timeout strings in OURS (stripped):"
	LC_ALL=C strings -n 8 "$OURS" | grep -E 'discovery_timeout|discovery timed out|hexagonrpcd' | sort -u | sed 's/^/    /'
	# clear-report-id: g_clear_signal_handler expands to "store 0 then disconnect",
	# so each of the 6 sensor close paths gains a `str xzr, [reg, reg]` right
	# before bl <g_signal_handler_disconnect@plt> (and report_id is gulong).
	reset_before_disconnect() {
		$OBJ -d "$1" | grep -B3 'bl.*<g_signal_handler_disconnect@plt>' | grep -c 'str.*xzr' || true
	}
	echo "clear-report-id binary check (reset-before-disconnect instructions):"
	echo "  ref=$(reset_before_disconnect "$REF")"
	echo "  debian-control=$(reset_before_disconnect "$WORK/build-debian/src/libssc.so.2")"
	if [[ -f $PREV ]]; then
		echo "  prev-0003b=$(reset_before_disconnect "$PREV")  sha256=$(sha256sum "$PREV" | cut -d' ' -f1)"
	fi
	echo "  ours=$(reset_before_disconnect "$OURS")"
	n_ours=$(reset_before_disconnect "$OURS")
	n_ref=$(reset_before_disconnect "$REF")
	if [[ $((n_ours - n_ref)) -ne 6 ]]; then
		echo "FAIL: clear-report-id binary marker delta != 6"; exit 1
	fi
	echo "clear-report-id marker assertion: OK (ours-ref = +6, one per sensor close)"
	echo
	echo "# dpkg -V equivalent on host (md5sums from DEBIAN/md5sums vs extracted tree)"
	for pkg in 2 d; do
		pd=$WORK/pkg-libssc2
		[[ $pkg == d ]] && pd=$WORK/pkg-libssc-dev
		(cd "$WORK/deb-x/$pkg" && cat "$pd/DEBIAN/md5sums" | md5sum -c -) || exit 1
	done
	echo "md5sums check: OK"
	echo
	echo "# deb control"
	dpkg-deb -I "$DEB2"
	dpkg-deb -I "$DEBD"
	echo "# contents"
	dpkg-deb -c "$DEB2"
	dpkg-deb -c "$DEBD"
	echo
	echo "# dependency check"
	echo "our NEEDED: $(readelf -d "$OURS" | grep NEEDED | sed 's/.*\[\(.*\)\]/\1/' | tr '\n' ' ')"
	echo "our .gnu.version_r: $(readelf -V "$OURS" | grep -E 'File:' | tr '\n' ' ')"
	pc() { PKG_CONFIG_LIBDIR=$SYS/usr/lib/aarch64-linux-gnu/pkgconfig PKG_CONFIG_SYSROOT_DIR=$SYS pkg-config --modversion "$1"; }
	echo "link-time pkg-config: glib-2.0 $(pc glib-2.0), qmi-glib $(pc qmi-glib), qrtr-glib $(pc qrtr-glib), libprotobuf-c $(pc libprotobuf-c)"
	for lib in libqmi-glib.so.5 libqrtr-glib.so.0 libprotobuf-c.so.1 libmbim-glib.so.4 libglib-2.0.so.0 libgio-2.0.so.0 libgobject-2.0.so.0; do
		f=$SYS/usr/lib/aarch64-linux-gnu/$lib
		echo "  $lib -> $(readlink -f "$f" 2>/dev/null || echo MISSING)"
	done
	echo
	echo "# ABI: dynamic symbol set vs in-machine ${REF_VERSION}"
	syms() { aarch64-linux-gnu-nm -D --defined-only --with-symbol-versions "$1" | awk '{print $2, $3}' | sort; }
	echo "symbols ours=$(syms "$OURS" | wc -l) ref=$(syms "$REF" | wc -l)"
	if diff -q <(syms "$OURS") <(syms "$REF") > /dev/null; then
		echo "symbol set identical to in-machine ${REF_VERSION}: YES"
	else
		echo "symbol set identical to in-machine ${REF_VERSION}: NO"; diff <(syms "$OURS") <(syms "$REF") | head -40 || true; exit 1
	fi
	diff <(dpkg-deb -f "$REF_DIR/libssc2_${REF_VERSION}_arm64.deb" | cut -d: -f1 | sort) \
		<(dpkg-deb -f "$DEB2" | cut -d: -f1 | sort) && echo "control field set same as ref: YES"
	echo
	echo "# binary checks for patches 0001-0003"
	echo "-- bl g_task_return_error (pristine=15, ref=16, 0003b=28, expect 0004b=28):"
	echo "   debian-control=$($OBJ -d "$WORK/build-debian/src/libssc.so.2" | grep -c 'bl.*<g_task_return_error@plt>')"
	echo "   ref=$($OBJ -d "$REF" | grep -c 'bl.*<g_task_return_error@plt>')"
	echo "   ours=$($OBJ -d "$OURS" | grep -c 'bl.*<g_task_return_error@plt>')"
	echo "-- 0003 wait loop (expect mov w1,#0x1 in ours):"
	echo "   debian-control: $($OBJ -d "$WORK/build-debian/src/libssc.so.2" | grep -B1 'bl.*<g_main_context_iteration@plt>' | grep -o 'mov.*w1.*' | tail -1)"
	echo "   ours:           $($OBJ -d "$OURS" | grep -B1 'bl.*<g_main_context_iteration@plt>' | grep -o 'mov.*w1.*' | tail -1)"
	echo "-- 0001 order in sensor_open/close_ready (ours):"
	$OBJ -d "$WORK/build-patched/src/libssc.so.2" | awk '/<sensor_(open|close)_ready>:/,/^$/' \
		| grep -E '>:|bl\s+[0-9a-f]+ <(g_log|g_task_return_error)@plt>'
} > "$EVIDENCE_DIR/deb-verify.txt"

# ---- 9. QEMU payload run: deb-extracted .so + continuous close probe ----
{
	echo "# deb payload QEMU run (0004b)"
	export QEMU_LD_PREFIX=$SYS
	lib=$SYS/usr/lib/aarch64-linux-gnu
	protos=$WORK/build-patched/mocking/ssc_server
	# (a) upstream mock tests against the DEB-EXTRACTED .so via LD_LIBRARY_PATH
	for t in tests-no-service tests-general; do
		set +e
		(cd "$WORK/build-patched" && LD_LIBRARY_PATH="$WORK/deb-x/2/usr/lib/aarch64-linux-gnu" \
			timeout 120 ./mocking/ssc_server/ssc-server "./tests/$t") > "$WORK/deb-run-$t.log" 2>&1
		rc=$?
		set -e
		echo "deb-so $t rc=$rc ok=$(grep -c '^ok ' "$WORK/deb-run-$t.log" || true) notok=$(grep -c '^not ok' "$WORK/deb-run-$t.log" || true)"
	done
	# (b) build the public-API reclose probe against the 0004b build/headers
	if [[ -f $CLOSE_PROBE ]]; then
		aarch64-linux-gnu-gcc -O2 -Wall -Wextra -Werror \
			-I"$WORK/src/src" -I"$WORK/build-patched/data" \
			-I"$SYS/usr/include/glib-2.0" -I"$SYS/usr/include/glib-2.0/glib" \
			-I"$lib/glib-2.0/include" -I"$SYS/usr/include/libqmi-glib" \
			-I"$SYS/usr/include/libqrtr-glib" -I"$SYS/usr/include/libmbim-glib" \
			-Wl,-rpath-link,"$lib" "$CLOSE_PROBE" \
			"$OURS" "$lib"/lib{qmi-glib,glib-2.0,gobject-2.0,gio-2.0}.so -ldl \
			-o "$WORK/reclose-0004b"
		file "$WORK/reclose-0004b"
		# (c) continuous-close regression on the DEB-EXTRACTED .so via the
		#     upstream QRTR/QMI mock server under qemu-aarch64: two back-to-back
		#     closes on the same sensor object, 2 cycles, default + strict GLib.
		ours_libdir=$WORK/deb-x/2/usr/lib/aarch64-linux-gnu
		for sensor in light accelerometer; do
			for mode in default strict; do
				if [[ $mode == strict ]]; then dbg="G_DEBUG=fatal-criticals"; else dbg=""; fi
				set +e
				(cd "$WORK/build-patched" && env $dbg LD_LIBRARY_PATH="$ours_libdir" \
					timeout 60 ./mocking/ssc_server/ssc-server "$WORK/reclose-0004b $sensor") \
					> "$WORK/reclose-$sensor-$mode.log" 2>&1
				rc=$?
				set -e
				closes=$(grep -c '^CLOSE n=' "$WORK/reclose-$sensor-$mode.log" || true)
				okret=$(grep -c '^RETURN us=.* ok=1 error=none$' "$WORK/reclose-$sensor-$mode.log" || true)
				crit=$(grep -cE 'CRITICAL|WARNING' "$WORK/reclose-$sensor-$mode.log" || true)
				quiet=$(grep -c '^END us=.* raw=0 public=0 events=0$' "$WORK/reclose-$sensor-$mode.log" || true)
				echo "reclose ours sensor=$sensor mode=$mode rc=$rc closes=$closes ok_returns=$okret quiet_ends=$quiet critical_or_warning=$crit"
				if [[ $rc -ne 0 || $closes -ne 3 || $okret -ne 3 || $quiet -ne 2 || $crit -ne 0 ]]; then
					echo "FAIL: continuous-close regression"; exit 1
				fi
			done
		done
		# (d) negative control: previous 0003b .so must still show the stale
		#     handler CRITICAL on the second close.
		if [[ -f $PREV ]]; then
			set +e
			(cd "$WORK/build-patched" && LD_LIBRARY_PATH="$WORK/prev-so/usr/lib/aarch64-linux-gnu" \
				timeout 60 ./mocking/ssc_server/ssc-server "$WORK/reclose-0004b light") \
				> "$WORK/reclose-prev-light.log" 2>&1
			rc=$?
			set -e
			crit=$(grep -c 'has no handler with id' "$WORK/reclose-prev-light.log" || true)
			echo "reclose prev-0003b sensor=light rc=$rc stale_handler_critical=$crit (expect 1)"
			[[ $crit -eq 1 ]] || { echo "FAIL: negative control did not reproduce CRITICAL"; exit 1; }
		fi
	else
		echo "SKIP reclose probe: $CLOSE_PROBE missing"
	fi
} > "$EVIDENCE_DIR/qemu-payload.txt" 2>&1
cat "$EVIDENCE_DIR/qemu-payload.txt"

# ---- 10. path-B 0003b vs 0004b delta ----
if [[ -f $PREV ]]; then
	{
		echo "# 0003b vs 0004b .so delta"
		echo "0003b .so sha256: $(sha256sum "$PREV" | cut -d' ' -f1)"
		echo "0004b .so sha256: $(sha256sum "$OURS" | cut -d' ' -f1)"
		echo "symbols identical: $(diff -q <(syms "$PREV") <(syms "$OURS") >/dev/null && echo YES || echo NO)"
		echo "reset-before-disconnect: 0003b=$(reset_before_disconnect "$PREV") 0004b=$(reset_before_disconnect "$OURS")"
		echo "bl g_signal_handler_disconnect: 0003b=$($OBJ -d "$PREV" | grep -c 'bl.*<g_signal_handler_disconnect@plt>' || true) 0004b=$($OBJ -d "$OURS" | grep -c 'bl.*<g_signal_handler_disconnect@plt>' || true)"
	} > "$EVIDENCE_DIR/diff-0003b.txt"
fi

echo "=== outputs ==="
cat "$SO_SHA"
ls -la "$DEB2" "$DEBD"
