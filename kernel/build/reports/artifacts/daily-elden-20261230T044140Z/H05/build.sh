#!/bin/bash
# Run from the project root with RUN and TASK exported. Never invoke kbuild directly.
set -euo pipefail
: "${RUN:?}" "${TASK:?}"
test "$TASK" = H05
A="$PWD/kernel/build/reports/artifacts/daily-$RUN"; E="$A/$TASK"
O="$PWD/device/out/daily-$RUN"; W="$O/$TASK"
T="$PWD/kernel/cache/trees/active/daily-$RUN-$TASK"
test "$(git -C "$T" rev-parse HEAD)" = 38d060ca77529cafec597c5858bb937b4a774b27
export PATH="$HOME/agent-utility/local-scripts/host-budget:$PATH" ELDEN_SLOT_STRICT=1 JOBS=5
command -v build-slot || exit 1
phase=${1:?base or port}
case "$phase" in base|port) ;; *) exit 2;; esac
function build() {
    local log="$W/$phase-$1.log" rc=0
    shift
    test ! -e "$log"
    {
        date -u +%FT%TZ
        echo "phase=$phase flock=compile-1.lock strict=$ELDEN_SLOT_STRICT jobs=$JOBS targets=$*"
        KDIR="$T" BUILD_SLOT_OWNER="elden:$RUN-$TASK" flock -w 900 "$O/compile-1.lock" kernel/build/scripts/build-kernel.sh "$@" || rc=$?
        echo "exit=$rc"
        date -u +%FT%TZ
    } >"$log" 2>&1
    tail -10 "$log"
    return "$rc"
}
mapfile -t targets <"$E/targets.txt"
# Exact fragment; only the new ADC monitor differs from the frozen seed.
while IFS== read -r key value; do
    case $value in y) arg=-e;; m) arg=-m;; *) exit 2;; esac
    "$T/scripts/config" --file "$T/.config" "$arg" "$key"
done <"$E/config.fragment"
build config olddefconfig
cp "$T/.config" "$W/$phase.config"
while read -r expected; do
    grep -Fxq "$expected" "$T/.config" || { echo "mismatch $expected"; exit 1; }
done <"$E/config.fragment"
# Remove only this lane's previously measured target products to force recompilation.
for obj in "${targets[@]}"; do
    [[ "$obj" == drivers/*.o && "$obj" != *..* && -f "$T/${obj%.o}.c" ]] || exit 2
    if [[ $phase = port ]]; then rm -f -- "$T/$obj"; fi
done
build objects W=1 "${targets[@]}"
{
    printf 'target\tbytes\tsha256\tarch\tresult\n'
    for obj in "${targets[@]}"; do
        test -s "$T/$obj"
        grep -F "$obj" "$W/$phase-objects.log" | grep -Eq '^ +CC([[:space:]]|\[)' || { echo "missing CC for $obj" >&2; exit 1; }
        LC_ALL=C aarch64-linux-gnu-readelf -h "$T/$obj" | grep -q 'Machine:.*AArch64'
        printf '%s\t%s\t%s\tAArch64\t0\n' "$obj" "$(stat -c %s "$T/$obj")" "$(sha256sum "$T/$obj" | cut -d' ' -f1)"
    done
} >"$E/$phase-objects.tsv"
wc -l "$E/$phase-objects.tsv"
