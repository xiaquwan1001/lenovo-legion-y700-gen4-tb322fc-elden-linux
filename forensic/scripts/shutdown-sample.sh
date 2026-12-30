#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Target side, from a private /tmp directory. No reboot, daemon-reload, stop
# hooks or persistent unit. The observer itself is disposable at final SIGTERM.
set -eu
export LC_ALL=C SYSTEMD_COLORS=0
cd "$(dirname "$0")"
unit=elden-shutdown-sample.service
mode=$1
boot=$2
current=$(head -1 /proc/sys/kernel/random/boot_id)
printf '%s\n' "$boot" | grep -Eq '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
[ "${#boot}" = 36 ]
[ "$(id -u)" = 0 ]
logdir=/var/tmp/elden-shutdown-$boot
log=$logdir/samples
umask 077
case $mode in
    start)
        [ "$boot" = "$current" ] && [ "$(uname -r)" = "$3" ] || exit 2
        [ "$(stat -fc %T /sys/fs/cgroup)" = cgroup2fs ]
        [ "$(systemctl show plymouth-reboot.service -p Delegate --value)" = no ]
        [ "$(systemctl show plymouth-reboot.service -p Slice --value)" = system.slice ]
        [ "$(findmnt -n -T /var/tmp -o TARGET)" = / ]
        [ "$(df -Pk /var/tmp | awk 'NR==2 {print $4}')" -ge 65536 ]
        [ "$(sha256sum sampler | cut -d' ' -f1)" = "$4" ]
        [ -z "$(systemctl list-units --all --no-legend --no-pager "$unit")" ]
        # Do not pin tmp.mount across umount.target with the executable.
        bin=$(mktemp -d /run/elden-sampler.XXXXXXXX)
        install -m 700 sampler "$bin/sampler"
        printf 'boot=%s uts=%s sampler=%s\n' "$boot" "$3" "$4"
        printf 'consoles='; head -1 /sys/class/tty/console/active
        awk '$1=="ttyGS0" || $1=="tty0" {print}' /proc/consoles
        head -1 /proc/1/stack | grep -F '[<0>] '
        mkdir -m 700 "$logdir"
        systemd-run --quiet --unit="$unit" --collect --service-type=exec \
            -p DefaultDependencies=no -p StandardOutput=null -p StandardError=null \
            -p RuntimeMaxSec=160s -p TimeoutStopSec=2s -- "$bin/sampler" "$boot" "$log"
        props=$(systemctl show --all "$unit" -p DefaultDependencies -p Before -p After -p Conflicts \
            -p ActiveState -p MainPID -p RuntimeMaxUSec -p StandardOutput -p StandardError)
        printf '%s\n' "$props"
        printf '%s\n' "$props" | grep -qx 'DefaultDependencies=no'
        printf '%s\n' "$props" | grep -qx 'ActiveState=active'
        printf '%s\n' "$props" | grep -qx 'Before='
        printf '%s\n' "$props" | grep -qx 'Conflicts='
        sleep 0.15
        [ "$(head -1 "$log")" = "boot=$boot clock=MONOTONIC_us format=1" ]
        awk '$3==1 && $5=="systemd" && NF==11 && $11 ~ /,/ {n++} END{print "pid1_stacks=" n+0; exit (n<1)}' "$log"
        echo 'PASS sampler armed' ;;
    readback|clean)
        [ "$boot" != "$current" ] && [ "$3" = "$current" ] || exit 2
        [ -z "$(systemctl list-units --all --no-legend --no-pager "$unit")" ]
        [ ! -L "$logdir" ] && [ "$(stat -c '%u:%a' "$logdir")" = 0:700 ] || exit 2
        [ -f "$log" ] && [ ! -L "$log" ] && [ "$(stat -c '%u:%a' "$log")" = 0:600 ] || exit 2
        [ "$(head -1 "$log")" = "boot=$boot clock=MONOTONIC_us format=1" ]
        digest=$(sha256sum "$log" | cut -d' ' -f1)
        if [ "$mode" = readback ]; then
            echo "boot=$boot current=$current unit=absent bytes=$(stat -c %s "$log") sha256=$digest"
        else
            [ "$digest" = "$4" ]
            rm "$log"
            rmdir "$logdir"
            echo "PASS cleanup boot=$boot current=$current sha256=$digest"
        fi ;;
    *) exit 2 ;;
esac
