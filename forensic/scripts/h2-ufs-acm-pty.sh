#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Sourced at the end of /arm by the timed QEMU guest only. No data payloads,
# addresses or tty layout offsets. cmd 0x541d = TIOCCONS on this arm64 guest.
set -eu
[ "$(tr -d '\000' </proc/device-tree/compatible)" = linux,dummy-virt ]
grep -qw h2pair /proc/cmdline
grep -qw h2pty /proc/cmdline
cd /sys/kernel/tracing
# shellcheck disable=SC2016,SC2129
{
    echo 'r:pty/cons tty_ioctl cmd=$arg2:u32 ret=$retval:s64' >>kprobe_events
    echo 'r:pty/space tty_buffer_space_avail ret=$retval:u32' >>kprobe_events
    echo 'r:pty/pty_room pty_write_room ret=$retval:u32' >>kprobe_events
    echo 'r:pty/insert tty_insert_flip_string_and_push_buffer size=$arg3:u64 ret=$retval:s32' >>kprobe_events
    echo 'r:pty/pty_out pty_write size=$arg3:u64 ret=$retval:s64' >>kprobe_events
    echo 'p:pty/unthrottle pty_unthrottle' >>kprobe_events
}
echo 'cmd == 21533' >events/pty/cons/filter
for name in space pty_room; do
    echo 'common_pid == 1 && ret == 0' >"events/pty/$name/filter"
done
echo 'common_pid == 1 && size > 0 && ret == 0' >events/pty/insert/filter
echo 'common_pid == 1 && size > 0' >events/pty/pty_out/filter
echo 1 >events/pty/enable
cd /
printf 'H2-PTY %s %s\n' "${boot:?}" "${challenge:?}" >&3
