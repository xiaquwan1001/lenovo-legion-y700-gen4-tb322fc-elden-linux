#!/bin/sh
[ "${SSC_REPLAY_GUEST:-}" = 1 ] && [ -f /qrtr.ko ] || exit 125
set -eu
export ASAN_OPTIONS=detect_leaks=0:halt_on_error=1 UBSAN_OPTIONS=halt_on_error=1
export G_MESSAGES_DEBUG=all
unset SSC_MOCK_DISABLE_RESPONSE
# All replacements below are in the guest's private RAM only.
cp n/src/libssc.so.2 n.src-patched
cp b0/src/libssc.so.2 n/src/libssc.so.2
set -- tests-disable-response-absent tests-disable-response-0 tests-disable-response-1 tests-disable-response-7
run() {
    label=$1; dir=$2; expected=$3; shift 3
    echo "=== $label ==="
    sha256sum "$dir/src/libssc.so.2"
    if [ -f "$dir/tests/tests-disable-response" ]; then sha256sum "$dir/tests/tests-disable-response"; fi
    rc=0
    meson test --no-rebuild -C "$dir" "$@" > /tmp/summary 2>&1 || rc=$?
    log=$dir/meson-logs/testlog.txt
    grep -vE '^(Full log|>>>)' /tmp/summary
    grep -E '^(ok |not ok |# DEBUG: Sensor disable request|# DEBUG: Message 130|.*(CRITICAL|AddressSanitizer|runtime error:).*)' "$log" | cut -c1-180
    echo "rc=$rc TAP_OK=$(grep -c '^ok ' "$log") TAP_FAIL=$(grep -c '^not ok ' "$log")"
    if [ "$expected" != "$rc" ] || grep -Eq '(SKIP|TIMEOUT)' /tmp/summary; then
        tail -20 "$log" | cut -c1-180; exit 2
    fi
    case "$label" in
        NEGATIVE) good=2 ;;
        FIX|SANITIZED) good=12 ;;
        BASE) good=15 ;;
        MAIN) good=19 ;;
        COMBINED) good=20 ;;
        *) exit 2 ;;
    esac
    [ "$(grep -c '^ok ' "$log")" = "$good" ] || exit 2
    if [ "$label" = NEGATIVE ]; then
        for status in 1 7; do grep -Eq "tests-disable-response-$status +FAIL" /tmp/summary || exit 3; done
        [ "$(grep -c "'success' should be FALSE" "$log")" -ge 2 ] || exit 3
        [ "$(grep -c '^not ok ' "$log")" = 2 ] || exit 3
    else
        ! grep -Eq '(^not ok |CRITICAL|AddressSanitizer|runtime error:)' "$log" || exit 4
    fi
}
for i in 1 2 3; do echo "negative round $i"; run NEGATIVE n 1 "$@"; done
mv n.src-patched n/src/libssc.so.2
run FIX n 0 --repeat 3 "$@"
run SANITIZED san 0 --repeat 3 "$@"
run BASE b0 0
run MAIN n 0
run COMBINED both143 0
