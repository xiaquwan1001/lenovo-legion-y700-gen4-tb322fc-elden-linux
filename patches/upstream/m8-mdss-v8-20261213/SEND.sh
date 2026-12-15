#!/bin/bash
# SEND.sh —— M8 mdss v8（4 枚 = cover + 1/3..3/3）：1/3 = r108 per-variant 形态（mdss-common.yaml 的 resets
# minItems: 1 + items 两条通用 description；其余 28 个平台 schema 加 resets: maxItems: 1；
# qcom,sm8750-mdss.yaml 加 resets: minItems: 2 + example 两枚 reset），状态 = 未外发/待发/待批；
# 2/3、3/3 与 v7 逐字节相同（仅 Subject 版本号变 v8）。
# 发信日（最早 2026-12-18 UTC）先跑 send-gate.sh check；msg-style 现为全 GREEN（0003 也已过）。
# 入口已统一（2026-12-12）：本文件是 scripts/send-gate.sh 的 shim；收件面/件 glob/族名见同目录 SEND.conf。
# 用法：bash SEND.sh（= dry-run）/ bash SEND.sh --yes（= 真发，receipt+批准+频率三道门全绿才放）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/scripts/send-gate.sh" send --series "$PWD" "$@"
