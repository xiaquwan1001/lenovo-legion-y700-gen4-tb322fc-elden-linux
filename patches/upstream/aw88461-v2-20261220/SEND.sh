#!/bin/bash
# SEND.sh —— aw88461 v2（cover + 11 枚；2026-12-12 备料）：完整重投，取代 2026-12-11T03:58:26Z 那批
# follow-up（cover + 10），不是叠在它之后的增量。排序 = Marco 要的「fixes 先行、cleanups 之后」：
# 0001–0005 fix，0006–0011 cleanup；pre-image = v3 合入后的树 f8943fa8851c（BASELINE.tsv），件在 series/ 下。
# 入口已统一（2026-12-12）：本文件是 scripts/send-gate.sh 的 shim；收件面/件 glob/族名见同目录 SEND.conf。
# 用法：bash SEND.sh（= dry-run）/ bash SEND.sh --yes（= 真发，receipt+批准+频率三道门全绿才放）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/scripts/send-gate.sh" send --series "$PWD" "$@"
