#!/usr/bin/env bash
# Replay the disable-response PR on current upstream main in a private QRTR kernel.
# No test process runs on the host QRTR bus. Base = current main 3b90734 (PR #143 merged).
set -euo pipefail
export LC_ALL=C.UTF-8
here=$(cd "$(dirname "$0")" && pwd)
patches=$(realpath "$here/../../patches")
base=3b90734dfee3207632d0450d044b8e5aecd4a4c9
src=$(realpath "${LIBSSC_SRC:?path to a local upstream libssc git clone}")
if [[ $# != 1 || ( $1 != --check && $1 != --vm ) ]]; then
    echo "Usage: LIBSSC_SRC=... $0 --check|--vm" >&2; exit 2
fi
work=$(mktemp -d /tmp/ssc-pr-replay.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
git -c advice.detachedHead=false clone -qn --no-local "$src" tree
git -C tree checkout -q --detach "$base"
show_tree() {
    local actual
    actual=$(git -C tree write-tree)
    echo "$1 tree=$actual"
    [[ $actual == "$2" ]]
}
apply_series() {
    git -C tree apply --index --whitespace=error "$patches/$1"/000[12]-*.patch
    git -C tree diff --cached --check
}
# main == old PR #143 head; patched == old COMBINED tree
show_tree BASE f8e89df64c486545214fae8f081d0e65019cda0b
cp -a tree base
apply_series libssc-disable-main-20261228
show_tree PATCHED 27384e1ae9d934116c249bb1c8ab3f48f898f819
mv tree fixed
cp -a base tree
[[ $1 == --vm ]] || exit 0

: "${SSC_DEBS:?absolute directory with local host dev packages (see report)}"
[[ $SSC_DEBS == /* && -w /dev/kvm ]]
release=$(uname -r)
image=(/var/cache/apt/archives/linux-image-"$release"_*.deb)
dpkg-deb -x "${SSC_KERNEL_DEB:-${image[0]}}" kernel
for name in libqmi-glib-dev libmbim-glib-dev libqrtr-glib-dev libprotobuf-c-dev libqrtr1 protobuf-c-compiler; do
    files=("$SSC_DEBS/${name}_"*_amd64.deb)
    [[ ${#files[@]} == 1 ]] || { echo "Multiple versions of $name" >&2; exit 1; }
    dpkg-deb -x "${files[0]}" deps
done
archlib=usr/lib/x86_64-linux-gnu
mkdir pc
for f in "deps/$archlib/pkgconfig"/*.pc; do
    awk -v root="$PWD/deps/usr" '/^prefix=/{print "prefix=" root;next}1' "$f" > "pc/${f##*/}"
done
for f in "deps/$archlib"/*.so; do
    if [[ -L $f && ! -e $f ]]; then
        soname=$(readlink "$f")
        cp -L "/$archlib/$soname" "deps/$archlib/"
    fi
done
export PATH="$PWD/deps/usr/bin:/usr/bin:/bin"
export PKG_CONFIG_PATH="$PWD/pc"
build() {
    local dest=$1 from=$2; shift 2
    if ! (meson setup "$dest" "$from" "$@" && meson compile -C "$dest" -j 3) > "$dest.log" 2>&1; then
        tail -30 "$dest.log" >&2; exit 1
    fi
    echo "BUILD $dest"
    grep -Ei 'dependency (glib-2.0|qmi-glib|libprotobuf-c) found|werror *:|b_sanitize *:' "$dest.log"
    sha256sum "$dest/src/libssc.so.2"
}
build b0 base
build n fixed -Dwerror=true
build san fixed -Db_sanitize=address,undefined -Doptimization=1
compare_exports() {
    for b in "$1" "$2"; do
        nm -D --defined-only "$b/src/libssc.so.2" | awk '{print $2,$3}' | sort > "$b.symbols"
    done
    cmp "$1.symbols" "$2.symbols"
    echo "exports match $1 $2: $(wc -l < "$1.symbols") entries"
}
compare_exports b0 n

r=$work/ram
stage=$r$work
mkdir -p "$r"/{bin,dev,sys,proc,tmp,run,root,etc,usr/bin,lib64} "$stage" "$r/$archlib"
ln -s usr/lib "$r/lib"
cp /usr/bin/busybox "$r/bin/"
ln -s busybox "$r/bin/sh"
ln -s /bin/busybox "$r/usr/bin/env"
py=$(basename "$(readlink -f /usr/bin/python3)")
cp /usr/bin/{meson,"$py"} "$r/usr/bin/"
ln -s "$py" "$r/usr/bin/python3"
cp -a --parents "/usr/lib/$py" /usr/lib/python3/dist-packages/{google,gi,mesonbuild,packaging} "/$archlib/girepository-1.0" "$r/"
cp -L deps/$archlib/libqrtr.so.1 "$r/$archlib/"
ldd "/usr/bin/$py" "/usr/lib/$py"/lib-dynload/*.so /usr/lib/python3/dist-packages/gi/*.so \
    n/tests/tests-disable-response san/tests/tests-disable-response | \
    awk '/=> \// {print $3}' | sort -u | while read -r f; do cp -L --parents "$f" "$r/"; done
cp -L /lib64/ld-linux-x86-64.so.2 "$r/lib64/"
cp -L /$archlib/{libqmi-glib.so.5,libqrtr-glib.so.0,libmbim-glib.so.4,libprotobuf-c.so.1} "$r/$archlib/"
zstd -dc "$(/usr/sbin/modinfo -n qrtr)" > "$r/qrtr.ko"
printf 'root:x:0:0:root:/root:/bin/sh\n' > "$r/etc/passwd"
cp -a b0 n san "$stage/"
cp "$here/native.sh" "$stage/"

if [[ -n ${QEMU_SYSROOT:-} ]]; then
    [[ $QEMU_SYSROOT == /* ]]
    ln -s "$QEMU_SYSROOT" sysroot
    root=$work/sysroot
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
    build a fixed --cross-file arm.ini -Dwerror=true
    build b0arm base --cross-file arm.ini
    compare_exports b0arm a
    cp /usr/bin/qemu-aarch64 "$r/usr/bin/"
    runlib=$stage/armrun/lib/aarch64-linux-gnu
    mkdir -p "$runlib"
    cp -L "$lib/ld-linux-aarch64.so.1" "$stage/armrun/lib/"
    qemu-aarch64 -L "$root" -E LD_TRACE_LOADED_OBJECTS=1 -E LD_LIBRARY_PATH="$work/a/src" a/tests/tests-disable-response | \
        awk '/=> \// && $1 != "libssc.so.2" {print $1}' | while read -r so; do cp -L "$lib/$so" "$runlib/"; done
    cp -a a b0arm "$stage/"
    cp "$here/arm.sh" "$stage/"
fi
cp "$here/init.sh" "$r/init"
chmod +x "$r/init"
printf '%s\n' "$work" > "$r/dir"
(cd "$r"; find . -print0 | cpio -o -0 -H newc --quiet | zstd -T2 -1 -q -o ../vm.zst)
timeout 280 qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 2 -m 1536 \
    -nodefaults -nic none -no-reboot -display none -serial stdio \
    -kernel "kernel/boot/vmlinuz-$release" -initrd vm.zst \
    -append 'console=ttyS0 quiet panic=-1 loglevel=3' < /dev/null | tr -d '\r' | tee serial.txt
grep -qx 'JOB_RC=0' serial.txt
