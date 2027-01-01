#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Only PID 1 of the B7 preparer / reader. No systemd or udevd in these boots.
set -eu
[ "$$" = 1 ] && [ -x /b5-query ] || exit 1
/bin/busybox --install -s /bin
mount -t devtmpfs devtmpfs /dev
mount -t proc proc /proc
mount -t sysfs sysfs /sys
exec </dev/null >/dev/hvc0 2>&1
grep -qw b5_guest /proc/cmdline
[ "$(tr -d '\000' </proc/device-tree/compatible)" = linux,dummy-virt ]
printf 'B7 boot=%s kernel=%s\n' "$(cat /proc/sys/kernel/random/boot_id)" "$(uname -r)"
if B7_ACTION="$(cat /etc/b7.action)" /b5-query; then
    echo 'B7 complete'
else
    echo 'B7 incomplete'
fi
sleep 0.1
/bin/busybox poweroff -nf
