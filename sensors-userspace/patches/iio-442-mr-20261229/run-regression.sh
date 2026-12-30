#!/bin/sh
# Host only regression for the clean upstream (master) #442 fix.
# SRC_TREE must contain upstream iio-sensor-proxy master at ca0d5b08.
set -eu
export LC_ALL=C
HERE=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH='' cd -- "$HERE/../../.." && pwd)
SRC_TREE=${SRC_TREE:-/tmp/iio-fdo}
BASE=$(git -C "$SRC_TREE" rev-parse --verify 'refs/heads/master^{commit}' 2>/dev/null || git -C "$SRC_TREE" rev-parse --verify 'master^{commit}')
if [ "$BASE" != ca0d5b08bd647afc5f8ead3ce00a44018fbc633f ]; then
    echo "Unexpected upstream master: $BASE" >&2
    exit 2
fi
ART_DIR=${ART_DIR:-"$ROOT/sensors-userspace/reports/artifacts/iio-442-mr-20261229"}
mkdir -p -- "$ART_DIR"
ART=$(mktemp -d "$(realpath "$ART_DIR")/run.XXXXXXXX")
echo "Artifacts: $ART"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/iio442mr.XXXXXXXX")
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
cp -a "$WORK/baseline" "$WORK/patched"
phase=candidate
PATCH=0001-main-fail-delayed-claims-when-last-client-releases.patch
(cd "$HERE" && sha256sum "$PATCH" run-regression.sh harness/*.c harness/include/polkit/polkit.h tests/test_iio442.py) \
    > "$ART/harness.sha256"
patch -d "$WORK/patched" -p1 --forward -F0 < "$HERE/$PATCH" > "$ART/apply.txt"
patch -d "$WORK/patched" -p1 --batch -R -F0 --dry-run < "$HERE/$PATCH" >> "$ART/apply.txt"
(cd "$WORK" && sha256sum baseline/src/iio-sensor-proxy.c patched/src/iio-sensor-proxy.c) > "$ART/source.sha256"
echo 'stack=0 candidate=applied reverse_dry_run=PASS' >> "$ART/summary.txt"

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
            "$HERE/harness/iio442-harness.c" "$HERE/harness/polkit-stub.c" \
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

for side in baseline patched; do
    phase=test-$side
    echo "== $side =="
    timeout -k 5 75 python3 "$HERE/tests/test_iio442.py" --binary "$WORK/test-$side" \
        --expect "$side" --json-out "$ART/$side.json"
    test -s "$ART/$side.json"
    echo "$phase=PASS rc=0" >> "$ART/summary.txt"
done
echo 'REGRESSION RESULT=PASS' >> "$ART/summary.txt"
echo 'REGRESSION RESULT=PASS'
