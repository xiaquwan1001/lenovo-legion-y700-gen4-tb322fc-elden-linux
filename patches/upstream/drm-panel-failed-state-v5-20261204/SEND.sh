#!/bin/bash
# SEND.sh —— drm/panel failed-prepare core 补丁 v2（1 枚，基线 drm-misc-next a5646fb）
#
# ★本目录是**待发修订件**（v1 已实发 = patchwork 15051099）：本脚本主动 `exit 99`，
#   无论传什么参数都不会发信。
#   放行条件（缺一不可）：
#     1) 用目标树现跑 scripts/get_maintainer.pl 取收件人（DRM PANEL DRIVERS:
#        Neil Armstrong / Jessica Zhang / dri-devel@lists.freedesktop.org；DRM DRIVERS: David Airlie / Simona Vetter）；
#     2) scripts/send-preflight.sh --name drm-panel-failed-state-v5-20261204 --series <本目录> 通过；
#     3) scripts/send-approval.sh --request --series <本目录> 拿到用户二次核对批准（含内容指纹），
#        `--approve --by <user>` 落 versions/send-approvals.tsv。
#   在此之前，任何 `git send-email` 都属越权。
set -uo pipefail
cd "$(dirname "$0")" || exit 1

cat <<'MSG'
SEND.sh: 本系列未获外发批准，脚本硬编码 exit 99（不发信）。
待发状态见 README.md；放行流程见本文件头部注释。
MSG
exit 99
