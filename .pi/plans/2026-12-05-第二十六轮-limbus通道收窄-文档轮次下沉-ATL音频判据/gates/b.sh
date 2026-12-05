#!/usr/bin/env bash
# 2026-12-05 第二十六轮-limbus通道收窄-文档轮次下沉-ATL音频判据 lane b 入口（由 scripts/round-new.sh 生成）
set -uo pipefail
GATES=$(cd "$(dirname "$0")" && pwd)
. "$GATES/_common.sh"
lane_b
echo "== gate rc=$RC =="
exit "$RC"
