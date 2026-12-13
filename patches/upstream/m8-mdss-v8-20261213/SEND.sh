#!/bin/bash
# SEND.sh —— M8 mdss v8（4 枚 = cover + 1/3..3/3）：1/3 = **v7 形态**（mdss-common.yaml 的 resets 加
# minItems: 1 + items 两条通用 description；qcom,sm8750-mdss.yaml 不再定义 resets，只改 example）；
# 2/3、3/3 与 v7 逐字节相同（仅 Subject 版本号变 v8）。v8 首版的平台侧 minItems/maxItems:2 已作废。
# SEND 时须带 --allow-verbose（0003 的 msg-style RED = 冻结文本），理由见 README §3。
# 入口已统一（2026-12-12）：本文件是 scripts/send-gate.sh 的 shim；收件面/件 glob/族名见同目录 SEND.conf。
# 用法：bash SEND.sh（= dry-run）/ bash SEND.sh --yes（= 真发，receipt+批准+频率三道门全绿才放）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/scripts/send-gate.sh" send --series "$PWD" "$@"
