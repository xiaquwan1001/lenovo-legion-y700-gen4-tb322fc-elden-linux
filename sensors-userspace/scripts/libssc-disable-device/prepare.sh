#!/bin/bash
# Host only. Rebuild both trees, then put the exact tablet clients through an isolated QRTR VM.
set -euo pipefail
export LC_ALL=C.UTF-8
sc=$(cd "$(dirname "$0")" && pwd)
src=$(realpath "${LIBSSC_SRC:?upstream git clone}")
root=$(realpath "${QEMU_SYSROOT:?Debian arm64 sysroot}")
debs=$(realpath "${SSC_DEBS:?directory with libqrtr1 and protobuf-c-compiler debs}")
out=$(realpath -m "${1:?new output directory}")
[[ ! -e $out && -w /dev/kvm && ( $# == 1 || ( $# == 2 && $2 == --retry-only ) ) ]]
w=$(mktemp -d /tmp/ssc-ab.XXXXXXXX)
trap 'rm -rf -- "$w"' EXIT
cd "$w"
git -c advice.detachedHead=false clone -qn --no-local "$src" base
git -C base checkout -q --detach 61d3f4676e2bc88f2b1465bba8c411abd96d6764
cp -a base fixed
git -C fixed update-index --refresh
git -C fixed apply --index --whitespace=error "$sc"/../../patches/libssc-disable-main-20261228/000[12]-*.patch
[[ $(git -C fixed write-tree) == c95ed9c3fc04b5db09d7eff7e83d4682cd16b9c5 ]]
release=$(uname -r)
image=(/var/cache/apt/archives/linux-image-"$release"_*.deb)
dpkg-deb -x "${SSC_KERNEL_DEB:-${image[0]}}" kernel
for name in libqrtr1 protobuf-c-compiler; do dpkg-deb -x "$debs/${name}_"*_amd64.deb deps; done
export PATH="$w/deps/usr/bin:/usr/bin:/bin"
lib=$root/usr/lib/aarch64-linux-gnu
cat > arm.ini <<EOF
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
sys_root = '$root'
pkg_config_libdir = '$lib/pkgconfig:$root/usr/share/pkgconfig'
EOF
unset PKG_CONFIG_PATH
arms=(base fixed)
if [[ ${2:-} == --retry-only ]]; then
    patches=$sc/../../patches/libssc-close-retry-20261228
    for pair in base:standalone fixed:retry; do
        arm=${pair#*:}
        cp -a "${pair%:*}" "$arm"
        git -C "$arm" update-index --refresh
        git -C "$arm" apply --index --whitespace=error "$patches/clear-report-id.patch"
        arms+=("$arm")
    done
    # Only the mock server, not libssc, differs in this additional VM experiment.
    git -C fixed apply "$patches/mock-first-refusal.patch"
fi
for arm in "${arms[@]}"; do
    echo "$arm tree=$(git -C "$arm" write-tree)"
    meson setup "b-$arm" "$arm" --cross-file arm.ini > "$arm.txt" || { tail -30 "$arm.txt"; exit 1; }
    meson compile -C "b-$arm" -j 3 >> "$arm.txt" || { tail -30 "$arm.txt"; exit 1; }
    grep -Ei 'dependency (glib-2.0|qmi-glib|libprotobuf-c) found' "$arm.txt"
    mkdir -p "bundle/$arm"
    cp "b-$arm/src/libssc.so.2" "bundle/$arm/"
done
cc=(aarch64-linux-gnu-gcc -O2 -Wall -Wextra -Werror -Ifixed/src -Ib-fixed/data
    -I"$root/usr/include/glib-2.0" -I"$lib/glib-2.0/include" -I"$root/usr/include/libqmi-glib"
    -I"$root/usr/include/libqrtr-glib" -I"$root/usr/include/libmbim-glib" -I"$root/usr/include"
    "-Wl,-rpath-link,$lib" "$sc/window.c")
libs=("$lib"/lib{qmi-glib,glib-2.0,gobject-2.0,gio-2.0}.so -ldl)
"${cc[@]}" bundle/base/libssc.so.2 "${libs[@]}" -o bundle/ssc-ab
# Only the separate local fault client links the fixed objects and wraps the getter.
"${cc[@]}" -DTEST_FAULT -Wl,--wrap=qmi_message_ssc_control_output_get_response \
    b-fixed/src/libssc.so.2.p/*.o "${libs[@]}" "$lib"/lib{qrtr-glib,protobuf-c}.so -lm -o bundle/ssc-local
cp "$sc/tablet.sh" bundle/
(cd bundle; sha256sum ssc-ab ssc-local {base,fixed}/libssc.so.2 tablet.sh > sums)

# Same minimal guest entry point as the main-series regression VM; no host mock.
r=$w/ram
stage=$r$w
arch=usr/lib/x86_64-linux-gnu
mkdir -p "$r"/{bin,dev,sys,proc,tmp,run,root,etc,usr/bin,lib64} "$r/$arch" "$stage"
ln -s usr/lib "$r/lib"
cp /usr/bin/busybox "$r/bin/"
ln -s busybox "$r/bin/sh"
ln -s /bin/busybox "$r/usr/bin/env"
py=$(basename "$(readlink -f /usr/bin/python3)")
cp /usr/bin/{"$py",qemu-aarch64} "$r/usr/bin/"
ln -s "$py" "$r/usr/bin/python3"
cp -a --parents "/usr/lib/$py" /usr/lib/python3/dist-packages/{google,gi} "/$arch/girepository-1.0" "$r/"
cp -L deps/$arch/libqrtr.so.1 "$r/$arch/"
ldd "/usr/bin/$py" "/usr/lib/$py"/lib-dynload/*.so /usr/lib/python3/dist-packages/gi/*.so | \
    awk '/=> \// {print $3}' | sort -u | while read -r f; do cp -L --parents "$f" "$r/"; done
cp -L /lib64/ld-linux-x86-64.so.2 "$r/lib64/"
zstd -dc "$(/usr/sbin/modinfo -n qrtr)" > "$r/qrtr.ko"
runlib=$stage/armrun/lib/aarch64-linux-gnu
mkdir -p "$runlib" "$stage/b-fixed"
cp -L "$lib/ld-linux-aarch64.so.1" "$stage/armrun/lib/"
qemu-aarch64 -L "$root" -E LD_TRACE_LOADED_OBJECTS=1 -E LD_LIBRARY_PATH="$w/bundle/base" bundle/ssc-ab | \
    awk '/=> \// && $1 != "libssc.so.2" {print $1}' | while read -r so; do cp -L "$lib/$so" "$runlib/"; done
cp -a bundle "$stage/"
cp -a b-fixed/mocking "$stage/b-fixed/"
if [[ ${2:-} == --retry-only ]]; then
    aarch64-linux-gnu-gcc -O2 -Wall -Wextra -Werror -Ifixed/src -I"$root/usr/include/glib-2.0" \
        -I"$lib/glib-2.0/include" -I"$root/usr/include" "-Wl,-rpath-link,$lib" \
        "$sc/retry.c" bundle/base/libssc.so.2 "${libs[@]}" -o "$stage/retry-probe"
    cp "$sc/retry-guest.sh" "$stage/native.sh"
else
    cp "$sc/guest.sh" "$stage/native.sh"
fi
cp "$sc/../libssc-disable-main-20261228/init.sh" "$r/init"
chmod +x "$r/init"
printf '%s\n' "$w" > "$r/dir"
(cd "$r"; find . -print0 | cpio -o -0 -H newc --quiet | zstd -T2 -1 -q -o ../vm.zst)
timeout 140 qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 2 -m 1536 \
    -nodefaults -nic none -no-reboot -display none -serial stdio \
    -kernel "kernel/boot/vmlinuz-$release" -initrd vm.zst \
    -append 'console=ttyS0 quiet panic=-1 loglevel=3' < /dev/null | tr -d '\r' | tee serial.txt
grep -qx 'JOB_RC=0' serial.txt
if [[ ${2:-} == --retry-only ]]; then
    grep -qx 'RETRY_PASS=30' serial.txt
    mkdir "$out"
    cp serial.txt "$out/"
    exit 0
fi
grep -qx 'MATRIX_PASS=16' serial.txt
mkdir "$out"
cp -a bundle serial.txt "$out/"
