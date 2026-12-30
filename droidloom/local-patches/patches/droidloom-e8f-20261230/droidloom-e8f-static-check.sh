#!/bin/sh
# Host-only static self-check for the E8-F SELinux file appearance prep (zero device).
# Usage: sh droidloom-e8f-static-check.sh [repo-root] [pristine-74-tree]
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO=${1:-$(CDPATH= cd -- "$SCRIPT_DIR/../../../.." && pwd)}
PATCHES="$REPO/droidloom/local-patches/patches"
E8F="$PATCHES/droidloom-e8f-20261230"
PATCH="$E8F/0001-e8f-selinux-file-appearance.patch"
E1="$PATCHES/droidloom-e1e2-20261228/0001-e1-expose-sys-module.patch"
E2="$PATCHES/droidloom-e1e2-20261228/0002-e2-clean-cell-environment.patch"
PRISTINE=${2:-}
FAIL=0

pass() { printf 'PASS %s\n' "$1"; }
fail() { printf 'FAIL %s\n' "$1"; FAIL=1; }
check() {
    _check_name=$1
    shift
    if "$@" >/dev/null 2>&1; then pass "$_check_name"; else fail "$_check_name"; fi
}

# 1) payload presence and patch shape
check "patch present" test -s "$PATCH"
check "README present" test -s "$E8F/README.md"
check "patch touches only development.rs" sh -c \
    "test \"\$(grep -c '^+++ ' '$PATCH')\" -eq 1 && grep -q '^+++ b/runtime/droidloom-supervisor/src/development.rs$' '$PATCH'"
check "patch does not touch selinux interposer" sh -c \
    "! grep -qi 'selinux_compat\|selinux-compat\|libdroidloom_selinux_compat' '$PATCH'"
check "patch adds selinux appearance helper" grep -q '^+fn provide_selinux_file_appearance' "$PATCH"
check "patch adds fail-loud placeholder helper" grep -q '^+fn create_read_only_placeholder' "$PATCH"
check "patch makes placeholders mode 0444" grep -q '^+    set_mode(path, 0o444)' "$PATCH"
check "patch leaves /selinux_version absent (ZUXOS baseline)" sh -c \
    "grep -q 'selinux_version is deliberately NOT created' '$PATCH' && grep -q '!root.path().join(\"selinux_version\").exists()' '$PATCH' && ! grep -q 'create_read_only_placeholder(&root.join(\"selinux_version\")' '$PATCH'"
check "patch creates sys/fs/selinux/load+enforce" sh -c \
    "grep -q 'join(\"load\")' '$PATCH' && grep -q 'join(\"enforce\")' '$PATCH'"
check "patch sets epoch-0 timestamps" sh -c \
    "grep -q 'UNIX_EPOCH' '$PATCH' && grep -q 'FileTimes::new()' '$PATCH'"
check "patch adds host unit test" grep -q 'selinux_file_appearance_creates_read_only_placeholders_once' "$PATCH"
check "patch shape (+72/-1, only io import line replaced)" sh -c \
    "grep '^+' '$PATCH' | grep -v '^+++' | wc -l | grep -qx 72 && [ \"\$(grep '^-[^-]' '$PATCH' | wc -l)\" -eq 1 ] && grep -q '^-use std::io::{self, Read, Seek, SeekFrom};$' '$PATCH'"
check "patch sha256 recorded in README" grep -q '4e3457d9fc7cabd433cd4e272ab99edc1aa41c02628b18c049497ab6710c6bc8' "$E8F/README.md"
check "README marks 未上机/未部署" sh -c \
    "grep -q '未上机' '$E8F/README.md' && grep -q '未部署' '$E8F/README.md'"

# 2) repo checkout source (release 61) is not claimed as the 74 baseline
if [ -f "$REPO/droidloom/external/src/droidloom/packaging/arch/version.json" ]; then
    if grep -q '"release": 74' "$REPO/droidloom/external/src/droidloom/packaging/arch/version.json"; then
        pass "repo checkout is release 74"
    else
        pass "repo checkout is not 74 (patch baseline is pristine 74 tree, documented)"
    fi
fi

# 3) apply checks against a pristine v0.1.0-74 source tree when available
if [ -z "$PRISTINE" ]; then
    for candidate in /tmp/droidloom-74-pristine "$REPO/out/droidloom-74-preflight/src"; do
        if [ -f "$candidate/runtime/droidloom-supervisor/src/development.rs" ]; then
            PRISTINE=$candidate
            break
        fi
    done
fi
if [ -n "${PRISTINE:-}" ] && [ -f "$PRISTINE/runtime/droidloom-supervisor/src/development.rs" ]; then
    check "pristine tree development.rs sha" sh -c \
        "sha256sum '$PRISTINE/runtime/droidloom-supervisor/src/development.rs' | grep -q '^c54a9537fd69cb9ddd88ae28d9b3d21b3959c6d019170f128fd103a5d497fa50 '"
    check "E8-F applies to pristine 74" sh -c \
        "cd '$PRISTINE' && git apply --check '$PATCH'"
    check "E1+E8-F apply together" sh -c \
        "cd '$PRISTINE' && git apply --check '$E1' '$PATCH'"
    check "E2+E8-F apply together" sh -c \
        "cd '$PRISTINE' && git apply --check '$E2' '$PATCH'"
    check "E1+E2+E8-F apply together" sh -c \
        "cd '$PRISTINE' && git apply --check '$E1' '$E2' '$PATCH'"
else
    printf 'SKIP pristine 74 source tree not found\n'
fi

if [ "$FAIL" -eq 0 ]; then
    echo "RESULT PASS"
else
    echo "RESULT FAIL"
    exit 1
fi
