#!/bin/bash
# SEND.sh —— aw88461 v4 delta（单枚增量；2026-12-24 备料，2026-12-24 用户批准发送）
# 入口 = kernel/upstream/scripts/send-gate.sh（分仓后路径；旧 scripts/ 顶层已不存在）。
# 用法：bash SEND.sh（= dry-run）/ bash SEND.sh --yes（= 真发，receipt+批准+频率三道门全绿才放）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/kernel/upstream/scripts/send-gate.sh" send --series "$PWD" "$@"
