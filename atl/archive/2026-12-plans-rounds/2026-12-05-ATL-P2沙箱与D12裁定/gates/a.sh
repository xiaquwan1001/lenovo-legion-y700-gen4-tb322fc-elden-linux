#!/usr/bin/env bash
# 2026-12-05 ATL-P2沙箱与D12裁定 lane a 入口（由 scripts/round-new.sh 生成）
set -uo pipefail
GATES=$(cd "$(dirname "$0")" && pwd)
. "$GATES/_common.sh"
lane_a
echo "== gate rc=$RC =="
exit "$RC"
