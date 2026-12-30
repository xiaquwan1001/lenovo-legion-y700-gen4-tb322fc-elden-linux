#!/bin/sh
[ "${SSC_REPLAY_GUEST:-}" = 1 ] && [ -f /qrtr.ko ] || exit 125
set -eu
run() {
    build=$1; name=$2; count=$3; shift 3
    log=/tmp/arm-test
    rc=0
    timeout 35 "$build/mocking/ssc_server/ssc-server" "qemu-aarch64 -L $PWD/armrun -E LD_LIBRARY_PATH=$PWD/$build/src -E G_DEBUG=fatal-criticals $PWD/$build/tests/tests-$name" > "$log" 2>&1 || rc=$?
    echo "TEST $build $name ${SSC_MOCK_DISABLE_RESPONSE:-default} rc=$rc"
    grep -E '(^ok |^not ok |^# DEBUG: Sensor disable request|CRITICAL|error while)' "$log" | cut -c1-160 || :
    if [ "$rc" != 0 ] || [ "$(grep -c '^ok ' "$log")" != "$count" ]; then tail -12 "$log" | cut -c1-190; exit 1; fi
}
for b in a comboarm; do
    sha256sum "$b/src/libssc.so.2" "$b/tests/tests-disable-response"
    if [ "$b" = a ]; then run "$b" general 3; else run "$b" general 4; fi
    for s in absent 0 1 7; do SSC_MOCK_DISABLE_RESPONSE=$s run "$b" disable-response 1; done
    for t in light proximity compass magnetometer; do run "$b" "$t" 2; done
    run "$b" accelerometer 3
    run "$b" no-service 1
done
# Use the same message 130-capable mock for both libraries. The tested binaries are not from #143.
sha256sum close-probe mock-disable.py
for pair in a:new b0arm:old; do
    mkdir -p matrix/src
    cp "${pair%:*}/src/libssc.so.2" matrix/src/
    if [ ! -d matrix/mocking ]; then cp -R comboarm/mocking matrix/; fi
    sha256sum matrix/src/libssc.so.2
    python3 -B mock-disable.py matrix armrun close-probe "${pair#*:}" 3
done
