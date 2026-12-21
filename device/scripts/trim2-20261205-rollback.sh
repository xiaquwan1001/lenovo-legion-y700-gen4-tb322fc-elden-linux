#!/usr/bin/env bash
# 2026-12-05 精简第二轮回滚：把 ~/y700-elden/kernel/cache/trim2/20261205/ 下的出仓件按 device/versions/trim2-20261205.tsv 逆序 mv 回仓根。
# 用法：device/scripts/trim2-20261205-rollback.sh [--dry-run]；幂等（已回滚/缺失的行跳过）。
set -uo pipefail
DRY=0
[ "${1:-}" = "--dry-run" ] && DRY=1
REPO=$(cd "$(dirname "$0")/../.." && pwd)
ARCH="$HOME/y700-elden/kernel/cache/trim2/20261205"
TSV="$REPO/device/versions/trim2-20261205.tsv"
[ -f "$TSV" ] || { echo "missing $TSV" >&2; exit 1; }
rc=0
moved=0
while IFS=$'\t' read -r p b s m; do
	case "$p" in ''|\#*) continue ;; esac
	src="$ARCH/$p"
	dst="$REPO/$p"
	if [ ! -e "$src" ]; then
		[ -e "$dst" ] && continue   # 已回滚，幂等跳过
		echo "缺失归档件且目标也不在: $p" >&2; rc=1; continue
	fi
	if [ "$DRY" = 1 ]; then echo "dry-run: $src -> $dst"; else
		mkdir -p "$(dirname "$dst")"
		mv "$src" "$dst" || { rc=1; continue; }
	fi
	moved=$((moved+1))
done <"$TSV"
echo "回滚 $moved 件（dry-run=$DRY，rc=$rc）"
exit "$rc"
