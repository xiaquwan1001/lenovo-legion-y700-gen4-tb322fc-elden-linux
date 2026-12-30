#!/usr/bin/env bash
# Reproduce the r74/0002-guarded prototype (option C) of the 2026-12-28 triage.
# Host-only (vscreen headless lob-remake); no device, no network send, no system paths.
# Builds a new prefix = prefix-cumulative + 0002-resources-sdk-guarded.patch (single api-impl.jar
# swap) and runs the guarded prefix on 4 corpus APKs (2 targets + 2 controls).
#
# Usage: bash atl/api-impl/drafts/atl-r74-0002-triage-20261228/repro-guard.sh [--build-only|--run-only]
set -uo pipefail

SELF_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SELF_DIR/../../../.." && pwd)"
OUT_ROOT="${ATL_TRIAGE_OUT:-$REPO_ROOT/device/out/atl-triage-20261228}"
BASE_PREFIX="${ATL_BASE_PREFIX:-$REPO_ROOT/device/out/atl-coverage-r138-20261228/prefix-cumulative}"
TREE="${ATL_TREE:-$REPO_ROOT/device/out/atl-coverage-r138-20261228/src/android_translation_layer}"
GUARD_PREFIX="$OUT_ROOT/prefix-guard"
WORK="$OUT_ROOT/patch-work-guard"
APK_DIR="${ATL_APK_DIR:-$REPO_ROOT/device/out/atl-20261204/src/atl_test_apks}"
PATCH="$SELF_DIR/0002-resources-sdk-guarded.patch"
APKS="${ATL_APKS:-com.leocardz.multitouch.test_19 views_widgets_samples_flower_finder demo_app org.happysanta.gd_29}"

mode="all"
[ "${1:-}" = "--build-only" ] && mode="build"
[ "${1:-}" = "--run-only" ] && mode="run"

if [ "$mode" != "run" ]; then
  # hardlink copy to avoid copying the ~784 MB prefix; rm the jar so the script writes a new inode
  mkdir -p "$OUT_ROOT"
  if [ ! -d "$GUARD_PREFIX" ]; then
    cp -al "$BASE_PREFIX" "$GUARD_PREFIX" || exit 2
  fi
  rm -f "$GUARD_PREFIX/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar"
  ATL_TREE="$TREE" bash "$REPO_ROOT/atl/api-impl/scripts/atl-api-impl-patch.sh" \
    --work "$WORK" --out-prefix "$GUARD_PREFIX" --base-prefix "$BASE_PREFIX" --patch "$PATCH" || exit 1
fi

if [ "$mode" != "build" ]; then
  mkdir -p "$OUT_ROOT/runs-guard"
  for apk in $APKS; do
    echo "=== $apk"
    ATL_PREFIX="$GUARD_PREFIX" ATL_P2_OUT="$OUT_ROOT/runs-guard" \
      timeout -k 10 170 bash "$REPO_ROOT/atl/runtime/scripts/atl-sandbox.sh" --run "$APK_DIR/$apk.apk" -t 75 >/dev/null 2>&1
    rc=$?
    echo "rc=$rc"
    sed -n '1,5p' "$OUT_ROOT/runs-guard/$apk/verdict.txt" 2>/dev/null
  done
fi
