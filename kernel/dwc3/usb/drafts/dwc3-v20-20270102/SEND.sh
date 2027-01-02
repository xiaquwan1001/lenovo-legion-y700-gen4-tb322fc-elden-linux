#!/bin/bash
# SEND.sh —— dwc3 v20（cover + 1/4..4/4）投递 shim。
# 入口统一到 kernel/upstream/scripts/send-gate.sh；WP3 真机实测与用户签署/核对完成前勿用 --yes。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/kernel/upstream/scripts/send-gate.sh" send --series "$PWD" "$@"
