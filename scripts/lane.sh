#!/bin/bash
# lane.sh — **兼容外壳**（2026-12-08 仓库重整 C1 收窄；只剩 alloc/install 转发）。
#
# 旧版本脚本（163 行）同时管 worktree/分支生命周期与 vk 号分配。worktree 那半边已被
# pi-subagents 原生覆盖（`subagent({worktree:true})`、`lane.status`/`lane.recordMerge`、
# `worktree.cleanup`；文档见 `~/.pi/agent/npm/node_modules/pi-subagents/docs/configuration.md`），
# 故只保留项目特有的 vk 分配，实现搬到 `scripts/vk-alloc.sh`；本文件仅为**旧引用不破**而存在
# （22 处文档/脚本仍写 `scripts/lane.sh <子命令>`）。
#
# usage:
#   scripts/lane.sh alloc [lane] [note]   # → scripts/vk-alloc.sh alloc
#   scripts/lane.sh install               # → scripts/vk-alloc.sh install
#   其它子命令（new/list/done/merge/remove）：**已退役**，打印迁移指引并以 2 退出。
#
# 为什么不再提供 worktree 子命令：两套工作树管理会打架（`git worktree list` 实测只剩 main、
# `base/*` 标签最新停在 2026-10-27、41 天零真实使用）。并发隔离用原生 `worktree: true`；
# lane 记录与合并证据用 `lane.*` 动作。
set -uo pipefail

SELF_DIR=$(cd "$(dirname "$0")" && pwd)

retired() {
	cat >&2 <<'EOF'
lane.sh: 该子命令已退役（2026-12-08 仓库重整 C1）。
  · 并发工作树隔离 → subagent({ worktree: true })（pi-subagents 原生，自动 branch/cleanup）
  · lane 记录/合并证据 → lane.status / lane.recordMerge / worktree.cleanup（同上原生）
  · vk 号分配（项目特有，仍可用）→ scripts/vk-alloc.sh alloc [lane] [note]
  · 提交 trailer 校验 → .githooks/commit-msg（不变）
  口径：.pi/CONCURRENCY.md §1–§3
EOF
	exit 2
}

case "${1:-}" in
	alloc|install)
		sub=$1; shift
		exec "$SELF_DIR/vk-alloc.sh" "$sub" "$@"
		;;
	''|-h|--help|help)
		sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'
		exit 0
		;;
	*) retired ;;
esac
