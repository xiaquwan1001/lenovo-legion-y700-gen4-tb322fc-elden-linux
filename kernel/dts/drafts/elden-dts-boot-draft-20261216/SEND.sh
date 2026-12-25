#!/bin/bash
# SEND.sh —— elden-dts-boot-draft-20261216 的 send-gate shim（收件面/件 glob/族名见 SEND.conf）。
# 用法：bash SEND.sh（= dry-run）/ bash SEND.sh --yes（= 真发，receipt+批准+频率三道门全绿才放）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/kernel/upstream/scripts/send-gate.sh" send --series "$PWD" "$@"
