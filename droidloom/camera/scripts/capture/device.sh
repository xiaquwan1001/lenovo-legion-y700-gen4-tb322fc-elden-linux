#!/bin/sh
# Run via run.sh. No host permission changes, cell restart or photo files.
set -eu
cd "$(dirname "$0")"
case "$PWD" in /tmp/elden-preview.????????) ;; *) exit 2 ;; esac
pkg=org.elden.webcamcheck
serial=${CELL_SERIAL:-$(adb devices | awk '$2=="device" {print $1}')}
case "$serial" in ''|*[!0-9.:]*) echo 'Require one TCP cell' >&2; exit 1 ;; esac
adb_cell() { timeout 12 adb -s "$serial" "$@"; }
cell() { adb_cell shell "$@"; }
absent() {
    packages=$(cell pm list packages -u "$pkg") || return 1
    [ -z "$packages" ]
}
idle() {
    cell dumpsys activity activities | grep -Eq 'topResumedActivity=.* com[.]android[.]droidloom[.]home/' &&
    cell dumpsys media.camera | grep -A1 '^Active Camera Clients:' | grep -Fxq '[]'
}
# Match an active link to the broker's stream by node ID, not by sensor
# numbering. Do not retain a dump of the rest of the desktop graph.
uid=$(ps -eo uid=,comm= | awk '$2=="phosh" {print $1}')
case "$uid" in ''|0|*[!0-9]*) exit 1 ;; esac
link_source() {
    setpriv --reuid="$uid" --regid="$(id -g "$uid")" --init-groups \
        env XDG_RUNTIME_DIR="/run/user/$uid" timeout 3 pw-dump | python3 -c '
import json, sys
objects = json.load(sys.stdin)
nodes = {x["id"]: x["info"]["props"] for x in objects if x["type"] == "PipeWire:Interface:Node"}
for x in objects:
    if x["type"] != "PipeWire:Interface:Link":
        continue
    link = x["info"]
    target = nodes.get(link["input-node-id"], {})
    if link["state"] == "active" and target.get("node.name") == "droidloom-camera":
        source = nodes[link["output-node-id"]]
        if source.get("device.api") == "libcamera":
            print(source["api.libcamera.location"].capitalize())'
}
# Refuse to interrupt another app, touch an existing test install or turn on
# the host panel. Android inside the cell must already be awake.
[ "$(cell getprop sys.boot_completed)" = 1 ]
case "$(cell getprop ro.product.name)" in droidloom_*) ;; *) exit 1 ;; esac
[ "$(cell am get-current-user)" = 0 ]
cell dumpsys power | grep -Fq 'mWakefulness=Awake'
[ "$(head -1 /sys/class/drm/card*-DSI-1/dpms)" = Off ]
idle; absent
[ ! -f /usr/share/dbus-1/system-services/org.braun.service ]
echo 'braun_service_file=absent'
pid=$(ps -eo pid=,comm= | awk '$2=="broker" {print $1}')
case "$pid" in ''|*[!0-9]*) exit 1 ;; esac
verify() {
    printf '%s  /proc/%s/exe\n' "$1" "$pid" | sha256sum -c - &&
    [ "$(head -1 /sys/class/drm/card*-DSI-1/dpms)" = Off ]
}
verify "$1"
echo "utc=$(date -u +%FT%TZ) broker_sha=$1 api=$(cell getprop ro.build.version.sdk)"
dpkg-query -W pipewire 'libcamera[0-9]*' libspa-0.2-libcamera xdg-desktop-portal | awk 'NF==2'
cell dumpsys media.camera | grep -E '^Number of camera devices|^    Facing:'
installed=0
cleanup() {
    rc=$?
    trap - EXIT INT TERM HUP
    if [ "$installed" = 1 ]; then
        cell am force-stop "$pkg" || rc=1
        adb_cell uninstall "$pkg" || rc=1
    fi
    sleep 1
    absent && idle && verify "$1" || exit 1
    echo 'package_absent=yes android_home=yes active_clients=0 same_broker=yes dpms=Off'
    if [ "$rc" = 0 ]; then echo 'result=PASS'; fi
    exit "$rc"
}
trap 'cleanup "$1"' EXIT
trap 'exit 1' INT TERM HUP
adb_cell install --no-incremental -R -t -g --user 0 check.apk
installed=1
for round in 1 2; do
    for lens in Back Front; do
        run="${PWD##*.}_${round}_$lens"
        idle
        cell am start -W -n "$pkg/.Check" --es run "$run" --es lens "$lens" > launch.log
        grep -qx 'Status: ok' launch.log || { head -10 launch.log; exit 1; }
        source=
        for _ in 1 2 3 4 5 6 7 8 9 10; do
            source=$(link_source)
            [ -z "$source" ] || break
            sleep 0.1
        done
        deadline=$(( $(date +%s) + 25 ))
        result=
        while [ "$(date +%s)" -lt "$deadline" ]; do
            sleep 1
            result=$(cell logcat -d -v raw -s EldenCamCheck:I | grep "^$run " || :)
            [ -z "$result" ] || break
        done
        echo "round=$round libcamera_source=$source $result"
        [ "$source" = "$lens" ]
        [ "$(printf '%s\n' "$result" | wc -l)" = 1 ]
        printf '%s\n' "$result" | grep -Eq "^$run lens=$lens updates=[1-9][0-9]+ PASS preview=640x480 jpeg=640x480$"
        sleep 1
    done
done
