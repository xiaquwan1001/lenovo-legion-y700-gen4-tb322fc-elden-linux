#!/bin/bash
# vk-alloc.sh — vk 号分配 + 提交钩子安装（项目特有，pi-subagents 原生无对应）。
#
# 为什么只剩这两件事（2026-12-08 仓库重整 C1）：
#   旧的 `scripts/lane.sh` 同时管「worktree+分支的创建/收尾/合并」与「vk 号分配」。
#   前者已被 pi-subagents 原生覆盖（`subagent({worktree:true})`、`lane.status`、
#   `lane.recordMerge`、`worktree.cleanup`，见 `~/.pi/agent/npm/node_modules/pi-subagents/docs/configuration.md`），
#   继续自建只会两套口径；后者（对 `kernel/build/versions/vk-registry.tsv` 的 flock 单调分配 + trailer 校验配套）
#   是项目特产，原生没有 ⇒ 只把这半留成独立入口。
#
# usage:
#   device/scripts/vk-alloc.sh install              # 指向本仓 .githooks（幂等）+ 内核树同样装 commit-msg
#   device/scripts/vk-alloc.sh alloc [lane] [note]  # 原子保留下一个 vkN（flock），打印 `vk<N>`
#
# Env: KERNEL_REPO（默认 <main>/geekidos-linux）
# 兼容：`scripts/lane.sh alloc` / `scripts/lane.sh install` 会转发到这里（旧脚本与文档引用不必改）。
set -euo pipefail

repo_root() { git worktree list --porcelain | sed -n 's/^worktree //p' | head -1; }
ROOT=$(repo_root)
[ -n "$ROOT" ] || { echo "vk-alloc.sh: not in a git repo" >&2; exit 1; }
KERNEL_REPO=${KERNEL_REPO:-$ROOT/kernel/geekidos-linux}
REGISTRY=$ROOT/kernel/build/versions/vk-registry.tsv
LANES=$ROOT/.pi/lanes

die() { echo "vk-alloc.sh: $*" >&2; exit 1; }

cmd_install() {
	mkdir -p "$ROOT/kernel/build/versions" "$LANES"
	[ -f "$REGISTRY" ] || printf '# vk-registry.tsv — global monotonic version ledger (SSOT for vkN)\n# vk\tlane\tdate\tnote\n' > "$REGISTRY"
	# absolute path: relative hooksPath breaks inside linked worktrees (resolves to worktree root)
	git -C "$ROOT" config core.hooksPath "$ROOT/.githooks"
	echo "[vk] main repo core.hooksPath=$ROOT/.githooks"
	if [ -d "$KERNEL_REPO/.git" ]; then
		cp "$ROOT/.githooks/commit-msg" "$KERNEL_REPO/.git/hooks/commit-msg"
		chmod +x "$KERNEL_REPO/.git/hooks/commit-msg"
		echo "[vk] kernel commit-msg hook installed"
	fi
	echo "[vk] registry: $REGISTRY"
}

cmd_alloc() {
	local lane=${1:-adhoc} note=${2:-}
	mkdir -p "$(dirname "$REGISTRY")" "$LANES"
	[ -f "$REGISTRY" ] || printf '# vk-registry.tsv — global monotonic version ledger (SSOT for vkN)\n# vk\tlane\tdate\tnote\n' > "$REGISTRY"
	exec 9>>"$REGISTRY.lock"
	flock 9
	local last
	last=$(awk -F'\t' '/^vk[0-9]+/ {gsub(/^vk/,"",$1); if ($1+0>m) m=$1+0} END{print m+0}' "$REGISTRY")
	local n=$((last+1))
	printf 'vk%s\t%s\t%s\t%s\n' "$n" "$lane" "$(date +%F)" "$note" >> "$REGISTRY"
	echo "vk$n"
}

case "${1:-}" in
	install) shift; cmd_install "$@" ;;
	alloc)   shift; cmd_alloc "$@" ;;
	''|-h|--help|help)
		sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'
		[ -n "${1:-}" ] || exit 0 ;;
	*) die "未知子命令 '$1'（只有 install / alloc；worktree 生命周期改用 subagent({worktree:true})，见 .pi/CONCURRENCY.md）" ;;
esac
