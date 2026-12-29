#!/bin/sh
# Host-only evidence runner for iio-sensor-proxy re-entrancy (2026-12-29).
# Runs, from the repo root:
#   1. the new re-entrancy regression 3x (baseline = 5-stack+#442, patched = +guard)
#   2. the existing #442 regression 3x, unmodified, with artifacts redirected to
#      the new artifacts tree so the old artifacts directory is not touched.
# Fails immediately on any non-zero run.
set -eu
export LC_ALL=C
HERE=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH='' cd -- "$HERE/../../.." && pwd)
SRC_TREE=${SRC_TREE:-/tmp/iio-fdo}
export SRC_TREE
ART="$ROOT/sensors-userspace/reports/artifacts/iio-442-reentrancy-20261229"
mkdir -p -- "$ART/logs" "$ART/old442"
LOG="$ART/logs/host-regression-$(date -u +%Y%m%dT%H%M%SZ).txt"
: > "$LOG"
exec >> "$LOG" 2>&1

echo "== new re-entrancy regression (3x) =="
i=1
while [ "$i" -le 3 ]; do
    echo "-- new run $i --"
    ART_DIR="$ART" sh "$ROOT/sensors-userspace/patches/iio-442-reentrancy-20261229/run-regression.sh"
    echo "NEW_RUN_$i rc=0"
    i=$((i + 1))
done

echo "== existing #442 regression (3x, unmodified script) =="
i=1
while [ "$i" -le 3 ]; do
    echo "-- old #442 run $i --"
    ART_DIR="$ART/old442" sh "$ROOT/sensors-userspace/patches/iio-442-20261229/run-regression.sh"
    echo "OLD442_RUN_$i rc=0"
    i=$((i + 1))
done

echo "ALL_HOST_REGRESSIONS=PASS new=3/3 old442=3/3"
