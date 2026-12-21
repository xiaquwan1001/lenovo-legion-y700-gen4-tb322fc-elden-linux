#!/bin/bash
# SEND.sh —— elden-dts-v14-20261221（v13 的 v2：补 board firmware-name、删 GMU 段）：
# v14-0001-arm64-dts-qcom-sm8750-lenovo-elden-enable-iris-video.patch，基线 ca0eb21c2777（GATES.md）。
# 入口已统一（2026-12-12）：本文件是 send-gate.sh 的 shim；收件面/件 glob/族名见同目录 SEND.conf。
# 用法：bash SEND.sh（= dry-run）/ bash SEND.sh --yes（= 真发，receipt+批准+频率三道门全绿才放）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
exec "$(git rev-parse --show-toplevel)/kernel/upstream/scripts/send-gate.sh" send --series "$PWD" "$@"
