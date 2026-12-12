#!/bin/bash
# SEND.sh —— M8 mdss 全集（4 枚 = cover + 1/3..3/3，2026-12-20 投）：回答 Konrad 对 v5 1/3、2/3 的两条评审
# （1/3 binding diff 描述改 "second MDSS core reset (DISP_CC_MDSS_CORE_INT2_BCR)"；2/3 合成一行 84 列并删
# 「单 reset 设备行为不变」安抚句；3/3 与 v5 逐字节相同、保留三个 Reviewed-by）。前身 m8-mdss-v6-20261202/ 已 SUPERSEDED。
# 入口已统一（2026-12-12）：本文件是 scripts/send-gate.sh 的 shim；收件面/件 glob/族名见同目录 SEND.conf。
# 用法：bash SEND.sh（= dry-run）/ bash SEND.sh --yes（= 真发，receipt+批准+频率三道门全绿才放）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/scripts/send-gate.sh" send --series "$PWD" "$@"
