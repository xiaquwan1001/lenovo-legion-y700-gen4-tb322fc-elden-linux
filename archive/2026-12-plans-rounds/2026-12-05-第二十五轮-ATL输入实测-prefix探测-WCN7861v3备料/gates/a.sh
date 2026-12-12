#!/usr/bin/env bash
# 2026-12-05 第二十五轮-ATL输入实测-prefix探测-WCN7861v3备料 lane a 入口（由 scripts/round-new.sh 生成）
set -uo pipefail
GATES=$(cd "$(dirname "$0")" && pwd)
. "$GATES/_common.sh"
lane_a
echo "== gate rc=$RC =="
exit "$RC"
