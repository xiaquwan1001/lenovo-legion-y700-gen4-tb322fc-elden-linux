#!/bin/bash
# SEND.sh —— r80-q6apm-check-20261211（单枚，新线程；2026-12-11 第八十轮备料，12-12 r81 补出投递面）：
# 0001-ASoC-qcom-qdsp6-q6apm-check-the-return-value-of-comm.patch（15+/4−，只改 sound/soc/qcom/qdsp6/q6apm.c，
# 基线 v7.4-base = a2a317968，见 BASELINE.tsv）。
# 入口已统一（2026-12-12）：本文件是 scripts/send-gate.sh 的 shim；收件面/件 glob/族名见同目录 SEND.conf。
# 用法：bash SEND.sh（= dry-run）/ bash SEND.sh --yes（= 真发，receipt+批准+频率三道门全绿才放）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/scripts/send-gate.sh" send --series "$PWD" "$@"
