#!/bin/sh
# Static self-test for the layersurface ack/commit patch with negative controls.
# Checks a patched tree (positive) and unpatched/synthetic variants (negative).
set -u

HERE=$(cd "$(dirname "$0")" && pwd)
REPO_ROOT=${REPO_ROOT:-$(git -C "$HERE" rev-parse --show-toplevel 2>/dev/null)}
if [ -z "${REPO_ROOT:-}" ] || [ ! -d "$REPO_ROOT" ]; then
  echo "cannot locate repo root; set REPO_ROOT" >&2
  exit 2
fi
PATCH="$HERE/0001-contrib-layersurface-Commit-after-ack-configure.patch"
CHECK="$HERE/check-layersurface-ack-commit.py"
TREE=${SRC_TREE:-$REPO_ROOT/kernel/cache/build/stevia-osk-ack-20261228}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0

expect() {
  label=$1
  want=$2
  file=$3
  out=$(python3 "$CHECK" "$file" 2>&1)
  got=$?
  if [ "$got" -eq "$want" ]; then
    pass=$((pass + 1))
    printf 'PASS  %-34s %s\n' "$label" "$out"
  else
    fail=$((fail + 1))
    printf 'FAIL  %-34s want rc=%d got rc=%d: %s\n' "$label" "$want" "$got" "$out"
  fi
}

# 1. Patched source tree (positive)
if [ -f "$TREE/src/contrib/layersurface.c" ]; then
  expect "patched-tree" 0 "$TREE/src/contrib/layersurface.c"
else
  echo "SKIP  patched-tree ($TREE not present)"
fi

# 2. Unpatched base file from the patched tree's git HEAD (negative control)
if git -C "$TREE" rev-parse --git-dir >/dev/null 2>&1; then
  git -C "$TREE" show HEAD:src/contrib/layersurface.c > "$TMP/base.c"
  expect "base-unpatched" 1 "$TMP/base.c"
  # 3. Patch applied to a copy of base (positive apply round-trip)
  mkdir -p "$TMP/apply/src/contrib"
  cp "$TMP/base.c" "$TMP/apply/src/contrib/layersurface.c"
  patch -s -p1 -d "$TMP/apply" < "$PATCH"
  expect "patch-applied-copy" 0 "$TMP/apply/src/contrib/layersurface.c"
  if cmp -s "$TMP/apply/src/contrib/layersurface.c" "$TREE/src/contrib/layersurface.c"; then
    pass=$((pass + 1))
    printf 'PASS  %-34s identical to patched tree\n' "patch-roundtrip"
  else
    fail=$((fail + 1))
    printf 'FAIL  %-34s differs from patched tree\n' "patch-roundtrip"
  fi
fi

# 4. Synthetic negatives
cat > "$TMP/ack-only.c" <<'EOF'
static void
layer_surface_configure (void *data, uint32_t serial)
{
  zwlr_layer_surface_v1_ack_configure (surface, serial);
}
EOF
expect "synthetic-ack-only" 1 "$TMP/ack-only.c"

cat > "$TMP/commit-before-ack.c" <<'EOF'
static void
layer_surface_configure (void *data, uint32_t serial)
{
  phosh_layer_surface_wl_surface_commit (self);
  zwlr_layer_surface_v1_ack_configure (surface, serial);
}
EOF
expect "synthetic-commit-before-ack" 1 "$TMP/commit-before-ack.c"

cat > "$TMP/ack-attach.c" <<'EOF'
static void
layer_surface_configure (void *data, uint32_t serial)
{
  zwlr_layer_surface_v1_ack_configure (surface, serial);
  wl_surface_attach (surface, buffer, 0, 0);
  phosh_layer_surface_wl_surface_commit (self);
}
EOF
expect "synthetic-ack-attach" 1 "$TMP/ack-attach.c"

cat > "$TMP/ack-commit.c" <<'EOF'
static void
layer_surface_configure (void *data, uint32_t serial)
{
  zwlr_layer_surface_v1_ack_configure (surface, serial);
  /* state only */
  phosh_layer_surface_wl_surface_commit (self);
}
EOF
expect "synthetic-ack-commit" 0 "$TMP/ack-commit.c"

echo "SUMMARY pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
