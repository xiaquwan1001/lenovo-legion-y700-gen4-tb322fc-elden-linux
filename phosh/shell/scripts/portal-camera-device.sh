#!/bin/sh
# Linux DUT, root, invoked via portal-camera-window.sh in a private /tmp directory.
# Never edit or revoke a desktop camera grant. Run the real XDP, GTK and store on
# a private session bus. Only the test broker receives its address and config.
set -eu
umask 077
cd "$(dirname "$0")"
case "$PWD" in /tmp/portal-camera.????????) ;; *) exit 2 ;; esac
uid=$(ps -eo uid=,comm= | awk '$2=="phosh" {print $1}')
case "$uid" in *[!0-9]*|''|0) echo 'Expected one phosh user' >&2; exit 1 ;; esac
home=$(getent passwd "$uid" | cut -d: -f6)
run=/run/user/$uid
[ -d "$home/.config/droidloom" ] && [ -S "$run/bus" ] || exit 1
unit=${PWD##*/}
lab=$run/$unit
addr=unix:path=$lab/bus
broker=droidloom-devices.service
units=$run/systemd/user
drop=$units/$broker.d
override=$drop/$unit.conf
conf=$lab/config/xdg-desktop-portal/phosh-portals.conf
camera=$lab/config/droidloom/camera-v1.json
as_user() {
    setpriv --reuid="$uid" --regid="$(id -g "$uid")" --init-groups env HOME="$home" \
        XDG_RUNTIME_DIR="$run" DBUS_SESSION_BUS_ADDRESS="unix:path=$run/bus" \
        WAYLAND_DISPLAY=wayland-0 "$@"
}
usys() { as_user timeout 90 systemctl --user "$@"; }
private() { as_user env DBUS_SESSION_BUS_ADDRESS="$addr" "$@"; }
bus() { private timeout 10 busctl --address="$addr" "$@"; }
store=org.freedesktop.impl.portal.PermissionStore
obj=/org/freedesktop/impl/portal/PermissionStore
lookup() { bus call "$store" "$obj" "$store" Lookup ss devices camera; }
saver() {
    method=$1; shift
    as_user timeout 8 gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method "org.gnome.ScreenSaver.$method" "$@"
}
front=org.freedesktop.portal.Desktop
gtk=org.freedesktop.impl.portal.desktop.gtk
shell=mobi.phosh.Shell.Portal
owner() { bus call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetNameOwner s "$1" | cut -d '"' -f2; }
serial=${CELL_SERIAL:-10.177.0.2:5555}
cell() { timeout 10 adb -s "$serial" shell "$@" | tr -d '\r'; }
boot() { cell getprop sys.boot_completed; }
read_camera() { cell dumpsys media.camera | grep -E 'Number of camera devices|Number of public camera devices|^Camera [0-9]+|^Device [0-9]+|^    Facing:'; }
absent() { [ ! -e "$1" ] && [ ! -L "$1" ]; }
# The live store may already have a host-wide empty-app-id grant. Snapshot it
# and the actual database, not just List(camera) on the wrong table.
live_snapshot() {
    echo "$boot_id:$uid"
    for f in "$home/.config/xdg-desktop-portal/phosh-portals.conf" "$home/.config/droidloom/camera-v1.json" \
             /usr/share/xdg-desktop-portal/phosh-portals.conf "$home/.local/share/flatpak/db/devices"; do
        if absent "$f"; then echo "absent=$f"; else sha256sum "$f"; fi
    done
    list=$(as_user busctl --user call "$store" "$obj" "$store" List s devices) || return 1
    echo "live.devices=$list"
    case "$list" in *'"camera"'*)
        policy=$(as_user busctl --user call "$store" "$obj" "$store" Lookup ss devices camera) || return 1
        echo "live.devices/camera=$policy" ;; esac
    for name in "$front" "$gtk" "$shell" "$store"; do
        id=$(as_user busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetNameOwner s "$name") || return 1
        echo "live.$name=$id"
    done
}
check_live() { live_snapshot > current; cmp baseline current; echo 'live_unchanged=yes'; }
no_prompt() {
    for name in "$shell" "$gtk"; do
        tree=$(as_user busctl --user tree --list "$name") || return 1
        case "$tree" in */request/*) echo "Busy: $name has a pending request"; return 1 ;; esac
    done
    echo 'live_pending_requests=0'
}
status() {
    echo "boot_completed=$(boot)"; as_user timeout 12 droidloomctl status | tail -1
    echo "system_failed=$(systemctl --failed --no-legend | wc -l) user_failed=$(usys --failed --no-legend | wc -l)"
    echo "screensaver=$(saver GetActive) dpms=$(head -1 /sys/class/drm/card*-DSI-1/dpms)"
    live_snapshot; no_prompt
    if [ -S "$lab/bus" ]; then
        echo "private.xdp=$(owner "$front") private.gtk=$(owner "$gtk")"
        printf 'private.devices/camera='; lookup 2>&1 || :
        bus tree --list "$gtk" | grep '/request/' || :
    fi
    read_camera
}
guard() {
    [ -f baseline ] && [ "$(head -1 baseline)" = "$boot_id:$uid" ] || { echo 'No matching baseline'; exit 1; }
}
stop_cell() {
    usys stop droidloom.service
    timeout 90 systemctl stop droidloomd.service
    i=0
    while :; do
        devices=$(timeout 5 adb devices) || return 1
        if ! printf '%s\n' "$devices" | awk -v s="$serial" '$1==s && $2=="device" {ok=1} END {exit !ok}'; then break; fi
        [ "$i" -lt 30 ] || return 1; sleep 1; i=$((i+1))
    done
    [ "$(usys show -p MainPID --value "$broker")" = 0 ]
    echo "adb_gone=yes after=${i}s"; date +%s > stopped
}
start_cell() {
    [ -f stopped ] || exit 1
    echo "started=$(date +%s)"; start_time=$(date +%s)
    timeout 60 systemctl start droidloomd.service
    usys start droidloom.service
    i=0
    while [ "$i" -lt 60 ]; do
        if [ "$(boot)" = 1 ] && as_user timeout 10 droidloomctl status | grep -F 'Android is ready'; then
            pid=$(usys show -p MainPID --value "$broker"); [ "$pid" -gt 1 ]
            if [ -f "$override" ]; then
                tr '\0' '\n' < "/proc/$pid/environ" | grep -Fx "DBUS_SESSION_BUS_ADDRESS=$addr"
                tr '\0' '\n' < "/proc/$pid/environ" | grep -Fx "XDG_CONFIG_HOME=$lab/config"
            else
                tr '\0' '\n' < "/proc/$pid/environ" | grep -Fx "DBUS_SESSION_BUS_ADDRESS=unix:path=$run/bus"
            fi
            expected=/usr/bin/droidloom-devices
            if [ -f "$override" ] && [ -f droidloom-devices ]; then expected=$lab/droidloom-devices; fi
            [ "$(readlink "/proc/$pid/exe")" = "$expected" ]; sha256sum "$expected"
            echo "double_green=yes adb_boot=1 ctl=ready elapsed=$(($(date +%s)-start_time))s"; rm stopped; return
        fi
        sleep 2; i=$((i+1))
    done
    echo 'double_green=no'; return 1
}
# Limit activation to these three services. In particular, do not start another
# document portal (would compete for the live user's FUSE mount) or a shell.
stage() {
    guard; check_live; sha256sum -c payload.sha
    absent "$lab" && absent "$drop" || exit 1
    as_user mkdir -m 700 "$lab"
    as_user mkdir -p "$lab/services" "$lab/config/xdg-desktop-portal" "$lab/config/droidloom" "$lab/data" "$lab/cache"
    for name in "$store" "$gtk" "$front"; do
        as_user cp "/usr/share/dbus-1/services/$name.service" "$lab/services/"
    done
    install -o "$uid" -g "$(id -g "$uid")" -m 600 phosh-portals.conf "$conf"
    cmp phosh-portals.conf "$conf"; sha256sum "$conf"
    as_user tee "$lab/dbus.conf" >/dev/null <<EOF
<busconfig>
  <type>session</type><listen>$addr</listen><auth>EXTERNAL</auth>
  <servicedir>$lab/services</servicedir>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/>
  </policy>
</busconfig>
EOF
    as_user systemd-run --user --quiet --collect --unit="$unit" -p RuntimeMaxSec=15min \
        --setenv="XDG_CONFIG_HOME=$lab/config" --setenv="XDG_DATA_HOME=$lab/data" --setenv="XDG_CACHE_HOME=$lab/cache" \
        --setenv="DBUS_SESSION_BUS_ADDRESS=$addr" --setenv=XDG_CURRENT_DESKTOP=Phosh:GNOME \
        --setenv=WAYLAND_DISPLAY=wayland-0 --setenv=GSETTINGS_BACKEND=memory --setenv=NO_AT_BRIDGE=1 \
        /usr/bin/dbus-daemon --config-file="$lab/dbus.conf" --nofork --nopidfile --nosyslog
    sleep 1
    [ -S "$lab/bus" ]; usys is-active "$unit.service"
    bus call "$store" "$obj" "$store" List s devices | grep -x 'as 0'
    if lookup > lookup-before 2>&1; then exit 1; fi
    grep -Ei 'No entry for camera|NotFound' lookup-before
    bus get-property "$front" /org/freedesktop/portal/desktop org.freedesktop.portal.Camera IsCameraPresent
    sleep 1
    bus get-property "$front" /org/freedesktop/portal/desktop org.freedesktop.portal.Camera IsCameraPresent | grep -x 'b true'
    echo "private.xdp=$(owner "$front") private.gtk=$(owner "$gtk")"
    check_live; no_prompt
}
enable_camera() {
    guard; [ -f stopped ]; cmp phosh-portals.conf "$conf"; sha256sum -c payload.sha
    absent "$camera" && absent "$drop" || exit 1
    check_live; no_prompt
    [ "$(saver GetActive)" = '(false,)' ]; [ "$(head -1 /sys/class/drm/card*-DSI-1/dpms)" = On ]
    if lookup > lookup-test 2>&1; then exit 1; fi
    cmp lookup-before lookup-test
    install -o "$uid" -g "$(id -g "$uid")" -m 600 camera-v1.json "$camera"
    cmp camera-v1.json "$camera"; sha256sum "$camera"
    printf '[Service]\nEnvironment=DBUS_SESSION_BUS_ADDRESS=%s XDG_CONFIG_HOME=%s/config\n' "$addr" "$lab" > override
    if [ -f droidloom-devices ]; then
        install -o "$uid" -g "$(id -g "$uid")" -m 700 droidloom-devices "$lab/droidloom-devices"
        cmp droidloom-devices "$lab/droidloom-devices"
        as_user "$lab/droidloom-devices" --help | grep -F -- '--camera-socket'
        printf 'ExecStart=\nExecStart=%s/droidloom-devices\n' "$lab" >> override
    fi
    if absent "$units"; then as_user mkdir "$units"; : > created-units; fi
    as_user mkdir "$drop"; : > created-drop
    install -o "$uid" -g "$(id -g "$uid")" -m 600 override "$override"
    cmp override "$override"; usys daemon-reload
    [ "$(usys show -p DropInPaths --value "$broker")" = "$override" ]
    echo "broker_override=$override"
}
restore() {
    guard
    if [ -f created-drop ]; then
        [ -f stopped ]
        if ! absent "$override"; then cmp override "$override"; rm "$override"; fi
        if [ -d "$drop" ]; then rmdir "$drop"; fi
        usys daemon-reload
        [ -z "$(usys show -p DropInPaths --value "$broker")" ]; rm created-drop
    fi
    if [ -f created-units ]; then rmdir "$units"; rm created-units; fi
    if [ -S "$lab/bus" ]; then
        printf 'private.final='; lookup 2>&1 || :
        usys stop "$unit.service"
    fi
    if usys is-active --quiet "$unit.service"; then exit 1; fi
    if [ -d "$lab" ]; then as_user rm -r -- "$lab"; fi
    absent "$lab" && absent "$drop" || exit 1
    echo 'private_removed=yes broker_override_removed=yes'; check_live; no_prompt
}
boot_id=$(head -1 /proc/sys/kernel/random/boot_id)
if [ "${1:-}" != frame ]; then echo "utc=$(date -u +%FT%TZ) boot_id=$boot_id verb=${1:-} uid=$uid"; fi
case "${1:-}" in
    inspect)
        grep -o '"release": *[0-9]*' /usr/share/droidloom/package.json
        dpkg-query -W phosh xdg-desktop-portal xdg-desktop-portal-gtk
        usys show-environment | grep -E '^XDG_(CURRENT_DESKTOP|CONFIG_HOME)=' || :
        grep -E '^Interfaces=.*org.freedesktop.impl.portal.Access' /usr/share/xdg-desktop-portal/portals/gtk.portal
        grep 'portal.Access' /usr/share/xdg-desktop-portal/phosh-portals.conf
        as_user wlr-randr | grep -E 'Enabled:|current|Scale:|Transform:'
        status ;;
    baseline)
        absent baseline && absent "$lab" && absent "$drop" && [ ! -L "$units" ] || exit 1
        [ -z "$(usys show -p DropInPaths --value "$broker")" ]
        [ "$(boot)" = 1 ]; read_camera | grep -x 'Number of camera devices: 0'
        grep -Eq '"release": *74([,}]|$)' /usr/share/droidloom/package.json
        [ "$(saver GetActive)" = '(false,)' ]; no_prompt
        [ -z "$(systemctl --failed --no-legend)" ]; [ -z "$(usys --failed --no-legend)" ]
        live_snapshot > baseline; sha256sum baseline
        sha256sum phosh-portals.conf camera-v1.json > payload.sha
        grep -qx 'org.freedesktop.impl.portal.Access=gtk;' phosh-portals.conf
        grep -qx '{"webcams":true}' camera-v1.json ;;
    wake)
        saver SetActive false; sleep 1
        active=$(saver GetActive); dpms=$(head -1 /sys/class/drm/card*-DSI-1/dpms)
        echo "screensaver=$active dpms=$dpms"; [ "$active" = '(false,)' ] && [ "$dpms" = On ] || exit 1
        no_prompt ;;
    stage) stage ;;
    stop) guard; stop_cell ;;
    enable) enable_camera ;;
    pregrant)
        # CLI probe ONLY in the throwaway store. Never write the user's empty
        # app-id grant: it is shared by non-sandboxed desktop applications.
        guard; [ -S "$lab/bus" ]; check_live
        bus call "$store" "$obj" "$store" List s devices | grep -x 'as 0'
        bus call "$store" "$obj" "$store" SetPermission sbssas devices true camera '' 1 yes
        lookup | grep -Fx 'a{sas}v 1 "" 1 "yes" y 0'
        [ -f "$lab/data/flatpak/db/devices" ]; sha256sum "$lab/data/flatpak/db/devices"
        check_live ;;
    start) guard; start_cell ;;
    frame) as_user timeout 3 grim -s 2 -t ppm - ;;
    preview)
        guard; [ -f stopped ]; absent "$camera"; cmp phosh-portals.conf "$conf"
        private gdbus call --session --timeout 120 --dest "$gtk" --object-path /org/freedesktop/portal/desktop \
            --method org.freedesktop.impl.portal.Access.AccessDialog \
            /org/freedesktop/portal/desktop/request/calibration/geometry '' '' \
            '允许应用使用摄像头吗？' '有应用请求访问摄像头' '您可随时在隐私设置中修改该权限' \
            "{'icon': <'camera-web-symbolic'>}" ;;
    verify-prompt)
        guard; path=$2
        case "$path" in /org/freedesktop/portal/desktop/request/1_[0-9]*/droidloom[0-9]*) ;; *) exit 1 ;; esac
        sender=${path%/*}; sender=:1.${sender##*_}
        pid=$(bus call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionUnixProcessID s "$sender" | cut -d' ' -f2)
        [ "$pid" = "$(usys show -p MainPID --value "$broker")" ]
        [ "$(readlink "/proc/$pid/exe")" = /usr/bin/droidloom-devices ]
        [ "$(saver GetActive)" = '(false,)' ]; [ "$(head -1 /sys/class/drm/card*-DSI-1/dpms)" = On ]
        bus tree --list "$gtk" | grep -Fx "$path"
        echo "caller=$sender pid=$pid exe=/usr/bin/droidloom-devices unlocked=true" ;;
    monitor)
        guard; xdp=$(owner "$front"); backend=$(owner "$gtk"); [ -n "$xdp" ] && [ -n "$backend" ] || exit 1
        echo "xdp=$xdp gtk=$backend"; date +%s > since
        private timeout "${2:-60}" stdbuf -oL dbus-monitor --session \
            "interface='org.freedesktop.portal.Camera'" "interface='org.freedesktop.impl.portal.Access'" \
            "interface='org.freedesktop.portal.Request',member='Response',sender='$xdp'" \
            "type='method_return',sender='$backend',destination='$xdp'" \
            "type='error',destination='$xdp'" \
            "interface='org.freedesktop.impl.portal.PermissionStore',member='SetPermission',arg0='devices',arg2='camera'" \
            || [ "$?" = 124 ] ;;
    read)
        status
        if [ -f baseline ]; then check_live; fi
        if [ -f since ]; then
            as_user journalctl --user -u "$broker" -u "$unit.service" --since "@$(head -1 since)" --no-pager -o short-precise | grep -Ei 'camera|webcam|accessdialog|unknownmethod|pipewire|设备|摄像' || :
        fi ;;
    diagnostics)
        guard
        as_user timeout 8 pw-dump | python3 -c '
import json,sys
for x in json.load(sys.stdin):
    info=x.get("info") or {}; p=info.get("props") or {}
    if p.get("media.class")=="Video/Source":
        modes=info.get("params",{}).get("EnumFormat",[])
        print("source",x["id"],p.get("node.name"),p.get("api.libcamera.location"),"nformats",len(modes))
        print("framerate_present",sum("framerate" in m for m in modes),"modifiers",sum("modifier" in m for m in modes),"format_set",sorted({str(m.get("format")) for m in modes}))
        print("keys", sorted({k for m in modes for k in m}))
        for m in modes[:1]: print(str(m)[:500])
    if x.get("type")=="PipeWire:Interface:Client" and (p.get("pipewire.access.portal.media_roles") or p.get("application.process.binary")=="droidloom-devices"):
        print("client",x["id"],{k:v for k,v in p.items() if "portal" in k or k in ("application.process.binary","pipewire.access","application.name")})'
        usys show "$broker" -p MainPID -p DropInPaths -p ActiveState -p NRestarts
        as_user journalctl --user -u "$broker" -u "$unit.service" --since "@$(head -1 since)" --no-pager -o short-precise | tail -55
        cell dumpsys media.camera | head -28
        cell logcat -d -t 2500 | grep -Ei 'camera.*(droidloom|provider|webcam|HAL)|droidloom.*camera' | tail -30 || : ;;
    restore) restore ;;
    *) exit 2 ;;
esac
