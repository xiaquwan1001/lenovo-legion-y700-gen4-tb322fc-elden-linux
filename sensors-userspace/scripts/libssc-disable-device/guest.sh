#!/bin/sh
[ "${SSC_REPLAY_GUEST:-}" = 1 ] && [ -f /qrtr.ko ] || exit 125
set -eu
(cd bundle; sha256sum -c sums; sha256sum sums)
n=0
run() {
    arm=$1 sensor=$2 mode=$3 status=$4
    bin=ssc-ab
    [ "$arm" != fault ] || bin=ssc-local
    echo "CASE $arm $sensor $mode mock=$status"
    log=/tmp/test
    rc=0
    SSC_MOCK_DISABLE_RESPONSE=$status timeout 12 b-fixed/mocking/ssc_server/ssc-server \
        "qemu-aarch64 -L $PWD/armrun -E LD_LIBRARY_PATH=$PWD/bundle/$arm -E G_DEBUG=fatal-criticals $PWD/bundle/$bin $sensor $mode" > "$log" 2>&1 || rc=$?
    grep -E '^(START|TARGET|LIVE|RETURN|LOCAL|END)' "$log" || :
    if [ "$rc" != 0 ] || grep -qE 'CRITICAL|^EVENT|^LIVE samples=0 ' "$log"; then tail -18 "$log"; exit 1; fi
    count=1
    [ "$mode" != cycles ] || count=3
    [ "$(grep -c '^RETURN ' "$log")" = "$count" ]
    [ "$(grep -c '^END ' "$log")" = "$count" ]
    if [ "$arm" = fault ]; then
        [ "$(grep -c '^LOCAL raw=0 ' "$log")" = 3 ]
    elif [ "$arm" = fixed ] && [ "$status" = 7 ]; then
        grep -q '^RETURN .* ok=0 domain=ssc-client code=2 error=SSC disable request failed: response 7$' "$log"
    else
        [ "$(grep -c '^RETURN .* ok=1 domain=- code=0 error=none$' "$log")" = "$count" ]
    fi
    n=$((n+1))
}
for arm in base fixed; do
    for sensor in accelerometer light magnetometer compass; do run "$arm" "$sensor" once 0; done
    run "$arm" accelerometer cycles 0
    run "$arm" accelerometer hold absent
    run "$arm" accelerometer once 7
done
for sensor in accelerometer light; do run fault "$sensor" cycles 0; done
echo "MATRIX_PASS=$n"
