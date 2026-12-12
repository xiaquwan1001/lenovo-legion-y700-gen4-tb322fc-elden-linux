#!/bin/bash
# SEND-TEMPLATE.sh —— 已退役（2026-12-12）：投递入口统一到 scripts/send-gate.sh。
#
# 旧的「cp 本模板到系列目录 → 逐封填 send() 段」做法作废。新系列只需要两个文件：
#   ① patches/upstream/<系列>/SEND.conf —— 规格，模板 = patches/upstream/SEND.conf.template
#      （只写 KEY=value：SERIES_NAME / TO / CC，可选 FROM / PATCH_GLOB）
#   ② patches/upstream/<系列>/SEND.sh   —— 3–6 行 shim：
#      exec "$(git rev-parse --show-toplevel)/scripts/send-gate.sh" send --series "$PWD" "$@"
#
# 三道门（preflight receipt / 用户批准 + 内容指纹 / 发送频率）在 gate 里按硬序执行，
# shim 与 `--yes` 都不能绕过（无 force 开关）。receipt 的判据串（PREFLIGHT_OK / VERDICT: FAIL）
# 现在由 scripts/send/gate.sh 消费，本文件不再含执行逻辑。常用命令：
#   scripts/send-gate.sh check   --series patches/upstream/<系列> [--base <tag|sha>] [--tree <pristine>] [--allow-verbose=<理由>] [--date YYYY-MM-DD]
#                                # 跑 preflight，落 receipt；基线开关透传 preflight（未知开关 = rc=2），
#                                # 缺省按 <系列>/BASELINE.tsv 的 tree_ref 别名解析（无映射 = rc=2，不猜）
#   scripts/send-gate.sh request --series patches/upstream/<系列>        # 生成审批申请单
#   scripts/send-gate.sh approve --series patches/upstream/<系列> --by <user>
#   scripts/send-gate.sh status  --series patches/upstream/<系列>
#   scripts/send-gate.sh send    --series patches/upstream/<系列>        # **无 --yes = dry-run**（不真发、不写台账）
#   scripts/send-gate.sh send    --series patches/upstream/<系列> --yes  # 真发（这才发信）
#   bash patches/upstream/<系列>/SEND.sh [--yes]                         # 等价写法
set -uo pipefail
printf '%s\n' \
	'SEND-TEMPLATE.sh 已退役：新系列请用 patches/upstream/SEND.conf.template 建 SEND.conf，' \
	'SEND.sh 只留 3–6 行 shim；入口 = scripts/send-gate.sh（--help 看子命令）。' \
	'详见本文件头注释。'
exit 0
