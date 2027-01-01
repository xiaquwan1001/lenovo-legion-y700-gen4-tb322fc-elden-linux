#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# B15: PID 1 in an isolated QEMU virt guest, both before and after switch_root.
set -eu
[ "$$" = 1 ] && [ -x /b15-probe ] || exit 1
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
case "$cmd" in
    *' b15_guest b15=direct') arm=direct ;;
    *' b15_guest b15=bind-root') arm=bind-root ;;
    *' b15_guest b15=bind-file') arm=bind-file ;;
    *' b15_guest b15=replace') arm=replace ;;
    *) exit 1 ;;
esac

snapshot() {
    printf 'B15 path=%s arm=%s boot=%s kernel=%s\n' "$1" "$arm" \
        "$("$bb" cat /proc/sys/kernel/random/boot_id)" "$("$bb" uname -r)"
    "$bb" cat /proc/1/mountinfo
    /b15-probe "$1"
}

if [ -e /b15-initrd ]; then
    [ -b /dev/vda ] && [ "$(cat /sys/block/vda/ro)" = 1 ] || exit 1
    mount -t ext4 -o ro,noload /dev/vda /newroot
    snapshot /newroot
    if [ "$arm" = bind-root ]; then
        mount -o bind /newroot /newroot
    elif [ "$arm" = replace ]; then
        umount /newroot
        mount -t ext4 -o ro,noload /dev/vda /newroot
    fi
    for d in dev proc sys; do mount --move /$d /newroot/$d; done
    exec "$bb" switch_root /newroot /init
fi
if [ "$arm" = bind-file ]; then
    file=/var/lib/b14-example/round
    "$bb" mount -o bind "$file" "$file"
fi
snapshot /
echo 'B15 complete'
"$bb" sleep 0.1
exec "$bb" poweroff -nf
