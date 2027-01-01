#!/bin/bash
# Native GTK4 + emulated Phoc/Stevia in a throwaway seat, no host input or bus.
# A = unmodified, B = state-only commit control, C = queue_draw control.
# A startup timeout is a failure even if all surface cases match.
set -euo pipefail
mode=${1:-quick}
arm=${2:-A}
[[ $# -le 2 && $mode =~ ^(quick|full|startup)$ && $arm =~ ^[ABC]$ ]] || {
    echo 'usage: test-d02-surface.sh [quick|full|startup] [A|B|C]' >&2
    exit 64
}
here=$(cd -- "$(dirname -- "$0")" && pwd -P)
cache=${STEVIA_FIXTURE:-$here/../../cache/build/stevia-353-20261229}
sys=${SYSROOT:-/opt/elden/arm64-sid}
prefix=${UMOCKDEV_PREFIX:-/usr}
mock=$prefix/lib/x86_64-linux-gnu
[[ -x $prefix/bin/evtest && -r $mock/libumockdev.so.0 && -r $mock/libumockdev-preload.so.0 &&
    -r $mock/girepository-1.0/UMockdev-1.0.typelib ]] || {
    echo 'need amd64 evtest, umockdev, libumockdev0 and gir1.2-umockdev-1.0 under UMOCKDEV_PREFIX' >&2
    exit 69
}
[[ $(uname -m) == x86_64 && $EUID != 0 ]]
case "$arm" in
    A) sha=9c260d4143aacf68bdd193c4fbdad7a3b2e2cd53e0e242a5427f6cfa63002412 ;;
    B) sha=12b74bb716e582a3957b6074a6f59604563b482c3bba4591853d68dcb4ab7d94 ;;
    C) sha=cdacaa47782b1223e31b68b6adebc6a15711193e72a2ab0a0428e8a03badf86c ;;
esac
( cd "$cache"; sha256sum -c - <<SHA
0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882  root/usr/bin/phoc
f3f7eaca851478452216b18238b15aa615f536b71082b76011438a30c9b46c0a  root/usr/bin/wlr-randr
$sha  build-$arm/src/phosh-osk-stevia
3b782f270552176faca6ddd30a85be7c96ef4e9379723c1084e08691fa558103  build-$arm/data/gschemas.compiled
e965d735148dbd85e193d3261a2391c99b6bc25e5c98fa7b986ac1e722ead96b  click
SHA
)
timer=$(command -v gnutimeout || command -v timeout)
[[ $($timer --version) == 'timeout (GNU coreutils) '* ]]
ulimit -c 0
exec "$timer" -k 5 240 bwrap --unshare-all --die-with-parent --new-session --clearenv --cap-drop ALL \
    --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin \
    --ro-bind /etc/fonts /etc/fonts --ro-bind /etc/passwd /etc/passwd --ro-bind /etc/group /etc/group \
    --ro-bind "$sys/usr/lib" /arm/usr/lib --symlink usr/lib /arm/lib --ro-bind "$sys/usr/share" /arm/usr/share \
    --ro-bind "$cache/root/usr/bin/phoc" /test/phoc --ro-bind "$cache/root/usr/bin/wlr-randr" /test/wlr-randr \
    --ro-bind "$cache/root/usr/share" /test/share --ro-bind "$cache/click" /test/click \
    --ro-bind "$cache/build-$arm/src/phosh-osk-stevia" /test/phosh-osk-stevia \
    --ro-bind "$cache/build-$arm/data/gschemas.compiled" /test/schema/gschemas.compiled \
    --ro-bind "$here/d02-surface.py" /test/d02-surface.py --ro-bind "$here/d02-touch.py" /test/d02-touch.py \
    --ro-bind "$here/test-d02-surface.py" /test/test-d02-surface.py \
    --ro-bind "$here/test-d02-evtest.py" /test/test-d02-evtest.py --ro-bind "$here/test-d02-touch.py" /test/test-d02-touch.py \
    --ro-bind "$prefix/bin/evtest" /test/evtest --ro-bind "$timer" /test/timer \
    --ro-bind "$mock/libumockdev.so.0" /test/libumockdev.so.0 --ro-bind "$mock/libumockdev-preload.so.0" /test/preload.so \
    --ro-bind "$mock/girepository-1.0/UMockdev-1.0.typelib" /test/UMockdev-1.0.typelib \
    --setenv GI_TYPELIB_PATH /test --setenv LD_LIBRARY_PATH /test \
    --tmpfs /usr/share/dbus-1/services --dev /dev --proc /proc --tmpfs /tmp --chdir /tmp --setenv PATH /usr/bin:/bin --setenv LANG C.UTF-8 \
    --setenv HOME /tmp --setenv XDG_RUNTIME_DIR /tmp/d02 --setenv DBUS_SYSTEM_BUS_ADDRESS unix:path=/tmp/none \
    --setenv XDG_DATA_DIRS /test/share:/arm/usr/share:/usr/share --setenv GSETTINGS_BACKEND keyfile \
    --setenv GIO_USE_VFS local --setenv GTK_A11Y none --setenv NO_AT_BRIDGE 1 --setenv GDK_BACKEND wayland \
    --setenv GSK_RENDERER cairo --setenv WLR_RENDERER pixman --setenv WLR_BACKENDS headless \
    --setenv WLR_HEADLESS_OUTPUTS 1 --setenv WAYLAND_DISPLAY inner \
    bash -ec 'mkdir -m 700 /tmp/d02; exec dbus-run-session -- python3 -IB /test/test-d02-surface.py "$@"' -- "$mode" "$arm"
