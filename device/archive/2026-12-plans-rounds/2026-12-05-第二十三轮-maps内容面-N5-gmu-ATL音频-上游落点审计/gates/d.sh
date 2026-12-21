#!/usr/bin/env bash
# 2026-12-05 第二十三轮-maps内容面-N5-gmu-ATL音频-上游落点审计 lane d 入口（由 scripts/round-new.sh 生成）
set -uo pipefail
GATES=$(cd "$(dirname "$0")" && pwd)
. "$GATES/_common.sh" || { echo "FAIL: _common.sh 加载失败"; exit 1; }
declare -F lane_d >/dev/null 2>&1 || { echo "FAIL: lane_d 未定义（语法错）"; exit 1; }
lane_d
echo "== gate rc=$RC =="
exit "$RC"
