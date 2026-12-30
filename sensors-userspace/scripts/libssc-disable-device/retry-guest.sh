#!/bin/sh
[ "${SSC_REPLAY_GUEST:-}" = 1 ] && [ -f /qrtr.ko ] || exit 125
set -eu
sha256sum retry-probe bundle/*/libssc.so.2 b-fixed/mocking/ssc_server/ssc-server
log=/tmp/retry
n=0
run() {
    echo "CASE arm=$arm sensor=$sensor first=$status G_DEBUG=$debug"
    rc=0
    SSC_MOCK_DISABLE_RESPONSE=$status timeout 10 b-fixed/mocking/ssc_server/ssc-server \
        "qemu-aarch64 -L $PWD/armrun -E LD_LIBRARY_PATH=$PWD/bundle/$arm -E G_DEBUG=$debug $PWD/retry-probe $sensor $expect" > "$log" 2>&1 || rc=$?
    grep -E '^(MOCK |FIRST |BETWEEN |SECOND |REOPEN |qemu:)|WARNING|CRITICAL' "$log" || :
    echo "WRAPPER_RC=$rc"
    grep -q "^MOCK disable tx=5 status=$status$" "$log"
    grep -q '^BETWEEN raw=.* public=0$' "$log"
    case $arm in
        base|fixed) [ "$(grep -c 'CRITICAL .*has no handler with id' "$log")" = 1 ] ;;
        *) if grep -Eq 'WARNING|CRITICAL' "$log"; then exit 1; fi ;;
    esac
    if [ "$debug" = fatal-criticals ]; then
        # Only an expected SIGTRAP before the second request counts as a negative control.
        grep -q 'uncaught target signal 5 ' "$log"
        [ "$rc" != 0 ] && [ "$rc" != 124 ] || exit 1
        [ "$(grep -c '^MOCK disable ' "$log")" = 1 ]
    else
        if [ "$rc" != 0 ]; then tail -20 "$log" | cut -c1-200; exit 1; fi
        grep -q '^REOPEN .* close=1$' "$log"
        [ "$(grep -c '^MOCK disable ' "$log")" = 3 ]
        grep -q '^MOCK disable tx=6 status=0$' "$log"
        grep -q '^MOCK disable tx=8 status=0$' "$log"
    fi
    n=$((n+1))
}
for arm in base standalone fixed retry; do
    case $arm in
        base|standalone) status=0; expect=accept ;;
        fixed|retry) status=7; expect=reject ;;
    esac
    for sensor in accelerometer light magnetometer compass proximity; do
        case $arm in
            base|fixed) debug=; run; debug=fatal-criticals; run ;;
            standalone|retry) debug=fatal-warnings; run ;;
        esac
    done
done
echo "RETRY_PASS=$n"
