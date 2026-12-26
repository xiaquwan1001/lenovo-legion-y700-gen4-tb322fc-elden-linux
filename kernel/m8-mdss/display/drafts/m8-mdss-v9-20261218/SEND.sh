#!/bin/bash
# SEND.sh —— M8 mdss v9（4 枚 = cover + 1/3..3/3）：v9 处理 v8 sashiko 评审
# （1/3 补 sm7250 maxItems: 1 并改掉 SM8750-only 断言；2/3 fwnode_reset_control_array_get
#  + reset_control_put 立即释放；3/3 文本不变保留三个 Reviewed-by）。
# 入口已统一（2026-12-12）：本文件是 scripts/send-gate.sh 的 shim；收件面/件 glob/族名见同目录 SEND.conf。
# 用法：bash SEND.sh（= dry-run）/ bash SEND.sh --yes（= 真发，receipt+批准+频率三道门全绿才放）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/scripts/send-gate.sh" send --series "$PWD" "$@"
