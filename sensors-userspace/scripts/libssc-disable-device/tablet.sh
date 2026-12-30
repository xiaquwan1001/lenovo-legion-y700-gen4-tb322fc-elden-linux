#!/bin/sh
# Executed under the host device lock, in a new, mode-0700 tmpfs directory.
set -eu
cd "$(dirname "$0")"
[ "$(hostname)" = elden ] && [ "$(findmnt -n -T "$PWD" -o FSTYPE)" = tmpfs ] || exit 2
sha256sum -c sums
export LC_ALL=C G_DEBUG=fatal-criticals G_MESSAGES_DEBUG=all
health() {
    systemctl is-active --quiet iio-sensor-proxy.service || exit 12
    systemctl is-active --quiet ssc-udp-relay.service
}
run() (
    name=$1 arm=$2 sensor=$3 mode=$4
    bin=ssc-ab
    if [ "$arm" = local ]; then bin=ssc-local; else export LD_LIBRARY_PATH="$PWD/$arm"; fi
    rc=0
    timeout -k 1 9 prlimit --core=0 "./$bin" "$sensor" "$mode" > "$name.log" 2>&1 || rc=$?
    echo "CASE $name rc=$rc"
    grep -E '^(START|TARGET|BEGIN|OPEN|LIVE|EVENT|CLOSE|LOCAL|RETURN|END|NEW_FAILED)' "$name.log" || :
    [ "$rc" -eq 0 ] || exit "$rc"
    grep -q '^END ' "$name.log" || exit 7
    if grep -q 'CRITICAL' "$name.log"; then exit 8; fi
    if [ "$arm" != local ]; then
        grep -Fqx "START sensor=$sensor mode=$mode lib=$PWD/$arm/libssc.so.2" "$name.log" || exit 11
        if grep -q '^RETURN .* ok=0' "$name.log"; then exit 9; fi
    fi
    health
)
health
for round in 1 2 3; do
    order='base fixed'
    if [ "$round" = 2 ]; then order='fixed base'; fi
    for sensor in accelerometer light magnetometer compass; do
        for arm in $order; do run "$round-$arm-$sensor" "$arm" "$sensor" once; done
    done
    for arm in $order; do run "$round-$arm-cycles" "$arm" accelerometer cycles; done
    # A second independent client closes first. Both role assignments, three times.
    for arm in $order; do
        peer=fixed
        if [ "$arm" = fixed ]; then peer=base; fi
        name=$round-$arm-hold
        run "$name" "$arm" accelerometer hold &
        child=$!
        i=0
        while ! grep -qs '^OPEN ' "$name.log" && [ "$i" -lt 40 ]; do sleep 0.05; i=$((i+1)); done
        if ! grep -qs '^OPEN ' "$name.log"; then wait "$child"; exit 10; fi
        sleep 0.15
        rc=0
        run "$round-$peer-short" "$peer" accelerometer once || rc=$?
        wait "$child"
        [ "$rc" = 0 ] || exit "$rc"
    done
done
# Distinct instrumented executable. Never run a mock server on the tablet.
for sensor in accelerometer light; do run "local-$sensor" local "$sensor" cycles; done
