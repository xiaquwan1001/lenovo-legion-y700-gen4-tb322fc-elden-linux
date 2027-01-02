#!/bin/bash
# x86_64 only. Use a new private directory inside a trace build. stdout = receipt.
set -euo pipefail
umask 077
ulimit -c 0
[[ $# = 2 && $(uname -m) = x86_64 && $EUID != 0 ]] || {
    echo "usage (host user): $0 ATL_PREFIX BUILD" >&2; exit 64;
}
here=$(dirname "$(realpath "$0")")
prefix=$(realpath "$1")
lib=$prefix/lib/x86_64-linux-gnu
impl=$lib/java/dex/android_translation_layer
cd "$2"
mkdir x86
cd x86
mkdir -p res/framework-res home/run home/tmp home/data
ln -s ../api-impl.jar ../probe.apk "$impl/ghax.jar" "$impl/gstub.jar" "$impl/natives/libtranslation_layer_main.so" .
ln -s "$impl/framework-res.apk" res/framework-res/
sha256sum api-impl.jar probe.apk "$prefix/bin/android-translation-layer" libtranslation_layer_main.so >&2
# Do not mix output from session services (e.g. SpiRegistry) with the ATL receipt.
env -i PATH=/usr/bin:/bin LC_ALL=C.UTF-8 HOME="$PWD/home" XDG_RUNTIME_DIR="$PWD/home/run" \
    TMPDIR="$PWD/home/tmp" ANDROID_APP_DATA_DIR="$PWD/home/data" GTK_A11Y=none \
    LIBGL_ALWAYS_SOFTWARE=1 GIO_USE_VFS=local GSETTINGS_BACKEND=memory \
    xvfb-run -a -s '-screen 0 1024x640x24 -nolisten tcp' dbus-run-session -- \
    sh -s -- "$prefix/bin/android-translation-layer" "$lib:$lib/art:$prefix/lib:$impl/natives" >session.log 2>&1 <<'SH'
set -eu
# Disable C stdout buffering so the unmodified GTK marker stays inside its Java bracket.
: >atl.log
timeout -k 2 25 env RUN_FROM_BUILDDIR=1 GDK_BACKEND=x11 GSK_RENDERER=cairo LD_LIBRARY_PATH="$2" \
    stdbuf -o0 "$1" "$PWD/probe.apk" >atl.log 2>&1 &
pid=$!
stop() { kill "$pid" 2>/dev/null || :; wait "$pid" 2>/dev/null || :; }
trap stop EXIT
trap 'exit 70' HUP INT TERM
i=0
while ! grep -aqE '^T383 3 [0-9]+ end$' atl.log; do
    i=$((i+1)); [ "$i" -lt 80 ] && kill -0 "$pid" || exit 66
    sleep .25
done
sleep 1
kill -0 "$pid" || exit 67
SH
LC_ALL=C awk -f "$here/collect.awk" atl.log
