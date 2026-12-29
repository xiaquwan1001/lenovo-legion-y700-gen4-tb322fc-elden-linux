#!/bin/sh
# Host only. SRC_TREE must contain upstream iio-sensor-proxy tag 3.9.
# Builds: baseline = 5-patch stack + #442 candidate (as on device 3.9-5elden)
#         patched  = baseline + re-entrancy guard (drivers.h)
# ART_DIR optionally selects a parent directory; each run owns a new child.
set -eu
export LC_ALL=C
HERE=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH='' cd -- "$HERE/../../.." && pwd)
SRC_TREE=${SRC_TREE:-/tmp/iio-fdo}
BASE=$(git -C "$SRC_TREE" rev-parse --verify 'refs/tags/3.9^{commit}')
if [ "$BASE" != 0085ddf8ecb173a1c5fcf2344aa40e561125354f ]; then
    echo "Unexpected upstream 3.9: $BASE" >&2
    exit 2
fi
ART_DIR=${ART_DIR:-"$ROOT/sensors-userspace/reports/artifacts/iio-442-reentrancy-20261229"}
mkdir -p -- "$ART_DIR"
ART=$(mktemp -d "$(realpath "$ART_DIR")/run.XXXXXXXX")
echo "Artifacts: $ART"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/iio-reentrancy.XXXXXXXX")
WORK=$(realpath "$WORK")
phase=prepare
finish() {
    rc=$?
    trap - EXIT
    if [ "$rc" -ne 0 ]; then
        echo "FAIL phase=$phase rc=$rc" >&2
        printf 'FAIL phase=%s rc=%s\n' "$phase" "$rc" >> "$ART/summary.txt"
    fi
    rm -rf -- "$WORK"
    exit "$rc"
}
trap finish EXIT
trap 'exit 1' HUP INT TERM

mkdir "$WORK/baseline" "$WORK/gen"
git -C "$SRC_TREE" archive -o "$WORK/src.tar" "$BASE"
tar -xf "$WORK/src.tar" -C "$WORK/baseline"
cd "$ROOT"
printf 'base_commit=%s\n' "$BASE" > "$ART/summary.txt"
{
    date -u +'%FT%TZ'
    uname -m
    "${CC:-gcc}" -dumpfullversion
    python3 --version
    pkg-config --modversion gio-2.0 gudev-1.0
} > "$ART/versions.txt"
phase=stack
stack=kernel/sensors/patches/iio-sensor-proxy-20261128
for p in \
    "$stack/0001-claim-race-defer-Claim-until-discovery-finished.patch" \
    "$stack/0002-light-deadband-rate-limit-light-level-reports.patch" \
    "$stack/0003-light-smoothing-median-ema.patch" \
    "$stack-v2/0001-ssc-guard-null-error-message.patch" \
    "$stack-v2/0002-main-claim-during-driver-open.patch" \
    "sensors-userspace/patches/iio-442-20261229/0001-main-fail-delayed-claims-when-last-client-releases.patch"; do
    sha256sum "$p" >> "$ART/inputs.sha256"
    patch -d "$WORK/baseline" -p1 --forward -F0 --silent < "$p"
done
cp -a "$WORK/baseline" "$WORK/patched"
phase=candidate
PATCH=0001-drivers-defer-reentrant-set-polling.patch
(cd "$HERE" && sha256sum "$PATCH" run-regression.sh harness/*.c harness/include/polkit/polkit.h tests/test_iio_reentrancy.py) \
    > "$ART/harness.sha256"
patch -d "$WORK/patched" -p1 --forward -F0 < "$HERE/$PATCH" > "$ART/apply.txt"
patch -d "$WORK/patched" -p1 --batch -R -F0 --dry-run < "$HERE/$PATCH" >> "$ART/apply.txt"
(cd "$WORK" && sha256sum baseline/src/drivers.h patched/src/drivers.h \
    baseline/src/iio-sensor-proxy.c patched/src/iio-sensor-proxy.c) > "$ART/source.sha256"
echo 'stack=5 plus_442=yes candidate=applied reverse_dry_run=PASS' >> "$ART/summary.txt"

phase=resources
printf '#define VERSION "3.9"\n' > "$WORK/gen/config.h"
for suffix in c h; do
    glib-compile-resources --sourcedir="$WORK/baseline/src" --c-name iio_sensor_proxy \
        --generate --target="$WORK/gen/iio-sensor-proxy-resources.$suffix" \
        "$WORK/baseline/src/iio-sensor-proxy.gresource.xml" 2>> "$ART/resources.txt"
done
CFLAGS=$(pkg-config --cflags gio-2.0 gudev-1.0)
LIBS=$(pkg-config --libs gio-2.0 gudev-1.0)
for side in baseline patched; do
    phase=build-$side
    (
        cd "$WORK/$side/src"
        # shellcheck disable=SC2086 # pkg-config returns argument lists
        "${CC:-gcc}" -std=gnu99 -D_GNU_SOURCE -I. -I"$WORK/gen" -I"$HERE/harness/include" $CFLAGS \
            "$HERE/harness/iio-reentrancy-harness.c" "$HERE/harness/polkit-stub.c" \
            orientation.c drivers.c iio-buffer-utils.c \
            accel-mount-matrix.c accel-scale.c accel-attributes.c utils.c \
            drv-fake-compass.c drv-fake-light.c \
            drv-iio-buffer-accel.c drv-iio-buffer-compass.c drv-iio-buffer-light.c \
            drv-iio-poll-accel.c drv-iio-poll-light.c drv-iio-poll-proximity.c \
            drv-input-accel.c drv-input-proximity.c drv-hwmon-light.c \
            "$WORK/gen/iio-sensor-proxy-resources.c" -o "$WORK/test-$side" $LIBS -lm
    ) > "$ART/$phase.txt" 2>&1
    test -x "$WORK/test-$side"
    echo "$phase=PASS" >> "$ART/summary.txt"
    if [ ! -s "$ART/$phase.txt" ]; then rm "$ART/$phase.txt"; fi
done

# Positive oracles for both sides (depth grows with N on baseline, == 1 on patched).
for side in baseline patched; do
    phase=test-$side
    echo "== $side =="
    timeout -k 5 90 python3 "$HERE/tests/test_iio_reentrancy.py" --binary "$WORK/test-$side" \
        --expect "$side" --json-out "$ART/$side.json"
    test -s "$ART/$side.json"
    echo "$phase=PASS rc=0" >> "$ART/summary.txt"
done

# Negative control: the patched oracle must reject the baseline binary, and the
# baseline oracle must reject the patched binary (proves the depth check bites).
phase=negative-control
if timeout -k 5 90 python3 "$HERE/tests/test_iio_reentrancy.py" --binary "$WORK/test-baseline" \
        --expect patched --only same_tick_pairs_1 --json-out "$ART/neg-baseline-as-patched.json" \
        > "$ART/negative-control.txt" 2>&1; then
    echo "negative control (baseline as patched) unexpectedly PASSed" >&2
    exit 1
fi
if timeout -k 5 90 python3 "$HERE/tests/test_iio_reentrancy.py" --binary "$WORK/test-patched" \
        --expect baseline --only same_tick_pairs_1 --json-out "$ART/neg-patched-as-baseline.json" \
        >> "$ART/negative-control.txt" 2>&1; then
    echo "negative control (patched as baseline) unexpectedly PASSed" >&2
    exit 1
fi
echo 'negative_control=PASS (both mismatched oracles failed as expected)' >> "$ART/summary.txt"
echo 'REENTRANCY REGRESSION RESULT=PASS' >> "$ART/summary.txt"
echo 'REENTRANCY REGRESSION RESULT=PASS'
