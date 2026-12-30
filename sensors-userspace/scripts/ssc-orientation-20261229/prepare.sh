#!/bin/bash
# Host-only：交叉编译带 SUIDRESP/ATTRPROBE 只读打印的 libssc 与 probe-orient。
# 不访问设备、不安装、不改服务。产物落新目录（已有则拒绝覆盖）。
# 用法：bash prepare.sh <新输出目录>
# 可覆盖：LIBSSC_SRC（upstream 源树，默认 /tmp/libssc-message130）、
#         QEMU_SYSROOT（默认 /opt/elden/arm64-trixie）、PROTOC_GEN_C_DIR（默认 /tmp/b34-fix/hostbin/usr/bin）
set -euo pipefail
export LC_ALL=C.UTF-8
sc=$(cd "$(dirname "$0")" && pwd)
src=${LIBSSC_SRC:-/tmp/libssc-message130}
sysroot=$(realpath "${QEMU_SYSROOT:-/opt/elden/arm64-trixie}")
protoc_dir=${PROTOC_GEN_C_DIR:-/tmp/b34-fix/hostbin/usr/bin}
out=$(realpath -m "${1:?new output directory}")
[[ ! -e $out ]] || { echo "refuse to overwrite $out" >&2; exit 1; }
[[ -d $src/src && -x $protoc_dir/protoc-gen-c ]] || { echo "missing src/protoc" >&2; exit 1; }
lib=$sysroot/usr/lib/aarch64-linux-gnu
w=$(mktemp -d /tmp/ssc-orient-build.XXXXXXXX)
trap 'rm -rf -- "$w"' EXIT
export PATH="$protoc_dir:$PATH"
unset PKG_CONFIG_PATH

cp -a "$src" "$w/src"
rm -rf "$w/src/.git"
patch -p1 --forward --batch -d "$w/src" < "$sc/suid-attr-dump.patch"

cat > "$w/cross.ini" <<EOF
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
sys_root = '$sysroot'
pkg_config_libdir = '$lib/pkgconfig:$sysroot/usr/share/pkgconfig'
EOF

export CFLAGS="-O2 -g -fstack-protector-strong"
export LDFLAGS="-Wl,-z,relro -Wl,-z,now"
meson setup "$w/build" "$w/src" --cross-file "$w/cross.ini" \
    --prefix=/usr --libdir=lib/aarch64-linux-gnu --buildtype=plain > "$w/build.log" \
    || { tail -40 "$w/build.log"; exit 1; }
ninja -C "$w/build" >> "$w/build.log" || { tail -40 "$w/build.log"; exit 1; }
libso=$(find "$w/build" -name 'libssc.so.2*' -type f | head -n1)
[[ -n $libso ]] || { echo "libssc.so.2 not built" >&2; exit 1; }

cc=(aarch64-linux-gnu-gcc -O2 -Wall -Wextra -Werror -I"$w/src/src" -I"$w/build/data"
    -I"$sysroot/usr/include/glib-2.0" -I"$lib/glib-2.0/include" -I"$sysroot/usr/include"
    "-Wl,-rpath-link,$lib" "$sc/probe-orient.c")
libs=("$lib"/lib{qmi-glib,glib-2.0,gobject-2.0,gio-2.0}.so)
"${cc[@]}" "$libso" "${libs[@]}" -o "$w/probe-orient"

mkdir -p "$out"
aarch64-linux-gnu-strip --strip-unneeded -o "$out/libssc.so.2" "$libso"
cp "$w/probe-orient" "$out/probe-orient"
cp "$sc/device-run.sh" "$out/device-run.sh"
chmod 755 "$out/libssc.so.2" "$out/probe-orient" "$out/device-run.sh"
(cd "$out" && sha256sum libssc.so.2 probe-orient device-run.sh > SHA256SUMS)
cat "$out/SHA256SUMS"
echo "PREPARE_OK=$out"
