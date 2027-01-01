#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Called by the B11 guest's B6 wrapper, not an init or a host command.
set -eu
[ -x /run/b5-query ] && [ -S /run/systemd/private ] || exit 1
grep -qw b5_guest /proc/cmdline
[ "$(tr -d '\000' </proc/device-tree/compatible)" = linux,dummy-virt ]
journal_file() {
    set -- /var/log/journal/*/*.journal*
    [ "$#" -eq 1 ] && [ -f "$1" ] && [ "${1##*/}" = system.journal ] || exit 1
    printf '%s' "$1"
}
if [ "$1" = early ]; then
    n=0
    until [ -e /run/systemd/journal/flushed ]; do
        [ "$n" -lt 80 ] || exit 1
        n=$((n+1))
        sleep 0.1
    done
    file=$(journal_file)
    exec /usr/bin/b11-clock early "$file"
fi
printf 'B11 %s ns pid1=%s self=%s suspend_ok=%s fail=%s\n' "$1" \
    "$(readlink /proc/1/ns/time)" "$(readlink /proc/self/ns/time)" \
    "$(cat /sys/power/suspend_stats/success)" "$(cat /sys/power/suspend_stats/fail)"
/usr/bin/b11-clock "$1"
[ "$1" = after ] || exit 0
sleep 1
for p in /proc/[0-9]*/exe; do
    if [ "$(readlink "$p")" = /usr/lib/systemd/systemd-journald ]; then
        printf 'B11 journald=%s ns=%s\n' "$p" "$(readlink "${p%exe}ns/time")"
    fi
done
[ -e /run/systemd/journal/flushed ]
sha256sum -c /etc/b11-hashes
file=$(journal_file)
journalctl --file="$file" --no-pager --quiet -a -o json \
    --output-fields=_BOOT_ID,_PID,_TRANSPORT,SYSLOG_IDENTIFIER,_SOURCE_MONOTONIC_TIMESTAMP,MESSAGE,MESSAGE_ID,UNIT,INVOCATION_ID,_SYSTEMD_INVOCATION_ID,JOB_RESULT,B11_BEGIN >/run/b11.jsonl
/usr/bin/b11-clock tail "$file"
sha256sum /run/b11.jsonl
echo 'B11 journal'
cat /run/b11.jsonl
echo 'B11 end'
