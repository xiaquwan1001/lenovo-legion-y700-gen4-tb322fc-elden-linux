#!/bin/sh
# Only the initramfs kernel may invoke this; never run its shutdown path on the host.
[ "$$" = 1 ] && [ -f /qrtr.ko ] && [ -f /dir ] || exit 125
export SSC_REPLAY_GUEST=1
/bin/busybox --install -s /bin
export PATH=/usr/bin:/bin HOME=/root LANG=C.UTF-8 PYTHONDONTWRITEBYTECODE=1
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t devtmpfs devtmpfs /dev
mkdir -p /dev/shm
mount -t tmpfs tmpfs /dev/shm
# BusyBox ash supports disabling core dumps for the expected negative test.
# shellcheck disable=SC3045
ulimit -c 0
uname -a
insmod /qrtr.ko || poweroff -f
cd "$(head -1 /dir)" || poweroff -f
/bin/sh -e native.sh && { [ ! -e arm.sh ] || /bin/sh -e arm.sh; }
printf '\nJOB_RC=%s\n' "$?"
poweroff -f
