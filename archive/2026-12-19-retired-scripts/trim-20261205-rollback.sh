#!/usr/bin/env bash
# trim-20261205-rollback.sh — 第十八轮仓库精简的回滚器（把 2026-12-05 移出仓的件搬回原位）
#
# 为什么存在：本轮把 `runs/laneBootAnalyze`、`runs/laneDeviceV3`、`SESSIONS/archive/` 以及
# `.pi/plans/` 孤儿件**移出仓**（不是删）到 `~/elden-cache/trim/20261205/`，账在
# `versions/trim-20261205.tsv`（每行 `<relpath>\t<bytes>\t<sha256>\t<mtime>`，relpath 相对仓根）。
# 回滚 = 逆序 mv 回仓根；归档根里逐目录的 `MANIFEST.tsv` 保留逐文件 sha 供核对。
#
# 用法：
#   scripts/trim-20261205-rollback.sh [--dry-run] [--tsv FILE] [--archive DIR]
# 退出码：0 = 全部回滚（或 dry-run 可执行）；1 = 有行回不去（目标已存在/归档件缺失）；2 = 用法错
# 幂等：已在仓内的行跳过（视为已回滚）。
set -uo pipefail

SELF=$(basename "$0")
DRY=0
TSV=$(cd "$(dirname "$0")/.." && pwd)/versions/trim-20261205.tsv
ARCHIVE="$HOME/elden-cache/trim/20261205"
ROOT=$(cd "$(dirname "$0")/.." && pwd)

usage() { sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; }
while [ $# -gt 0 ]; do
	case "$1" in
	--dry-run) DRY=1 ;;
	--tsv) shift; TSV=${1:?} ;;
	--archive) shift; ARCHIVE=${1:?} ;;
	-h | --help) usage; exit 0 ;;
	*) echo "用法：$SELF [--dry-run] [--tsv FILE] [--archive DIR]" >&2; exit 2 ;;
	esac
	shift
done

[ -s "$TSV" ] || { echo "缺账 $TSV" >&2; exit 2; }
[ -d "$ARCHIVE" ] || { echo "缺归档根 $ARCHIVE" >&2; exit 2; }

rc=0
n_ok=0
n_skip=0
mapfile -t lines < <(tac "$TSV")   # 逆序：后移的先回
for line in "${lines[@]}"; do
	case "$line" in ''|\#*) continue ;; esac
	rel=${line%%$'\t'*}
	dst="$ROOT/$rel"
	src="$ARCHIVE/$rel"
	if [ -e "$dst" ]; then
		echo "  skip 已在仓内: $rel"
		n_skip=$((n_skip + 1))
		continue
	fi
	if [ ! -e "$src" ]; then
		echo "  FAIL 归档件缺失: $rel" >&2
		rc=1
		continue
	fi
	if [ "$DRY" = 1 ]; then
		echo "  would mv $src -> $dst"
	else
		mkdir -p "$(dirname "$dst")" || { rc=1; continue; }
		mv "$src" "$dst" || { echo "  FAIL mv $rel" >&2; rc=1; continue; }
		echo "  moved back: $rel"
	fi
	n_ok=$((n_ok + 1))
done
echo "== rollback ${DRY:+dry-run }ok=$n_ok skip=$n_skip rc=$rc =="
echo "回滚后建议核对：du -sh runs SESSIONS; git status --short"
exit "$rc"
