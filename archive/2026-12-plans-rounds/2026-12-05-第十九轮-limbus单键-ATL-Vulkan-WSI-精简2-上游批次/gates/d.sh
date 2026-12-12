#!/usr/bin/env bash
# 2026-12-05 第十九轮-limbus单键-ATL-Vulkan-WSI-精简2-上游批次 lane d 入口（由 scripts/round-new.sh 生成）
set -uo pipefail
GATES=$(cd "$(dirname "$0")" && pwd)
. "$GATES/_common.sh"
lane_d
echo "== gate rc=$RC =="
exit "$RC"
