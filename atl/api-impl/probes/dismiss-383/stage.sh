#!/bin/sh
# Run once from an isolated root-owned /tmp directory containing headless.sh,
# api-impl.jar and probe.apk. The host owns cleanup and the lease.
set -eu
umask 077
[ "$(id -u)" = 0 ] || exit 64
case "$PWD" in /tmp/d383.????????????) ;; *) exit 64 ;; esac
[ "$(stat -c '%u:%a' .)" = 0:700 ] || exit 64
[ "$(head -n1 /proc/sys/kernel/random/boot_id)" = "$1" ] || exit 65
uid=$(ps -eo uid=,comm= | awk '$2 == "phoc" {print $1}')
case "$uid" in ''|0|*[!0-9]*) exit 65 ;; esac
socket=/run/user/$uid/wayland-0
[ -S "$socket" ] && [ "$(stat -c %u "$socket")" = "$uid" ] || exit 65
user=$(id -nu "$uid")
[ "$(id -u "$user")" = "$uid" ] || exit 65
impl=/opt/atl-arm64/lib/aarch64-linux-gnu/java/dex/android_translation_layer
printf '%s  %s\n' 0312a9769f2e5406fb001e441776d195d999152e3a5201a98b27d746fc8ea503 api-impl.jar \
    "$2" probe.apk "$3" headless.sh | sha256sum -c -
[ -r "$impl/framework-res.apk" ] && [ -r "$impl/natives/libtranslation_layer_main.so" ] || exit 65
mkdir -p res/framework-res work/run
ln -s "$impl/framework-res.apk" res/framework-res/
for file in "$impl"/natives/*.so "$impl/ghax.jar" "$impl/gstub.jar"; do
    [ -r "$file" ] || exit 65
    ln -s "$file" .
done
chmod 755 res res/framework-res
chmod 644 headless.sh api-impl.jar probe.apk
chown "$uid" work work/run
chmod 711 .
# No production session bus, HOME, real Wayland socket or WebView.
timeout -k 4 52 runuser -u "$user" -- env -i PATH=/usr/bin:/bin USER="$user" \
    HOME="$PWD/work" XDG_RUNTIME_DIR="$PWD/work/run" TMPDIR="$PWD/work" \
    dbus-run-session -- sh ./headless.sh
