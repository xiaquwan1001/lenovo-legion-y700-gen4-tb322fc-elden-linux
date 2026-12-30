#!/bin/bash
# Host only: build four arm64 libssc arms (upstream main base/clear and
# in-service path-B base/clear), the public-API repeat-close probe and the
# upload bundle. No device access, no install, no service restart, no mock on
# the tablet. The in-service base arm is byte-identical to the deployed .so.
set -euo pipefail
export LC_ALL=C.UTF-8
sc=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$sc/../../.." && pwd)
main_src=$(realpath "${LIBSSC_SRC:?libssc git clone with upstream main}")
main_commit=61d3f4676e2bc88f2b1465bba8c411abd96d6764
pathb_work=$(realpath "${PATHB_WORK:?path B work dir (src, pkg-libssc2, sysroot)}")
sysroot=$(realpath "${QEMU_SYSROOT:-$pathb_work/sysroot}")
protoc_dir=${PROTOC_GEN_C_DIR:-/tmp/b34-fix/hostbin/usr/bin}
inservice_sha=${INSERVICE_SHA:-2a010d56810131c64fc61cba5f0760cb368b42f5d0dc7f6caa84dc962839e8d0}
out=$(realpath -m "${1:?new output directory}")
[[ ! -e $out && -x $protoc_dir/protoc-c && -x $protoc_dir/protoc-gen-c ]]
lib=$sysroot/usr/lib/aarch64-linux-gnu
patches=$repo/sensors-userspace/patches/libssc-close-retry-20261228
w=$(mktemp -d /tmp/ssc-reclose-build.XXXXXXXX)
trap 'rm -rf -- "$w"' EXIT
export PATH="$protoc_dir:$PATH"
unset PKG_CONFIG_PATH

# ---- 1. source trees ----
git -c advice.detachedHead=false clone -qn --no-local "$main_src" "$w/main-base"
git -C "$w/main-base" checkout -q --detach "$main_commit"
cp -a "$w/main-base" "$w/main-clear"
git -C "$w/main-clear" update-index --refresh
git -C "$w/main-clear" apply --index --whitespace=error "$patches/clear-report-id.patch"
cp -a "$pathb_work/src" "$w/svc-base"
rm -rf "$w/svc-base/.pc"
cp -a "$w/svc-base" "$w/svc-clear"
(cd "$w/svc-clear" && patch -p1 --forward --batch < "$patches/clear-report-id.patch")

cat > "$w/cross-aarch64.ini" <<EOF
[binaries]
c = 'aarch64-linux-gnu-gcc'
ar = 'aarch64-linux-gnu-ar'
strip = 'aarch64-linux-gnu-strip'
pkg-config = 'pkg-config'
[host_machine]
system = 'linux'
cpu_family = 'aarch64'
cpu = 'aarch64'
endian = 'little'
[properties]
needs_exe_wrapper = true
sys_root = '$sysroot'
pkg_config_libdir = '$lib/pkgconfig:$sysroot/usr/share/pkgconfig'
EOF

# ---- 2. cross build, install and strip each arm like the path-B package ----
export LDFLAGS="-Wl,-z,relro -Wl,-z,now"
mkdir -p "$w/bundle"
for arm in main-base main-clear svc-base svc-clear; do
    tree=$w/$arm
    export CFLAGS="-O2 -g -fstack-protector-strong -ffile-prefix-map=$tree=/build/libssc-0.4.4"
    meson setup "$w/build-$arm" "$tree" --cross-file "$w/cross-aarch64.ini" \
        --prefix=/usr --libdir=lib/aarch64-linux-gnu --buildtype=plain > "$w/$arm.log" \
        || { tail -30 "$w/$arm.log"; exit 1; }
    ninja -C "$w/build-$arm" >> "$w/$arm.log" || { tail -30 "$w/$arm.log"; exit 1; }
    DESTDIR="$w/stage-$arm" meson install -C "$w/build-$arm" > /dev/null
    mkdir -p "$w/bundle/$arm"
    aarch64-linux-gnu-strip --strip-unneeded -o "$w/bundle/$arm/libssc.so.2" \
        "$w/stage-$arm/usr/lib/aarch64-linux-gnu/libssc.so.2"
done
fresh_svc_sha=$(sha256sum "$w/bundle/svc-base/libssc.so.2" | cut -d' ' -f1)
# The svc-base arm must be exactly the deployed in-service library.
cp "$pathb_work/pkg-libssc2/usr/lib/aarch64-linux-gnu/libssc.so.2" "$w/bundle/svc-base/libssc.so.2"
[[ $(sha256sum "$w/bundle/svc-base/libssc.so.2" | cut -d' ' -f1) == "$inservice_sha" ]]

# ---- 3. probe and device script ----
cc=(aarch64-linux-gnu-gcc -O2 -Wall -Wextra -Werror -I"$w/main-base/src" -I"$w/build-main-base/data"
    -I"$sysroot/usr/include/glib-2.0" -I"$lib/glib-2.0/include" -I"$sysroot/usr/include/libqmi-glib"
    -I"$sysroot/usr/include/libqrtr-glib" -I"$sysroot/usr/include/libmbim-glib" -I"$sysroot/usr/include"
    "-Wl,-rpath-link,$lib" "$sc/reclose.c")
libs=("$lib"/lib{qmi-glib,glib-2.0,gobject-2.0,gio-2.0}.so -ldl)
"${cc[@]}" "$w/bundle/main-base/libssc.so.2" "${libs[@]}" -o "$w/bundle/reclose"
cp "$sc/tablet.sh" "$w/bundle/tablet.sh"
chmod 0755 "$w/bundle/reclose" "$w/bundle/tablet.sh"
(cd "$w/bundle"; sha256sum reclose tablet.sh {main-base,main-clear,svc-base,svc-clear}/libssc.so.2 > sums)

mkdir "$out"
cp -a "$w/bundle" "$out/bundle"
{
    echo "# libssc close-retry device A/B bundle $(date -u +%FT%TZ)"
    echo "main commit: $main_commit"
    echo "clear-report-id patch sha256: $(sha256sum "$patches/clear-report-id.patch" | cut -d' ' -f1)"
    echo "in-service deployed .so sha256: $inservice_sha"
    echo "path B tree: $pathb_work/src (Debian 0.4.4-2.1 + elden 0001-0003, not rebuildable in place)"
    echo "sysroot: $sysroot"
    echo "probe source sha256: $(sha256sum "$sc/reclose.c" | cut -d' ' -f1)"
    echo "tablet.sh sha256: $(sha256sum "$sc/tablet.sh" | cut -d' ' -f1)"
    echo "svc-base fresh build sha256: $fresh_svc_sha"
    echo "svc-base deployed copy sha256: $inservice_sha"
    echo "bundle sums file sha256: $(sha256sum "$w/bundle/sums" | cut -d' ' -f1)"
    echo "arms:"
    cat "$w/bundle/sums"
} > "$out/build-info.txt"
cat "$out/build-info.txt"
