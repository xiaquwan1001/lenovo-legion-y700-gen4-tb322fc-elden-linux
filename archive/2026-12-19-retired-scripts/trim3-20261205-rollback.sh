#!/usr/bin/env bash
# trim3-20261205-rollback.sh — 把 2026-12-05 第三批出仓的 TASKS/sessions 会话件按账逐件 mv 回仓根。
# 账 = versions/trim3-20261205.tsv（relpath\tytes\tsha256\tmtime；# 开头为注释行）。
# 幂等：已在仓内的跳过；仓内与归档双侧都缺的报 WARN 不中断。--dry-run 只预览不落盘。
set -uo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
TSV="$REPO/versions/trim3-20261205.tsv"
ARCH="$HOME/elden-cache/trim3/20261205"
DRY=0
[ "${1:-}" = "--dry-run" ] && DRY=1
[ -s "$TSV" ] || { echo "FATAL: 缺账 $TSV" >&2; exit 2; }
n=0; done_n=0; skip_n=0; warn_n=0
while IFS=$'\t' read -r rel bytes sha mt; do
	case "$rel" in ''|'#'*) continue ;; esac
	n=$((n+1))
	dst="$REPO/$rel"; src="$ARCH/$rel"
	if [ -f "$dst" ]; then skip_n=$((skip_n+1)); continue; fi
	if [ ! -f "$src" ]; then echo "WARN: 双侧缺失 $rel" >&2; warn_n=$((warn_n+1)); continue; fi
	if [ "$DRY" = 1 ]; then echo "dry-run: $src -> $rel"; else
		mkdir -p "$(dirname "$dst")"
		mv "$src" "$dst" || { echo "FAIL: mv $src" >&2; exit 1; }
	fi
	done_n=$((done_n+1))
done < "$TSV"
echo "== trim3 回滚：账 $n 行，本次移动 $done_n，已在仓跳过 $skip_n，双侧缺失 $warn_n（dry-run=$DRY）=="
[ "$warn_n" = 0 ] || exit 1
exit 0
