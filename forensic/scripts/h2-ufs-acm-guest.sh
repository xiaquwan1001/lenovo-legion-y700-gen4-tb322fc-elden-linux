#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# PID 1's fixture.service in the disposable QEMU guest ONLY. No device entry point.
set -eu
[ "$(tr -d '\000' </proc/device-tree/compatible)" = linux,dummy-virt ]
grep -qw a1_guest /proc/cmdline
exec >/dev/hvc0 2>&1
exec 3<>/dev/ttyAMA0
boot=$(head -1 /proc/sys/kernel/random/boot_id)
challenge=$(tr ' ' '\n' </proc/cmdline | sed -n 's/^h2challenge=//p')
link=$(tr ' ' '\n' </proc/cmdline | sed -n 's/^h2link=//p')
[ -n "$challenge" ]
[ -z "$(ls -A /sys/class/udc)" ]
# Generated in the cpio from the frozen A4.5 setup and the A4.6 synthetic LU.
# shellcheck disable=SC1091
. /setup
[ -b /dev/sda15 ]
insmod /cdc-acm.ko
insmod /dummy_hcd.ko is_super_speed=0 is_high_speed=1 num=1
udc=$(ls /sys/class/udc)
[ "$udc" = dummy_udc.0 ]
g=/sys/kernel/config/usb_gadget/g1
u=/sys/class/udc/$udc
[ -c /dev/ttyGS0 ]
cd "$g"
echo 0x1d6b >idVendor
echo 0x0104 >idProduct
mkdir configs/c.1
ln -s functions/acm.usb0 configs/c.1/
if ! test -e /sys/kernel/tracing/trace; then mount -t tracefs tracefs /sys/kernel/tracing; fi
[ -e /sys/kernel/tracing/kprobe_events ]
cd /sys/kernel/tracing
# tp_printk goes to PL011 even after userspace exits. Only probe zero-room returns.
# shellcheck disable=SC2016,SC2129
{
    echo 'r:acm/up gserial_connect ret=$retval:s32' >>kprobe_events
    echo 'p:acm/down gserial_disconnect' >>kprobe_events
    echo 'r:acm/room gs_write_room ret=$retval:u32' >>kprobe_events
}
echo 'ret == 0' >events/acm/room/filter
echo 1 >events/acm/enable
cd /
wait_acm() {
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        if [ -c /dev/ttyACM0 ] && [ "$(cat "$u/state")" = configured ]; then
            [ "$(cat "$u/current_speed")" = high-speed ]
            return
        fi
        sleep 0.2
    done
    exit 3
}
echo "$udc" >"$g/UDC"
wait_acm
# Prove data transfer, not just enumeration. Close the receiver in *every* arm.
# Both TTYs default to ECHO. Break the loop before the host starts receiving
# the buffered kernel console, then read back the nonce over the bulk pipes.
exec 4<>/dev/ttyGS0
stty -echo <&4
exec 5<>/dev/ttyACM0
stty -echo <&5
printf '\nH2-DATA %s\n' "$challenge" >&4
timeout 5 grep -F -x -m 1 "H2-DATA $challenge" <&5 >/run/data-ok
exec 4>&- 5>&-
printf 'H2-ACM %s %s configured high-speed\n' "$boot" "$challenge" >&3
case $link in
    keep) wait_acm ;;
    drop)
        echo '' >"$g/UDC"
        sleep 0.5
        [ ! -e /dev/ttyACM0 ] && [ -c /dev/ttyGS0 ] || exit 3
        [ -z "$(cat "$g/UDC")" ] ;;
    *) exit 3 ;;
esac
printf 'H2-LINK %s %s %s\n' "$boot" "$link" "$(cat "$u/state")" >&3
if grep -qw h2pair /proc/cmdline; then
    [ "$link" = drop ]
    # Only in paired guests, after closing the challenge fds. Log completed
    # writes rather than inferring them from USB enumeration or a wakeup.
    cd /sys/kernel/tracing
    # shellcheck disable=SC2016,SC2129
    {
        echo 'r:pair/sent gs_write ret=$retval:s64' >>kprobe_events
        echo 'r:pair/console_done redirected_tty_write ret=$retval:s64' >>kprobe_events
    }
    echo 'ret > 0' >events/pair/sent/filter
    echo 'common_pid == 1' >events/pair/console_done/filter
    echo 1 >events/pair/enable
    cd /
fi
printf 'A1 consoles='; cat /sys/class/tty/console/active
systemctl show plymouth-reboot.service -p TimeoutStartUSec -p TimeoutStopUSec -p Before
mod=$(sha256sum /h2_blk_late.ko | cut -d' ' -f1)
# shellcheck disable=SC1091
. /arm
sampler "$boot" /run/samples &
sleep 0.2
head -1 /run/samples
grep -E 'debug_locks: +1$' /proc/lockdep_stats
printf 'H2-ARM %s %s %s %s\n' "$boot" "$mod" "$(sha256sum /sys/firmware/fdt | cut -d' ' -f1)" "$(cat /proc/cmdline)" >&3
# BusyBox ash supports read -t. One reboot request, never repeated on timeout.
# shellcheck disable=SC3045
read -r -t 10 ack <&3
[ "$ack" = ok ]
printf 'H2-GO %s\n' "$boot" >&3
systemctl --no-block --job-mode=replace-irreversibly start reboot.target
while :; do
    echo 'A1 snapshot'
    tail -n 4 /run/samples
    # A single host command, independent of the sampled stacks.
    # shellcheck disable=SC3045
    if read -r -t 1 ack <&3; then
        [ "$link" = drop ] || exit 4
        if grep -qw h2pair /proc/cmdline; then
            [ ! -e /dev/ttyACM0 ] && [ -c /dev/ttyGS0 ] || exit 4
            [ -z "$(cat "$g/UDC")" ]
            printf 'H2-STEP %s %s\n' "$boot" "$ack" >&3
            if [ "$ack" = sham ]; then
                link=sham
                printf 'H2-SHAM %s unbound\n' "$boot" >&3
                continue
            fi
        fi
        [ "$ack" = bind ]
        link=bound
        printf 'H2-BIND %s\n' "$boot" >&3
        echo "$udc" >"$g/UDC"
        wait_acm
        printf 'H2-BACK %s configured high-speed\n' "$boot" >&3
    fi
done
