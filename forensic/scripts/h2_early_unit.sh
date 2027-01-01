#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# /init overlay. Run only as PID 1 in the diskless B5 guest.
set -eu
[ "$$" = 1 ] && [ -x /b5-query ] || exit 1
/bin/busybox --install -s /bin
mount -t devtmpfs devtmpfs /dev
exec </dev/null >/dev/ttyAMA0 2>&1
mount -t proc proc /proc
grep -qw b5_guest /proc/cmdline
mount -t sysfs sysfs /sys
[ "$(tr -d '\000' </proc/device-tree/compatible)" = linux,dummy-virt ]
mkdir -p /dev/pts /newroot
mount -t devpts devpts /dev/pts
mount -t tmpfs tmpfs /newroot
cp -a /usr /bin /lib /sbin /etc /newroot/
mkdir -p /newroot/dev /newroot/proc /newroot/sys /newroot/run /newroot/tmp /newroot/root /newroot/var/log
mount -t tmpfs tmpfs /run
cp /b5-query /run/
mkdir -p /run/systemd/system
if [ -f /b6-target ]; then
    cp /b6-target /run/systemd/system/b5.target
    cp /b6-hashes /run/
else
    cat >/run/systemd/system/b5.target <<'EOF'
[Unit]
DefaultDependencies=no
Wants=b5-control.service b5-observe.service
EOF
    cat >/run/systemd/system/b5-control.service <<'EOF'
[Unit]
DefaultDependencies=no
[Service]
Type=oneshot
ExecStart=/bin/sleep 2
RemainAfterExit=yes
StandardOutput=null
StandardError=null
EOF
fi
cat >/run/systemd/system/b5-observe.service <<'EOF'
[Unit]
DefaultDependencies=no
[Service]
Type=oneshot
TimeoutStartSec=12s
ExecStart=/bin/sh /run/observe
StandardOutput=null
StandardError=null
EOF
cat >/run/observe <<'EOF'
set -eu
exec >/dev/hvc0 2>&1
grep -qw b5_guest /proc/cmdline
[ "$(tr -d '\000' </proc/device-tree/compatible)" = linux,dummy-virt ]
printf 'B5 guest_boot_id=%s\n' "$(cat /proc/sys/kernel/random/boot_id)"
printf 'B5 kernel=%s pid1=%s euid=%s\n' "$(uname -r)" "$(readlink /proc/1/exe)" "$(id -u)"
stat -c 'B5 post-switch /run dev:inode=%d:%i' /run
[ -S /run/systemd/private ]
[ ! -e /run/dbus/system_bus_socket ]
if [ -f /run/b6-hashes ]; then
    echo 'B6 private=socket public=absent'
    if /run/b5-query && sha256sum -c /run/b6-hashes && [ ! -e /run/dbus/system_bus_socket ]; then
        echo 'B6 complete public=absent'
    else
        echo 'B6 incomplete'
    fi
else
    [ ! -e /usr/lib/systemd/systemd-udevd ]
    echo 'B5 private=socket public=absent udevd=absent'
    if /run/b5-query && [ ! -e /run/dbus/system_bus_socket ]; then
        echo 'B5 API-only complete public=absent'
    else
        echo 'B5 incomplete'
    fi
fi
sleep 0.1
/bin/busybox poweroff -nf
EOF
stat -c 'B5 pre-switch /run dev:inode=%d:%i' /run
for d in dev proc sys run; do mount --move /$d /newroot/$d; done
exec /bin/busybox switch_root /newroot /usr/lib/systemd/systemd --unit=b5.target --log-target=kmsg
