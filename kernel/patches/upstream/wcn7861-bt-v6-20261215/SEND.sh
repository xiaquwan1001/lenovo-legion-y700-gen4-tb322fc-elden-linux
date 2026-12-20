#!/bin/bash
# SEND.sh —— WCN7861 Bluetooth v6（单补丁：qcom,wcn7850-bt binding；内容同 v5，仅 commit message 回应 sashiko）
# 入口 = scripts/send-gate.sh 的 shim；收件面/件 glob/族名见同目录 SEND.conf。
# 用法：bash SEND.sh（= dry-run）/ bash SEND.sh --yes（= 真发，receipt+批准+频率三道门全绿才放）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/scripts/send-gate.sh" send --series "$PWD" "$@"
