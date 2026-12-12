#!/usr/bin/env bash
# 2026-12-05 第二十四轮-limbus-syscall-ATL音频-droidloom-base-T82binding lane c 入口（由 scripts/round-new.sh 生成）
set -uo pipefail
GATES=$(cd "$(dirname "$0")" && pwd)
. "$GATES/_common.sh"
lane_c
echo "== gate rc=$RC =="
exit "$RC"
