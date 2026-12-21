#!/usr/bin/env bash
# 单 lane 入口：gates/c.sh（由 scripts/round-gate-split.sh 生成）
set -uo pipefail
GATES=$(cd "$(dirname "$0")" && pwd)
. "$GATES/_common.sh"
lane_c
echo "== gate rc=$RC =="
exit "$RC"
