#!/bin/bash
# SEND.sh —— dwc3 v19（cover + 1/3..3/3）投递 shim。
# 收件面/件 glob/族名见同目录 SEND.conf；入口统一到 kernel/upstream/scripts/send-gate.sh。
# 用法：bash SEND.sh（= dry-run） / bash SEND.sh --yes（= 真发；receipt+批准+频率三道门全绿才放）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/kernel/upstream/scripts/send-gate.sh" send --series "$PWD" "$@"
