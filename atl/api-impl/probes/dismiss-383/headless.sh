#!/bin/sh
# On device, run as a normal user under a private dbus-run-session in a new
# directory containing probe.apk and api-impl.jar. No install or screen input.
set -eu
umask 077
# dash on the target supports the core-size limit. Fail closed elsewhere.
# shellcheck disable=SC3045
ulimit -c 0
[ "$(id -u)" -ne 0 ] && [ "$HOME" = "$PWD/work" ] || exit 64
[ "$XDG_RUNTIME_DIR" = "$HOME/run" ] && [ -d "$XDG_RUNTIME_DIR" ] || exit 64
prefix=/opt/atl-arm64
lib=$prefix/lib/aarch64-linux-gnu
impl=$lib/java/dex/android_translation_layer
export TMPDIR="$HOME/tmp" ANDROID_APP_DATA_DIR="$HOME/data" WAYLAND_DISPLAY=probe
mkdir "$TMPDIR" "$ANDROID_APP_DATA_DIR"
[ -f ./api-impl.jar ] && [ -f ./probe.apk ] || exit 65
[ -r ./res/framework-res/framework-res.apk ] && [ -r ./libtranslation_layer_main.so ] || exit 65
# Both commands are our own bounded children; never search by name to kill.
wp=''
ap=''
stop() {
    for p in "$ap" "$wp"; do
        [ -n "$p" ] || continue
        kill "$p" 2>/dev/null || :
        wait "$p" 2>/dev/null || :
    done
}
trap stop EXIT
trap 'exit 70' HUP TERM INT
timeout -k 2 46 weston --no-config --backend=headless --socket=probe --width=1024 --height=640 \
    --log="$HOME/weston.log" >"$HOME/weston.out" 2>&1 &
wp=$!
i=0
while [ ! -S "$XDG_RUNTIME_DIR/probe" ]; do
    i=$((i+1)); [ "$i" -lt 50 ] && kill -0 "$wp" || exit 66
    sleep .1
done
log=$HOME/atl.log
timeout -k 2 35 env RUN_FROM_BUILDDIR=1 GDK_BACKEND=wayland GSK_RENDERER=cairo GTK_A11Y=none \
    LD_LIBRARY_PATH="$lib:$prefix/lib/art:$prefix/lib:$impl/natives" \
    "$prefix/bin/android-translation-layer" "$PWD/probe.apk" >"$log" 2>&1 &
ap=$!
i=0
while [ "$i" -lt 120 ] && kill -0 "$ap" 2>/dev/null; do
    if grep -aq 'D383 end' "$log"; then sleep 1; break; fi
    i=$((i+1)); sleep .25
done
# Stop the two children before counting, so late duplicates are not dropped.
alive=0
if kill -0 "$wp" && kill -0 "$ap"; then alive=1; fi
stop
wp=''
ap=''
# Only print test markers and counts. Do not include arbitrary log lines.
tr -d '\000' < "$log" | awk '
    /D383 / { print substr($0, index($0, "D383 ")) }
    /showing the Dialog/ { shows++ }
    /dismissing the Dialog/ { dismisses++ }
    /JNI DETECTED|NoSuchMethod|Fatal signal|SIGABRT|SIGSEGV|Exception in thread/ { fatal++ }
    /[Ee]rror|Exception|FATAL|Fatal|failed|not found/ { diagnostics++ }
    END { printf "show=%d dismiss_call=%d fatal=%d diagnostics=%d\n", shows, dismisses, fatal, diagnostics }
'
[ "$alive" = 1 ] || exit 67
grep -aq 'D383 end' "$log" || exit 68
if grep -aqE 'JNI DETECTED|NoSuchMethod|Fatal signal|SIGABRT|SIGSEGV|Exception in thread' "$log"; then exit 69; fi
