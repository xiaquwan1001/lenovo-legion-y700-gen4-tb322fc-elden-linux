#!/usr/bin/env bash
# 单 lane 入口：gates/b.sh（由 scripts/round-gate-split.sh 生成）
set -uo pipefail
GATES=$(cd "$(dirname "$0")" && pwd)
. "$GATES/_common.sh"
lane_b
echo "== gate rc=$RC =="
exit "$RC"
