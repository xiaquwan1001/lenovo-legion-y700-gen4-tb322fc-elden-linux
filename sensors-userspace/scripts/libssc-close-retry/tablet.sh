#!/bin/sh
# Device side, under the host device lock, in a new mode-0700 tmpfs directory.
# Independent tmpfs clients only: never installs, restarts services, or runs a
# mock server on the tablet. Every disable reply here comes from real firmware.
set -eu
cd "$(dirname "$0")"
[ "$(hostname)" = elden ] && [ "$(findmnt -n -T "$PWD" -o FSTYPE)" = tmpfs ] || exit 2
export LC_ALL=C
sha256sum -c sums

health() {
    systemctl is-active --quiet iio-sensor-proxy.service || exit 12
    systemctl is-active --quiet ssc-udp-relay.service
}

check_full() {
    name=$1 arm=$2 sensor=$3
    grep -Eq "^START sensor=$sensor lib=$PWD/$arm/libssc\.so\.2 glib=2\.90\.2$" "$name.log" || exit 11
    [ "$(grep -c '^CLOSE n=' "$name.log" || true)" = 3 ] || exit 8
    [ "$(grep -c '^RETURN us=.* ok=1 error=none$' "$name.log" || true)" = 3 ] || exit 8
    [ "$(grep -c '^LIVE raw=[1-9][0-9]* public=[1-9][0-9]*$' "$name.log" || true)" = 2 ] || exit 8
    [ "$(grep -c '^END us=.* raw=0 public=0 events=0$' "$name.log" || true)" = 2 ] || exit 8
    ! grep -q '^EVENT ' "$name.log" || exit 8
    ! grep -q 'Message 130' "$name.log" || exit 8
    case $arm in
        main-base|svc-base)
            [ "$(grep -c 'CRITICAL' "$name.log" || true)" = 1 ] || exit 8
            grep -q 'GLib-GObject-CRITICAL.*has no handler with id' "$name.log" || exit 8
            ! grep -q 'WARNING' "$name.log" || exit 8 ;;
        main-clear|svc-clear)
            ! grep -Eq 'WARNING|CRITICAL' "$name.log" || exit 8 ;;
        *) exit 3 ;;
    esac
}

run() (
    name=$1 arm=$2 sensor=$3 debug=$4
    rc=0
    (
        export LC_ALL=C G_MESSAGES_DEBUG=all LD_LIBRARY_PATH="$PWD/$arm"
        if [ -n "$debug" ]; then export G_DEBUG="$debug"; else unset G_DEBUG || :; fi
        exec timeout -k 1 20 prlimit --core=0 ./reclose "$sensor"
    ) > "$name.log" 2>&1 || rc=$?
    echo "CASE $name rc=$rc"
    grep -E '^(START|TARGET|BEGIN|OPEN|LIVE|CLOSE|RETURN|DRAIN|END|EVENT) ' "$name.log" || :
    grep -F 'GLib-GObject-CRITICAL' "$name.log" || :
    if [ -z "$debug" ]; then
        [ "$rc" -eq 0 ] || exit "$rc"
        check_full "$name" "$arm" "$sensor"
    else
        case $arm in
            main-base|svc-base)
                # Strict negative control: GLib fatal-criticals must stop the
                # process before a second disable request reaches firmware.
                # GLib 2.90.2 fatal-criticals aborts with SIGABRT here (134).
                [ "$rc" -eq 134 ] || exit 13
                grep -q 'GLib-GObject-CRITICAL.*has no handler with id' "$name.log" || exit 8
                [ "$(grep -c '^RETURN us=.* ok=1 error=none$' "$name.log" || true)" = 1 ] || exit 8
                grep -q '^CLOSE n=2 ' "$name.log" || exit 8
                ! grep -q '^DRAIN ' "$name.log" || exit 8
                ! grep -q '^BEGIN cycle=2' "$name.log" || exit 8 ;;
            main-clear|svc-clear)
                [ "$rc" -eq 0 ] || exit "$rc"
                check_full "$name" "$arm" "$sensor" ;;
            *) exit 3 ;;
        esac
    fi
    health
)

health
n=0
for round in 1 2 3; do
    if [ "$round" = 2 ]; then
        order='svc-clear svc-base main-clear main-base'
    else
        order='main-base main-clear svc-base svc-clear'
    fi
    for sensor in accelerometer light magnetometer compass; do
        for arm in $order; do
            run "$round-$arm-$sensor" "$arm" "$sensor" ""
            n=$((n+1))
        done
    done
    for sensor in accelerometer light; do
        for arm in $order; do
            run "$round-strict-$arm-$sensor" "$arm" "$sensor" fatal-criticals
            n=$((n+1))
        done
    done
done
echo "TABLET_CASES_PASS=$n"
