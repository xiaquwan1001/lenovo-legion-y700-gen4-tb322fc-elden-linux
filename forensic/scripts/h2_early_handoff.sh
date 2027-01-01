#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Diskless B13 guest only. The second /init and audit live outside /run.
set -e
if [ "$$" = 1 ] && [ -f /b13-ram ]; then
    /bin/busybox --install -s /bin
    mount -t devtmpfs devtmpfs /dev
    mount -t proc proc /proc
    mount -t sysfs sysfs /sys
fi
grep -qw b13_guest /proc/cmdline
[ "$(tr -d '\000' </proc/device-tree/compatible)" = linux,dummy-virt ]
case " $(cat /proc/cmdline) " in
    *' b13=keep '*) arm=keep ;;
    *' b13=cover '*) arm=cover ;;
    *) exit 1 ;;
esac
exec </dev/null >/dev/hvc0 2>&1
runtime=/run/systemd/system
unit=$runtime/b13-observe.service
want=$runtime/b13.target.wants/b13-observe.service
boot=$(cat /proc/sys/kernel/random/boot_id)

snapshot() {
    printf 'B13 %s pid=%s boot=%s arm=%s root=%s run=%s\n' "$1" "$$" "$boot" "$arm" \
        "$(stat -c %d:%i /)" "$(stat -c %d:%i /run)"
    grep ' /run ' /proc/mounts
    for path in /run/b13-marker "$unit" /run/b13-payload "$want" /run/b13-seen; do
        if [ -L "$path" ]; then
            printf '%s -> ' "$path"
            readlink "$path"
        elif [ -f "$path" ]; then
            stat -c '%n %d:%i %a' "$path"
            case "$path" in
                /run/b13-marker|/run/b13-seen) cat "$path" ;;
                *) sha256sum "$path" ;;
            esac
        else
            [ ! -e "$path" ]
            printf '%s absent\n' "$path"
        fi
    done
}

if [ "$0" = /usr/bin/b13-audit ]; then
    [ "$$" != 1 ] && [ -n "$INVOCATION_ID" ] || exit 1
    snapshot audit
    printf 'B13 kernel=%s pid1=%s euid=%s\n' "$(uname -r)" "$(readlink /proc/1/exe)" "$(id -u)"
    [ -S /run/systemd/private ] && [ ! -e /run/dbus/system_bus_socket ] || exit 1
    if /usr/bin/b13-query && [ ! -e /run/dbus/system_bus_socket ]; then
        echo 'B13 complete public=absent'
    else
        echo 'B13 incomplete'
    fi
    sleep 0.1
    exec /bin/busybox poweroff -nf
fi
[ "$$" = 1 ]
# The pinned mnt() reads $4 even for three-argument calls. Do not enable nounset.
rescue() { echo "B13 rescue: $*"; exit 1; }
warn() { rescue "$@"; }
# shellcheck disable=SC1091
. /etc/b13-mounts
if [ -f /b13-ram ]; then
    pseudo
    mkdir -p /newroot
    mount -t tmpfs tmpfs /newroot
    cp -a /usr /bin /lib /sbin /etc /init /newroot/
    mkdir -p /newroot/dev /newroot/proc /newroot/sys /newroot/run /newroot/tmp /newroot/root /newroot/var/log
    ln -s /usr/lib/systemd/systemd /newroot/usr/sbin/init
    mkdir -p "$runtime/b13.target.wants"
    echo "marker=$boot" >/run/b13-marker
    cp /b13-unit "$unit"
    cp /b13-payload /run/b13-payload
    chmod 644 "$unit"
    chmod 755 /run/b13-payload
    ln -s ../b13-observe.service "$want"
    snapshot ram
    for d in dev proc sys run; do mount --move /$d /newroot/$d; done
    exec /bin/busybox switch_root /newroot /init
fi
snapshot switched
pseudo
snapshot checked
if [ "$arm" = cover ]; then
    mount -t tmpfs tmpfs /run
fi
snapshot handoff
exec /sbin/init --unit=b13.target --log-target=kmsg
