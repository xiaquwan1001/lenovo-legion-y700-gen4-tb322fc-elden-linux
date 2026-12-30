#!/bin/sh
# Host-only static self-check for the E1/E2 supervisor prep (zero device).
# Usage: sh droidloom/scripts/droidloom-e1e2-static-check.sh [repo-root]
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO=${1:-$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)}
BINS="$REPO/device/out/droidloom-74-e1e2"
PATCHES="$REPO/droidloom/local-patches/patches/droidloom-e1e2-20261228"
FAIL=0

pass() { printf 'PASS %s\n' "$1"; }
fail() { printf 'FAIL %s\n' "$1"; FAIL=1; }
check() {
    _check_name=$1
    shift
    if "$@" >/dev/null 2>&1; then pass "$_check_name"; else fail "$_check_name"; fi
}

max_glibc() {
    readelf --version-info "$1" 2>/dev/null |
        grep -o 'GLIBC_[0-9.]*' |
        sed 's/^GLIBC_//' |
        sort -Vu |
        tail -1
}

# 1) deployable artifacts: presence, aarch64, GLIBC <= device 2.41, checksum
for variant in baseline e1 e2; do
    for name in droidloom-supervisor droidloomd; do
        bin="$BINS/$variant/$name"
        check "present $variant/$name" test -f "$bin"
        check "aarch64 $variant/$name" sh -c "file '$bin' | grep -q 'ARM aarch64'"
        max=$(max_glibc "$bin" || true)
        if [ -n "$max" ] && awk -v max="$max" 'BEGIN { exit !(max <= 2.41) }'; then
            pass "glibc<=2.41 $variant/$name (max GLIBC_$max)"
        else
            fail "glibc<=2.41 $variant/$name (max='$max')"
        fi
    done
done
check "artifact SHA256SUMS" sh -c "cd '$BINS' && sha256sum -c SHA256SUMS"

# 2) E1-only binary carries the /sys/module exposure and nothing else
e1="$BINS/e1/droidloom-supervisor"
check "e1 symbol expose_module_sysfs" sh -c "nm -C --defined-only '$e1' | grep -q 'development::expose_module_sysfs'"
check "e1 string stat host module sysfs" sh -c "strings -a '$e1' | grep -qF 'stat host module sysfs'"
check "e1 string synthetic module directory" sh -c "strings -a '$e1' | grep -qF 'create synthetic module sysfs directory'"

# 3) E2-only binary carries env_clear helper; CommandEnv::remove is gone
e2="$BINS/e2/droidloom-supervisor"
check "e2 symbol configure_cell_init_environment" sh -c "nm -C --defined-only '$e2' | grep -q 'development::configure_cell_init_environment'"
if nm -C --defined-only "$e2" | grep -q 'CommandEnv::remove'; then
    fail "e2 has no CommandEnv::remove"
else
    pass "e2 has no CommandEnv::remove"
fi
check "e2 keeps DROIDLOOM_CELL and LD_PRELOAD" sh -c "strings -a '$e2' | grep -qF 'DROIDLOOM_CELL' && strings -a '$e2' | grep -qF 'LD_PRELOAD'"
check "e2 unit test present in patch" grep -q 'cell_init_environment_does_not_inherit_host_environment' \
    "$PATCHES/0002-e2-clean-cell-environment.patch"

# 4) patches are on disk and apply to the pristine v0.1.0-74 preflight tree
check "patch E1 present" test -s "$PATCHES/0001-e1-expose-sys-module.patch"
check "patch E2 present" test -s "$PATCHES/0002-e2-clean-cell-environment.patch"
PRISTINE="$REPO/out/droidloom-74-preflight/src"
if [ -d "$PRISTINE" ]; then
    check "patch E1 applies to pristine 74" sh -c "cd '$PRISTINE' && git apply --check '$PATCHES/0001-e1-expose-sys-module.patch'"
    check "patch E2 applies to pristine 74" sh -c "cd '$PRISTINE' && git apply --check '$PATCHES/0002-e2-clean-cell-environment.patch'"
    check "patch E1+E2 apply together" sh -c "cd '$PRISTINE' && git apply --check '$PATCHES/0001-e1-expose-sys-module.patch' '$PATCHES/0002-e2-clean-cell-environment.patch'"
else
    printf 'SKIP pristine source tree %s not present\n' "$PRISTINE"
fi

# 5) in-service 74 artifacts were not overwritten
check "in-service 74 supervisor sha unchanged" sh -c \
    "sha256sum '$REPO/device/out/droidloom-74/runtime-bins/droidloom-supervisor' | grep -q '^9ea1173cc823f4c29bf969dd7ad196ea5efffc7c0e16e3288201a205892be9bc '"

if [ "$FAIL" -eq 0 ]; then
    echo "RESULT PASS"
else
    echo "RESULT FAIL"
    exit 1
fi
