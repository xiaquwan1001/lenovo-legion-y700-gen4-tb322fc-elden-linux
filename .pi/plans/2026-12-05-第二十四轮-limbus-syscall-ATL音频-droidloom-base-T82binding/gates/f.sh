#!/usr/bin/env bash
# 2026-12-05 第二十四轮-limbus-syscall-ATL音频-droidloom-base-T82binding lane f 入口（与 a–e 同形）
set -uo pipefail
GATES=$(cd "$(dirname "$0")" && pwd)
. "$GATES/_common.sh"
lane_f
echo "== gate rc=$RC =="
exit "$RC"
