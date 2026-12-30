#!/bin/bash
# Cross-build libssc 0.4.4 arm64 .debs (libssc2 + libssc-dev) from upstream
# tag v0.4.4 plus the three B34 patches, and run the host QEMU mock suite.
#
# Host-only: no device access, no network, no git commit/push, no outbound mail.
# Output: $OUT_DIR/*.deb (default device/out/libssc2-deb-20261228, gitignored)
#         $EVIDENCE_DIR/*.txt (kept under device/out for inspection)
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../.." && pwd)

# ---- inputs (override through the environment) ----
LIBSSC_GIT=${LIBSSC_GIT:-/tmp/b34-fix/libssc044}        # git repo with tag v0.4.4
UPSTREAM_TAG=${UPSTREAM_TAG:-v0.4.4}
PATCH_DIR=${PATCH_DIR:-$repo/kernel/sensors/patches/libssc-20261221}
SYSROOT_BASE=${SYSROOT_BASE:-/opt/elden/arm64-trixie}   # full Debian trixie arm64 rootfs
DEB_POOL=${DEB_POOL:-/tmp/b34-fix/debs}                 # arm64 runtime/-dev debs to overlay
REF_DIR=${REF_DIR:-$DEB_POOL}                           # in-machine 0.4.4-2.1 debs (metadata/docs)
REF_VERSION=${REF_VERSION:-0.4.4-2.1}
QRTR_DEB=${QRTR_DEB:-/tmp/hostqrtr/libqrtr1_1.1-2ubuntu2_amd64.deb}
PROTOC_GEN_C_DIR=${PROTOC_GEN_C_DIR:-/tmp/b34-fix/hostbin/usr/bin}
DEB_VERSION=${DEB_VERSION:-0.4.4-2.1+0001-0003}
DISABLE_SRC=${DISABLE_SRC:-/tmp/libssc-disable-src}
DISABLE_BUILD=${DISABLE_BUILD:-/tmp/libssc-disable-build}
WORK=${WORK:-/tmp/libssc-deb-20261228}
OUT_DIR=${OUT_DIR:-$repo/device/out/libssc2-deb-20261228}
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
echo "=== build-deb.sh $(date -u +%FT%TZ) ==="

rm -rf "$WORK"
mkdir -p "$WORK"

# ---- 1. source archive from upstream tag ----
git -C "$LIBSSC_GIT" archive --format=tar --prefix=libssc-0.4.4/ "$UPSTREAM_TAG" \
	> "$WORK/libssc-0.4.4.tar"
SRC_TAR_SHA=$(sha256sum "$WORK/libssc-0.4.4.tar" | cut -d' ' -f1)
TAG_COMMIT=$(git -C "$LIBSSC_GIT" rev-parse "$UPSTREAM_TAG^{commit}")
mkdir -p "$WORK/src" "$WORK/src-pristine"
tar -xf "$WORK/libssc-0.4.4.tar" -C "$WORK/src" --strip-components=1
tar -xf "$WORK/libssc-0.4.4.tar" -C "$WORK/src-pristine" --strip-components=1

# ---- 2. apply the three B34 patches ----
for p in "${PATCHES[@]}"; do
	(cd "$WORK/src" && patch -p1 --forward --batch < "$PATCH_DIR/$p")
done

# ---- 3. overlay build sysroot ----
# /tmp/b34-fix/sysroot is made of symlinks into the chroot build root and went
# stale, so assemble an overlay from the real trixie rootfs plus the arm64 debs.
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

# ---- 4. cross build (patched + pristine control) ----
export PATH="$PROTOC_GEN_C_DIR:$PATH"
export LDFLAGS="-Wl,-z,relro -Wl,-z,now"
for tree in patched pristine; do
	srcdir=$WORK/src
	[[ $tree == pristine ]] && srcdir=$WORK/src-pristine
	export CFLAGS="-O2 -g -fstack-protector-strong -ffile-prefix-map=$srcdir=/build/libssc-0.4.4"
	rm -rf "$WORK/build-$tree"
	meson setup "$WORK/build-$tree" "$srcdir" --cross-file "$WORK/cross-aarch64.ini" \
		--prefix=/usr --libdir=lib/aarch64-linux-gnu --buildtype=plain
	ninja -C "$WORK/build-$tree"
	mkdir -p "$WORK/build-$tree/mocking/ssc_server/qrtr/_build/lib"
	cp "$WORK/hostqrtr-x/usr/lib/x86_64-linux-gnu/libqrtr.so.1" \
		"$WORK/build-$tree/mocking/ssc_server/qrtr/_build/lib/libqrtr.so"
done

# ---- 5. upstream mock tests on the patched build ----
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

# ---- 6. disable-response mock replay (mode new, existing PR #143 build) ----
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
# reference 0.4.4-2.1 debs provide the Debian docs/shlibs/symbols/triggers
rm -rf "$WORK/ref-x"; mkdir -p "$WORK/ref-x"
dpkg-deb -x "$REF_DIR/libssc2_${REF_VERSION}_arm64.deb" "$WORK/ref-x"

P2=$WORK/pkg-libssc2
PD=$WORK/pkg-libssc-dev
mkdir -p "$P2/DEBIAN" "$P2/usr/lib/aarch64-linux-gnu" "$P2/usr/share/doc/libssc2"
mkdir -p "$PD/DEBIAN" "$PD/usr/include" "$PD/usr/lib/aarch64-linux-gnu/pkgconfig" \
	"$PD/usr/share/doc/libssc-dev"

aarch64-linux-gnu-strip --strip-unneeded -o "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2" \
	"$WORK/build-patched/src/libssc.so.2"
chmod 0644 "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2"
install -m0644 "$WORK/ref-x/usr/share/doc/libssc2/copyright" "$P2/usr/share/doc/libssc2/copyright"
install -m0644 "$WORK/ref-x/usr/share/doc/libssc2/changelog.gz" "$P2/usr/share/doc/libssc2/changelog.gz"
cat > "$WORK/changelog.Debian" <<EOF
libssc (${DEB_VERSION}) unstable; urgency=medium

  * Local deployment preparation build: upstream ${UPSTREAM_TAG} (${TAG_COMMIT})
    plus elden patches 0001-0003 (UAF logging, GError propagation,
    may_block=TRUE sync wait). Not a Debian upload.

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

# reference shlibs/symbols/triggers, md5sums regenerated for our trees
mkdir -p "$WORK/ref-ctrl2"
dpkg-deb -e "$REF_DIR/libssc2_${REF_VERSION}_arm64.deb" "$WORK/ref-ctrl2"
cp "$WORK/ref-ctrl2/shlibs" "$WORK/ref-ctrl2/symbols" "$WORK/ref-ctrl2/triggers" "$P2/DEBIAN/"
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
	echo "# source / build"
	echo "upstream tag: $UPSTREAM_TAG commit: $TAG_COMMIT"
	echo "source archive sha256: $SRC_TAR_SHA  ($WORK/libssc-0.4.4.tar)"
	for p in "${PATCHES[@]}"; do
		echo "patch $p sha256: $(sha256sum "$PATCH_DIR/$p" | cut -d' ' -f1)"
	done
	echo "cross gcc: $(aarch64-linux-gnu-gcc --version | head -1)"
	echo "meson: $(meson --version)  ninja: $(ninja --version)"
	echo "CFLAGS: -O2 -g -fstack-protector-strong -ffile-prefix-map=<src>=/build/libssc-0.4.4"
	echo "LDFLAGS: -Wl,-z,relro -Wl,-z,now  (buildtype=plain, prefix=/usr, libdir=lib/aarch64-linux-gnu)"
	echo "sysroot base: $SYSROOT_BASE  overlay debs: ${OVERLAY_DEBS[*]}"
	echo
	echo "# artifacts"
	echo "build src/libssc.so.2 sha256: $(sha256sum "$WORK/build-patched/src/libssc.so.2" | cut -d' ' -f1)"
	echo "packaged libssc.so.2 sha256: $(sha256sum "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2" | cut -d' ' -f1)  (stripped)"
	echo "pristine libssc.so.2 sha256: $(sha256sum "$WORK/build-pristine/src/libssc.so.2" | cut -d' ' -f1)"
	echo "libssc2 deb sha256: $(sha256sum "$DEB2" | cut -d' ' -f1)  size: $(stat -c%s "$DEB2")"
	echo "libssc-dev deb sha256: $(sha256sum "$DEBD" | cut -d' ' -f1)  size: $(stat -c%s "$DEBD")"
} > "$SO_SHA"

# deb content vs build artifact (source of truth: acceptance "deb 内 .so sha 与构建产物一致")
rm -rf "$WORK/deb-x"; mkdir -p "$WORK/deb-x/2" "$WORK/deb-x/d"
dpkg-deb -x "$DEB2" "$WORK/deb-x/2"; dpkg-deb -x "$DEBD" "$WORK/deb-x/d"
{
	echo "# deb payload verification"
	echo "deb libssc.so.2 sha256: $(sha256sum "$WORK/deb-x/2/usr/lib/aarch64-linux-gnu/libssc.so.2" | cut -d' ' -f1)"
	echo "staged libssc.so.2 sha256: $(sha256sum "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2" | cut -d' ' -f1)"
	if cmp -s "$WORK/deb-x/2/usr/lib/aarch64-linux-gnu/libssc.so.2" "$P2/usr/lib/aarch64-linux-gnu/libssc.so.2"; then
		echo "deb .so == packaged artifact: YES"
	else
		echo "deb .so == packaged artifact: NO"; exit 1
	fi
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
	OBJ=aarch64-linux-gnu-objdump
	REF=$WORK/ref-so/usr/lib/aarch64-linux-gnu/libssc.so.2
	mkdir -p "$WORK/ref-so"
	dpkg-deb -x "$REF_DIR/libssc2_${REF_VERSION}_arm64.deb" "$WORK/ref-so"
	OURS=$WORK/deb-x/2/usr/lib/aarch64-linux-gnu/libssc.so.2
	echo "# control field set diff vs in-machine ${REF_VERSION} (libssc2)"
	diff <(dpkg-deb -f "$REF_DIR/libssc2_${REF_VERSION}_arm64.deb" | cut -d: -f1 | sort) \
		<(dpkg-deb -f "$DEB2" | cut -d: -f1 | sort) && echo "same field set" || true
	echo
	echo "# delta vs in-machine ${REF_VERSION} .so (reference is stripped, built by Debian)"
	echo "reference .so sha256: $(sha256sum "$REF" | cut -d' ' -f1)"
	echo "ours .so sha256:      $(sha256sum "$OURS" | cut -d' ' -f1)"
	echo "bl g_task_return_error: ref=$($OBJ -d "$REF" | grep -c 'bl.*<g_task_return_error@plt>') ours=$($OBJ -d "$OURS" | grep -c 'bl.*<g_task_return_error@plt>') pristine=$($OBJ -d "$WORK/build-pristine/src/libssc.so.2" | grep -c 'bl.*<g_task_return_error@plt>')"
	aarch64-linux-gnu-strip --strip-unneeded -o "$WORK/pristine-stripped.so" "$WORK/build-pristine/src/libssc.so.2"
	echo "strings only in in-machine reference (libssc-sensor.c discovery-timeout backport):"
	comm -23 <(LC_ALL=C strings -n 8 "$REF" | LC_ALL=C sort -u) \
		<(LC_ALL=C strings -n 8 "$WORK/pristine-stripped.so" | LC_ALL=C sort -u) \
		| grep -E 'discovery_timeout|discovery timed out|hexagonrpcd' || true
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
	echo "libqmi threshold: meson.build floor libqmi_version='1.33.4' (upstream v0.4.4); control Depends keeps libqmi-glib5 (>= 1.34.0) as in-machine; linked against 1.36.0; no versioned libqmi symbols in .gnu.version_r."
	for lib in libqmi-glib.so.5 libqrtr-glib.so.0 libprotobuf-c.so.1 libmbim-glib.so.4 libglib-2.0.so.0 libgio-2.0.so.0 libgobject-2.0.so.0; do
		f=$SYS/usr/lib/aarch64-linux-gnu/$lib
		echo "  $lib -> $(readlink -f "$f" 2>/dev/null || echo MISSING)"
	done
	echo
	echo "# dynamic symbol set (nm -D --defined-only --with-symbol-versions)"
	syms() { aarch64-linux-gnu-nm -D --defined-only --with-symbol-versions "$1" | awk '{print $2, $3}' | sort; }
	if [[ -f $REF ]]; then
		echo "symbols ours=$(syms "$WORK/deb-x/2/usr/lib/aarch64-linux-gnu/libssc.so.2" | wc -l) ref=$(syms "$REF" | wc -l)"
		if diff -q <(syms "$WORK/deb-x/2/usr/lib/aarch64-linux-gnu/libssc.so.2") <(syms "$REF") > /dev/null; then
			echo "symbol set identical to in-machine ${REF_VERSION}: YES"
		else
			echo "symbol set identical to in-machine ${REF_VERSION}: NO"; exit 1
		fi
	fi
	echo
	echo "# binary checks for the three patches"
	OBJ=aarch64-linux-gnu-objdump
	for f in "$WORK/build-pristine/src/libssc.so.2" "$WORK/deb-x/2/usr/lib/aarch64-linux-gnu/libssc.so.2"; do
		echo "-- $f"
		echo "   bl g_task_return_error: $($OBJ -d "$f" | grep -c 'bl.*<g_task_return_error@plt>')"
	done
	echo "-- 0003 wait loop (must be mov w1,#0x1 in ours, #0x0 in pristine):"
	echo "   pristine: $($OBJ -d "$WORK/build-pristine/src/libssc.so.2" | grep -B1 'bl.*<g_main_context_iteration@plt>' | grep -o 'mov.*w1.*' | tail -1)"
	echo "   ours:     $($OBJ -d "$WORK/deb-x/2/usr/lib/aarch64-linux-gnu/libssc.so.2" | grep -B1 'bl.*<g_main_context_iteration@plt>' | grep -o 'mov.*w1.*' | tail -1)"
	echo "-- 0001 order in sensor_close_ready / sensor_open_ready (ours; g_log must precede g_task_return_error):"
	$OBJ -d "$WORK/build-patched/src/libssc.so.2" | awk '/<sensor_(open|close)_ready>:/,/^$/' \
		| grep -E '>:|bl\s+[0-9a-f]+ <(g_log|g_task_return_error)@plt>'
} > "$EVIDENCE_DIR/deb-verify.txt"

echo "=== outputs ==="
cat "$SO_SHA"
ls -la "$DEB2" "$DEBD"
