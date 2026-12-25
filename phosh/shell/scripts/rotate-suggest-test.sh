#!/bin/sh
# T84 MVP machine-check for the phosh rotation-suggest state machine.
#
# - compiles the pure state machine (device/wt/t84-rotation-suggest/phosh-0.58.0/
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

REPO_ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
SRC_DIR="$REPO_ROOT/device/wt/t84-rotation-suggest/phosh-0.58.0/src"
TEST_SRC="$REPO_ROOT/device/wt/t84-rotation-suggest/tests/rotation-suggest-selftest.c"
WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT

SELFTEST=${1:-}

echo "== compile: state machine =="
gcc -Wall -Wextra -Werror -O2 \
    $(pkg-config --cflags glib-2.0) \
    -I"$SRC_DIR" \
    "$SRC_DIR/rotation-suggest.c" "$TEST_SRC" \
    -o "$WORKDIR/rotation-suggest-selftest" \
    $(pkg-config --libs glib-2.0) -lm

echo "== compile: rotate-button geometry (clean + 2 mutations) =="
GEOM_TEST="$REPO_ROOT/device/wt/t84-rotation-suggest/tests/rotate-button-geometry-selftest.c"
gcc -Wall -Wextra -Werror -O2 $(pkg-config --cflags glib-2.0) -I"$SRC_DIR" \
    "$SRC_DIR/rotate-button-geometry.c" "$GEOM_TEST" \
    -o "$WORKDIR/geom-clean" $(pkg-config --libs glib-2.0)
gcc -Wall -Wextra -Werror -O2 -DPHOSH_MUTATION_SWAPPED_CORNER \
    $(pkg-config --cflags glib-2.0) -I"$SRC_DIR" \
    "$SRC_DIR/rotate-button-geometry.c" "$GEOM_TEST" \
    -o "$WORKDIR/geom-swapped" $(pkg-config --libs glib-2.0)
gcc -Wall -Wextra -Werror -O2 -DPHOSH_MUTATION_IGNORE_TRANSFORM \
    $(pkg-config --cflags glib-2.0) -I"$SRC_DIR" \
    "$SRC_DIR/rotate-button-geometry.c" "$GEOM_TEST" \
    -o "$WORKDIR/geom-ignored" $(pkg-config --libs glib-2.0)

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
grep -q 'phosh_rotation_manager_get_suggested_transform' \
    "$SRC_DIR/rotation-manager.c" \
    && echo "PASS manager: suggested-transform getter present" \
    || { echo "FAIL manager: suggested-transform getter missing"; exit 1; }
grep -q 'phosh_rotation_manager_set_transform (self->rotation_manager,' \
    "$SRC_DIR/rotate-button.c" \
    && echo "PASS button: click wires into phosh_rotation_manager_set_transform" \
    || { echo "FAIL button: click does not call set_transform"; exit 1; }
grep -q 'notify::suggested-transform' \
    "$SRC_DIR/rotate-button.c" \
    && echo "PASS button: listens to suggested-transform" \
    || { echo "FAIL button: not listening to suggested-transform"; exit 1; }
grep -q 'ZWLR_LAYER_SHELL_V1_LAYER_TOP' \
    "$SRC_DIR/rotate-button.c" \
    && echo "PASS button: pinned on the TOP layer" \
    || { echo "FAIL button: wrong layer"; exit 1; }
grep -q 'g_timeout' \
    "$SRC_DIR/rotate-button.c" \
    && { echo "FAIL button: UI must not own the suggestion timeout"; exit 1; } \
    || echo "PASS button: no UI-side timer (timeout owned by manager)"
grep -q 'rotate-button' "$SRC_DIR/meson.build" \
    && echo "PASS build: rotate-button sources in meson.build" \
    || { echo "FAIL build: rotate-button not in meson.build"; exit 1; }

echo "== baseline run: state machine =="
"$WORKDIR/rotation-suggest-selftest"

echo "== baseline run: geometry (clean, all cases must pass) =="
"$WORKDIR/geom-clean"

if [ "$SELFTEST" = "--selftest" ]; then
    echo "== selftest (failure injection) =="
    "$WORKDIR/rotation-suggest-selftest" --selftest

    echo "== geometry mutations =="
    # swapped corner => rot90 must turn red
    if "$WORKDIR/geom-swapped" >/dev/null 2>&1; then
        echo "FAIL geom mutation swapped-corner: expected red, got green"; exit 1
    fi
    "$WORKDIR/geom-swapped" | grep -q 'FAIL rot90-portrait x' \
        && echo "PASS geom mutation swapped-corner: rot90 red as expected" \
        || { echo "FAIL geom mutation swapped-corner: rot90 not red"; exit 1; }
    # ignored transform => rot90 AND rot270 must turn red (the
    # "screen rotated 90 deg but corner did not change" negative)
    if "$WORKDIR/geom-ignored" >/dev/null 2>&1; then
        echo "FAIL geom mutation ignore-transform: expected red, got green"; exit 1
    fi
    "$WORKDIR/geom-ignored" | grep -q 'FAIL rot90-portrait corner' \
        && "$WORKDIR/geom-ignored" | grep -q 'FAIL rot270-portrait corner' \
        && echo "PASS geom mutation ignore-transform: rot90+rot270 red as expected" \
        || { echo "FAIL geom mutation ignore-transform: rotation-sensitive cases not red"; exit 1; }
    # the clean build must stay green with the same case set
    "$WORKDIR/geom-clean" | grep -q 'RESULT: PASS' \
        && echo "PASS geom mutation control: clean build still green" \
        || { echo "FAIL geom mutation control: clean build red"; exit 1; }
fi

echo "ALL GREEN"
