#!/bin/bash
# Stevia !353: build three pristine archive exports; no checkout/install on the host.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
stevia=$(realpath "$here/../..")
src=$(realpath "${1:?usage: build.sh STEVIA_GIT WORKDIR}")
w=$(realpath -m "${2:?missing scratch directory}")
sys=$(realpath "${SYSROOT:-/opt/elden/arm64-sid}")
base=cd4d168b00187bdbc9cb702b6e3ee04ff9c53765
mr=f91a0df0063883fe1d0ccd9f719870d5aec75895
manifest="$stevia/reports/artifacts/stevia-353-host-20261229/debs.sha256"
patch="$stevia/patches/stevia-353-queue-draw-20261229/queue-draw.patch"
[[ $(git -C "$src" rev-parse "$mr^") == "$base" ]]
[[ $(git -C "$src" diff --name-only "$base" "$mr") == src/contrib/layersurface.c ]]
mkdir -p "$w"/{root,deb,home,logs,links}
cd "$w"
while read -r hash path; do
    file="deb/${path##*/}"
    if [ ! -f "$file" ]; then
        curl -q -fsSL --max-time 60 "${MIRROR:-https://mirrors.ustc.edu.cn/debian}/$path" -o "$file.part"
        mv "$file.part" "$file"
    fi
    echo "$hash  $file" | sha256sum -c -
    dpkg-deb -x "$file" root
done < "$manifest"
lib=usr/lib/aarch64-linux-gnu
for so in libgstapp-1.0 libgstbase-1.0 libgstreamer-1.0 libhunspell-1.7; do
    ln -sfn "$sys/$lib/$so.so.0" "links/$so.so"
done
# PKG_CONFIG_SYSROOT_DIR would also add nonexistent $sys/usr/include paths.
# Their real locations are already supplied by the compiler arguments below.
for pc in gstreamer-1.0 gstreamer-base-1.0 gstreamer-app-1.0 hunspell; do
    file="root/$lib/pkgconfig/$pc.pc"
    awk '!/^Cflags:/' "$file" > "$file.tmp"
    mv "$file.tmp" "$file"
done
glib-compile-schemas --strict root/usr/share/glib-2.0/schemas
# Supply only the missing -dev headers, .pc and unversioned links. All .so.0
# including those used under QEMU come from the same sid sysroot.
printf '%s\n' "[binaries]" \
    "c = ['aarch64-linux-gnu-gcc', '--sysroot=$sys', '-I$w/root/usr/include/gstreamer-1.0', '-I$w/root/usr/include/hunspell', '-L$w/links']" \
    "ar = 'aarch64-linux-gnu-ar'" "strip = 'aarch64-linux-gnu-strip'" \
    "pkg-config = 'pkg-config'" "exe_wrapper = ['qemu-aarch64', '-L', '$sys']" \
    "[host_machine]" "system = 'linux'" "cpu_family = 'aarch64'" "cpu = 'aarch64'" "endian = 'little'" \
    "[properties]" "needs_exe_wrapper = true" \
    "pkg_config_libdir = '$w/root/$lib/pkgconfig:$sys/$lib/pkgconfig:$sys/usr/share/pkgconfig'" \
    "sys_root = '$sys'" > cross.ini
{
    echo "main=$base mr=$mr"; meson --version; ninja --version
    aarch64-linux-gnu-gcc --version; qemu-aarch64 --version
    dpkg-query --admindir="$sys/var/lib/dpkg" -W libgtk-3-0t64 libwayland-client0 libgstreamer1.0-0 libhunspell-1.7-0
    sha256sum root/usr/bin/{phoc,wlr-randr}
    git -C "$src" diff --stat "$base" "$mr"
} > logs/build.txt
clean=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8 HOME="$w/home" XDG_DATA_DIRS="$sys/usr/share:/usr/share")
for arm in A B C; do
    tree=$base; if [[ $arm == B ]]; then tree=$mr; fi
    mkdir "$arm"
    git -C "$src" archive "$tree" | tar -x -C "$arm"
    if [[ $arm == C ]]; then
        patch --batch --fuzz=0 -p1 -d C < "$patch"
        diff -r A C > logs/C.diff || [[ $? == 1 ]]
        [[ $(grep '^>' logs/C.diff) == '>   gtk_widget_queue_draw (GTK_WIDGET (self));' ]]
        if grep -qE '^<|^Only in' logs/C.diff; then exit 1; fi
    fi
    "${clean[@]}" meson setup "build-$arm" "$arm" --cross-file "$w/cross.ini" --wrap-mode=nofallback -Dtests=true > "logs/$arm.setup" 2>&1
    "${clean[@]}" ninja -C "build-$arm" -j "${JOBS:-8}" > "logs/$arm.ninja" 2>&1
    printf '%s: warnings=%s
' "$arm" "$(grep -c 'warning:' "logs/$arm.ninja" || :)" >> logs/build.txt
    bin=build-$arm/src/phosh-osk-stevia
    sha256sum "$arm/src/contrib/layersurface.c" "$bin" >> logs/build.txt
    aarch64-linux-gnu-objdump -d --disassemble=layer_surface_configure "$bin" > "logs/$arm.asm"
    grep -E 'bl[[:space:]]' "logs/$arm.asm" >> logs/build.txt
    "${clean[@]}" xvfb-run -a meson test -C "build-$arm" --no-rebuild --print-errorlogs 2>&1 | tee "logs/$arm.test"
done
grep -q '<gtk_widget_queue_draw@plt>' logs/C.asm
if grep -q 'wl_surface_commit' logs/C.asm; then exit 1; fi
