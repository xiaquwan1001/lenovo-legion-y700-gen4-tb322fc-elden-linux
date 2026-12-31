#!/bin/sh
# POSIX device side: all tests are restricted to this elden and one candidate UTS.
set -eu
export LC_ALL=C
umask 077
base=/etc/elden-vk216-window
units=/etc/systemd/system
sensor=/usr/local/sbin/elden-sensorspd-ready
drop=$units/elden-sensorspd.service.d
unit=elden-vk216-bt.service
link=$units/multi-user.target.wants/$unit
cd "$(dirname "$0")"
[ "$(id -u)" = 0 ]
[ "$(cat /proc/sys/kernel/random/boot_id)" = "$2" ]
[ "$(uname -r)" = "$3" ]
[ "$(qbootctl -a | head -1)" = 'Active slot: _b' ]
get_sha() { sha256sum "$1" | cut -c1-64; }
absent() { [ ! -e "$1" ] && [ ! -L "$1" ]; }
verify() {
    [ "$(get_sha /usr/local/sbin/elden-sensorspd-start)" = f453885d8f4e5141839bc5efa3e898c3337be422126ac5b068f928ddf38d8860 ]
    [ "$(get_sha /etc/systemd/system/elden-sensorspd.service)" = 9d7e4f6480e3fbd250345b51a18d2f9fd6602e2687aaf5d6f2c5fd88e9e84490 ]
    [ "$(systemctl show elden-sensorspd -p User --value)" = fastrpc ]
}
verify
[ -f identity ] && [ ! -L identity ] && [ "$(stat -c %u:%a identity)" = 0:600 ] || exit 65
{ read -r serial; read -r addr; } < identity
tr ' ' '\n' </proc/cmdline | grep -Fxq "androidboot.serialno=$serial"
printf '%s\n' "$addr" | grep -Eq '^[0-9A-F][048C](:[0-9A-F]{2}){5}$'
cache=/var/lib/bluetooth/$addr
[ ! -L /var/lib/bluetooth ] && [ "$(stat -c %u:%a /var/lib/bluetooth)" = 0:700 ] || exit 65
controlled() {
    [ ! -L "$base" ] && [ "$(stat -c %u:%a "$base")" = 0:700 ] && [ ! -L "$drop" ] || exit 65
    [ -f "$base/seal" ] && [ ! -L "$base/seal" ] && cmp -s seal "$base/seal" || exit 65
}
production_bt() {
    data=$(timeout 5 bluetoothctl show)
    ctrl=$(printf '%s\n' "$data" |awk '/^Controller /{print toupper($2)}')
    printf '%s\n' "$ctrl" | awk 'END{exit NR!=1}'
    printf '%s\n' "$ctrl" |grep -Eq '^([0-9A-F]{2}:){5}[0-9A-F]{2}$'
    [ "$ctrl" != "$addr" ] && printf '%s\n' "$data" | grep -Eq '^[[:space:]]*Powered: yes$' || exit 75
}
clear_cache() {
    absent "$cache" && return 0
    production_bt
    [ -f "$base/identity" ] && [ -d "$cache" ] && [ ! -L "$cache" ] && [ "$(stat -c %u "$cache")" = 0 ] || exit 75
    # No recursive deletion. Accept only adapter metadata and BlueZ discovery cache,
    # never a paired peer directory, symlink, hard link or unknown file.
    unknown=$(find "$cache" -mindepth 1 -maxdepth 1 ! \( -type f -user 0 -links 1 \( -name settings -o -name identity -o -name attributes \) \) ! \( -type d -user 0 -name cache \) -printf x)
    [ -z "$unknown" ] || { echo 'unstage: nontrivial controller cache retained'; exit 75; }
    if ! absent "$cache/cache"; then
        unknown=$(find "$cache/cache" -regextype posix-extended -mindepth 1 ! \( -type f -user 0 -links 1 -regex '.*/([0-9A-F]{2}:){5}[0-9A-F]{2}' \) -printf x)
        [ -z "$unknown" ] || exit 75
        rm -f -- "$cache/cache/"??:??:??:??:??:??
        rmdir -- "$cache/cache"
    fi
    rm -f -- "$cache/settings" "$cache/identity" "$cache/attributes"
    rmdir -- "$cache"
}
ui() {
    setpriv --reuid=1001 --regid=1001 --init-groups env XDG_RUNTIME_DIR=/run/user/1001 \
        WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus "$@"
}
case "$1" in
stage)
    case "$3" in *-g0c176e8fd5eb) ;; *) exit 65;; esac
    for p in "$base" "$drop" "$sensor" "$link" "$units/$unit" "$cache"; do absent "$p" || exit 65; done
    production_bt
    # All names above are new, deployment is inert until a reboot. No start/restart here.
    mkdir -m 700 "$base"
    install -m 600 seal "$base/seal"
    install -m 600 identity "$base/identity"
    install -m 700 provision "$base/provision"
    install -m 755 ready "$sensor"
    mkdir -m 755 "$drop"
    install -m 644 condition "$drop/20-node-ready.conf"
    install -m 644 service "$units/$unit"
    ln -s "../$unit" "$link"
    for p in "$sensor:ready" "$drop/20-node-ready.conf:condition" "$units/$unit:service" "$base/provision:provision" "$base/identity:identity"; do
        cmp "${p%:*}" "${p#*:}"
    done
    [ "$(readlink -f "$link")" = "$units/$unit" ]
    echo 'stage: private input and sensor/BT units verified'
    ;;
health)
    case "$3" in *-g69c52fc03802) ;; *) exit 65;; esac
    controlled
    cmp -s identity "$base/identity"
    rc=0
    sh runtime || rc=$?
    printf 'runtime_rc\t%s\n' "$rc"
    for u in elden-sensorspd "$unit"; do
        echo "unit=$u"
        systemctl show -p NRestarts -p Result -p ActiveState -p ExecMainStatus "$u"
        journalctl -b --no-pager -u "$u" -o cat | grep -E '^(bt-provision: |sensorspd: ADSP access)' || :
    done
    listeners=$(ps -eo comm |grep -cx hexagonrpcd-pat || :)
    sensorlog=$(journalctl -b -u elden-sensorspd --no-pager -o cat)
    denied=$(printf '%s\n' "$sensorlog" |grep -c 'Permission denied' || :)
    printf 'listener_count\t%s\ndenied\t%s\nsensor_node\t%s\n' "$listeners" "$denied" "$(stat -Lc %a:%U:%G /dev/fastrpc-adsp)"
    config=$(timeout 5 btmgmt --index 0 config 2>/dev/null) || config=''
    if printf '%s\n' "$config" | grep -Eq 'missing options:[[:space:]]*$'; then echo configuration_missing=none; else echo configuration_missing=unknown-or-set; rc=72; fi
    if timeout 5 bluetoothctl show 2>/dev/null | awk -v a="$addr" '$1=="Controller" && toupper($2)==a{n++} END{exit n!=1}'; then echo address_match=1; else echo address_match=0; rc=72; fi
    journalctl -b -u "$unit" -o cat --no-pager | grep -q '^bt-provision: missing clear; manufacturer address matched; powered$' || rc=72
    [ "$(systemctl is-active elden-sensorspd)" = active ] && [ "$listeners" = 1 ] && [ "$denied" = 0 ] &&
        [ "$(systemctl show elden-sensorspd -p NRestarts --value)" = 0 ] &&
        printf '%s\n' "$sensorlog" |grep -q '^sensorspd: ADSP access ready after ' || rc=73
    [ "$rc" = 0 ] || exit "$rc"
    if [ "$4" = 3 ]; then
        # Only for the row test. No autostart or saved panel state.
        [ "$(ps -eo comm |grep -cx gnome-control-c)" = 0 ] || exit 74
        ui systemd-run --user --quiet --collect --unit=elden-vk216-cc --property=RuntimeMaxSec=900 \
            --setenv=XDG_CURRENT_DESKTOP=Phosh:GNOME --setenv=WAYLAND_DISPLAY=wayland-0 \
            --setenv=HOME=/run/user/1001 --setenv=GSETTINGS_BACKEND=memory /usr/bin/gnome-control-center
        i=0
        until ui wlrctl toplevel list |grep -q '^org\.gnome\.Settings:'; do
            i=$((i+1)); [ "$i" -lt 20 ] || exit 74; sleep 1
        done
        sleep 2
        echo ui_fixture=ready
    fi ;;
unstage)
    case "$3" in *-g0c176e8fd5eb) ;; *) exit 65;; esac
    if ! absent "$base"; then
        controlled
        if ! absent "$link"; then [ "$(readlink "$link")" = "../$unit" ]; fi
        set -- "$sensor:ready" "$drop/20-node-ready.conf:condition" "$units/$unit:service" "$base/provision:provision" "$base/identity:identity"
        for p do
            file=${p%:*}
            if ! absent "$file"; then [ -f "$file" ] && [ ! -L "$file" ] && cmp -s "$file" "${p#*:}" || exit 65; fi
        done
        clear_cache
        rm -f "$link"
        for p do rm -f -- "${p%:*}"; done
        if [ -d "$drop" ]; then rmdir "$drop"; fi
        rm "$base/seal"; rmdir "$base"
    fi
    systemctl daemon-reload
    for p in "$base" "$drop" "$sensor" "$link" "$units/$unit" "$cache"; do absent "$p" || exit 65; done
    [ -z "$(systemctl show -p DropInPaths --value elden-sensorspd)" ]
    systemctl is-active --quiet elden-sensorspd
    [ "$(ps -eo comm |grep -cx hexagonrpcd-pat)" = 1 ]
    production_bt
    verify
    sh runtime
    echo 'unstage: absent; original unit, listener and production runtime read back' ;;
*) exit 64 ;;
esac
