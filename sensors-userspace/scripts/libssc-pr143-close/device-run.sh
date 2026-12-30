#!/bin/sh
# In a fresh private tmpfs directory only. No library installation or service changes.
set -eu
cd "$(dirname "$0")"
[ "$(findmnt -n -T "$PWD" -o FSTYPE)" = tmpfs ]
[ "$(hostname)" = elden ]
systemctl is-active --quiet iio-sensor-proxy.service
systemctl is-active --quiet ssc-udp-relay.service
command -v prlimit >/dev/null
export LC_ALL=C G_MESSAGES_DEBUG=all
for round in 1 2 3; do
    for mode in control idle extra514 payload; do
        name=$round-$mode
        echo "CASE $name"
        rc=0
        timeout -k 2 14 prlimit --core=0 ./ssc143-observe "$mode" > "$name.log" 2>&1 || rc=$?
        echo "EXIT $rc"
        grep -E '^(BEGIN|OBS|WINDOW|EVENT|RETURN|DURATION|SEND|OPEN_FAILED|NEW_FAILED)' "$name.log" || :
        [ "$rc" -eq 0 ] || exit "$rc"
        grep -q '^RETURN ' "$name.log"
        if grep -q 'CRITICAL' "$name.log"; then exit 9; fi
        systemctl is-active --quiet iio-sensor-proxy.service
        systemctl is-active --quiet ssc-udp-relay.service
    done
done
