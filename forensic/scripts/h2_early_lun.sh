#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# B16: two synthetic read-only LUNs behind one QEMU usb-bot. Guest PID 1 only.
set -eu
[ "$$" = 1 ] && [ -x /b16-node ] || exit 1
if [ -e /b15-initrd ]; then
    /bin/busybox --install -s /bin
    mount -t devtmpfs devtmpfs /dev
    mount -t proc proc /proc
    mount -t sysfs sysfs /sys
fi
bb=/bin/busybox
[ "$("$bb" tr -d '\000' </proc/device-tree/compatible)" = linux,dummy-virt ]
exec </dev/null >/dev/hvc0 2>&1
cmd=$("$bb" cat /proc/cmdline)
arm=${cmd##* b16_guest b16=}
case "$arm" in
    pre|same|unit|twin|post) lun=0 ;;
    sibling) lun=1 ;;
    *) exit 1 ;;
esac

snapshot() {
    # Resolve the *mounted* dev_t, not a node chosen by the experiment plan.
    # shellcheck disable=SC2016 # Field numbers belong to awk.
    dev=$("$bb" awk -v p="$1" '$5==p {print $3}' /proc/1/mountinfo)
    path=$("$bb" readlink -f "/sys/dev/block/$dev")
    name=${path##*/}
    disk=${path%/*}
    scsi=$("$bb" readlink -f "$disk/device")
    [ "$("$bb" readlink -f "/sys/class/block/$name")" = "$path" ]
    [ "$("$bb" cat "$path/dev")" = "$dev" ]
    /b16-node "$1" "/dev/$name"
    printf 'parent %s %s %s %s %s %s\n' "$path" "$scsi" \
        "$("$bb" cat "$disk/diskseq")" "$("$bb" cat "$disk/size")" \
        "$("$bb" cat "$disk/queue/logical_block_size")" "$("$bb" cat "${scsi%/host*}/../serial")"
    printf 'partition %s %s %s\n' "$("$bb" cat "$path/partition")" \
        "$("$bb" cat "$path/start")" "$("$bb" cat "$path/size")"
    "$bb" cat "$path/uevent"
    printf 'B16 path=%s arm=%s boot=%s kernel=%s\n' "$1" "$arm" \
        "$("$bb" cat /proc/sys/kernel/random/boot_id)" "$("$bb" uname -r)"
    "$bb" cat /proc/1/mountinfo
    /b15-probe "$1"
}

if [ -e /b15-initrd ]; then
    n=0
    while [ ! -b /dev/sda17 ] || [ ! -b /dev/sdb17 ]; do
        [ "$n" -lt 100 ] || exit 1
        sleep 0.1
        n=$((n+1))
    done
    node=
    for disk in /sys/block/sda /sys/block/sdb; do
        [ "$(cat "$disk/ro")" = 1 ]
        scsi=$(readlink -f "$disk/device")
        if [ "${scsi##*:}" = "$lun" ]; then
            [ -z "$node" ]
            node=/dev/${disk##*/}17
        fi
    done
    [ -b "$node" ]
    mount -t ext4 -o ro,noload "$node" /newroot
    snapshot /newroot
    for d in dev proc sys; do mount --move /$d /newroot/$d; done
    exec "$bb" switch_root /newroot /init
fi
snapshot /
echo 'B16 complete'
"$bb" sleep 0.1
exec "$bb" poweroff -nf
