#!/bin/sh
# T84 MVP machine-check for the phosh rotation-suggest state machine.
#
# - compiles the pure state machine (wt/t84-rotation-suggest/phosh-0.58.0/
#   src/rotation-suggest.c) plus the standalone selftest binary
# - runs the 6 baseline cases
# - with --selftest, additionally injects broken configs (tilt threshold
#   broken / flat guard removed / debounce disabled) and verifies the
#   corresponding case turns red (mutation detection)
# - asserts the manager-side third state (locked + suggesting keeps the
#   accelerometer claimed) is present in the wired rotation-manager.c
#
# Exit 0 = all green.

set -e

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
SRC_DIR="$REPO_ROOT/wt/t84-rotation-suggest/phosh-0.58.0/src"
TEST_SRC="$REPO_ROOT/wt/t84-rotation-suggest/tests/rotation-suggest-selftest.c"
WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT

SELFTEST=${1:-}

echo "== compile =="
gcc -Wall -Wextra -Werror -O2 \
    $(pkg-config --cflags glib-2.0) \
    -I"$SRC_DIR" \
    "$SRC_DIR/rotation-suggest.c" "$TEST_SRC" \
    -o "$WORKDIR/rotation-suggest-selftest" \
    $(pkg-config --libs glib-2.0) -lm

echo "== static assertion: manager third state (locked + suggesting keeps sensor) =="
grep -q 'orientation_locked && !self->rotation_suggestions_enabled' \
    "$SRC_DIR/rotation-manager.c" \
    && echo "PASS manager: third state bypasses the lock release branch" \
    || { echo "FAIL manager: third state missing"; exit 1; }
grep -q 'rotation_suggest_maybe_start (self);' \
    "$SRC_DIR/rotation-manager.c" \
    && echo "PASS manager: suggestion polling wired into claim/mode/lock transitions" \
    || { echo "FAIL manager: polling not wired"; exit 1; }
grep -q 'suggested-transform' \
    "$SRC_DIR/rotation-manager.c" \
    && echo "PASS manager: suggested-transform property present" \
    || { echo "FAIL manager: property missing"; exit 1; }

echo "== baseline run =="
"$WORKDIR/rotation-suggest-selftest"

if [ "$SELFTEST" = "--selftest" ]; then
    echo "== selftest (failure injection) =="
    "$WORKDIR/rotation-suggest-selftest" --selftest
fi

echo "ALL GREEN"
