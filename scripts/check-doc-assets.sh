#!/bin/bash
# check-doc-assets.sh — 文档里用反引号写出的资产路径必须真实存在。
#
# 立此脚本的原因（2026-10-27）：
#   三条 lane（aw86927-series / b5-resoc / devcam-ab）的产物（patches/ reports/ scripts/）
#   提交在各自 worktree 分支上，主仓 main 只写了一句收口总结 ⇒ TASKS/README.md §7 与
#   reports/upstream-status-20261027.md 里引用的一批路径在主仓**不存在**。
#   文档指向不存在的路径时，下一个会话会照着路径找、找不到，然后重做一遍。
#
# 判据：扫指定文档里被反引号包住的 `patches/...` `reports/...` `scripts/...` 等 token，
#       逐个检查存在性；**前缀截断**（如 `patches/0011`、`patches/dt/0002`）按 glob 前缀解析，
#       命中即算存在（2026-11-26 收紧：前缀命中数 >3 视为宽前缀 ⇒ 判 MISSING，见审计 A15）；
#       带通配/占位符（`*` `{` `<` `…`）的 token 跳过。
# 豁免：scripts/doc-assets-allowlist.txt，每行 `<path><TAB><理由>`。
#
# 用法：
#   scripts/check-doc-assets.sh            # 默认扫描入口文档 + 最新 upstream 状态页
#   scripts/check-doc-assets.sh FILE...    # 只扫给定文件
#   scripts/check-doc-assets.sh --list     # 打印将要扫描的文件
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

ALLOWLIST=scripts/doc-assets-allowlist.txt

default_files() {
	# TASKS 台账 2026-11-26 拆为「索引 + 章节」：README 只留 §0 与路由表，
	# §1–§7 正文在下列章节文件里，必须逐个扫（§7 的资产路径不能失去校验）。
	for f in TASKS/README.md TASKS/G1.md TASKS/G2.md TASKS/NEXT.md \
	         TASKS/GAPS.md TASKS/ANDROID-COMPAT.md TASKS/UPSTREAM.md; do
		[ -f "$f" ] && printf '%s\n' "$f"
	done
	# 维度文件 = §4.0 表原行逐字搬家（2026-11-26），资产路径同样要校验
	ls TASKS/dim/*.md 2>/dev/null
	# §4.0a 开放项 = 原行逐字搬家（2026-11-29），资产路径同样要校验
	ls TASKS/next/*.md 2>/dev/null
	[ -f INDEX.md ] && printf '%s\n' INDEX.md
	[ -f DEVICE/README.md ] && printf '%s\n' DEVICE/README.md
	[ -f PITFALLS/README.md ] && printf '%s\n' PITFALLS/README.md
	# 当前页 = 文件名最大的 upstream-status-YYYYMMDD.md
	ls reports/upstream-status-*.md 2>/dev/null | sort | tail -1
	# 2026-12-08 仓库重整 lane C B0：墓碑 README 与资源台账也在扫描面。
	# 原因：`patches/upstream/*/README.md` 里 53 处指针指向一个从不存在的
	# `.pi/plans/2026-12-01-patch-dir-archive-candidates.md`，三周无人发现——扫描面缺这两类文件。
	ls patches/upstream/*/README.md 2>/dev/null
	[ -f RESOURCES/README.md ] && printf '%s\n' RESOURCES/README.md
	# 2026-12-08 仓库重整 C4：已封账 T##/D## 正文下沉件（正文离开 TASKS/next|dim 后，
	# 资产路径不能因此失去校验面；ALL sessions 里另有 48 处历史死指针，故只收这一个新件）。
	[ -f TASKS/sessions/2026-12-08-已封账T-D文下沉.md ] && printf '%s\n' TASKS/sessions/2026-12-08-已封账T-D文下沉.md
	# 2026-12-08 仓库重整批次 4 lane A：`INDEX.md` 头部 21 段轮次日志 + `TASKS/NEXT.md` §4.0a 一行的
	# 行内叙事下沉件（正文离开 INDEX/NEXT 后，其资产路径不能因此失去校验面）。
	[ -f TASKS/sessions/2026-12-08-INDEX轮次日志下沉.md ] && printf '%s\n' TASKS/sessions/2026-12-08-INDEX轮次日志下沉.md
	# 2026-12-12「精简管理层」：`INDEX.md` §0 的 2026-12-09–12-11 轮次段下沉件（同上口径：正文离开 INDEX 后资产路径不失校验面）。
	[ -f TASKS/sessions/2026-12-12-INDEX-s0轮次下沉.md ] && printf '%s\n' TASKS/sessions/2026-12-12-INDEX-s0轮次下沉.md
	# 2026-12-20：`INDEX.md` §0 的 2026-12-07–12-19 轮次块下沉件（同上口径）。
	[ -f TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md ] && printf '%s\n' TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md
}

if [ "${1:-}" = "--list" ]; then
	default_files | sed 's/^/scan: /'
	exit 0
fi

if [ $# -gt 0 ]; then
	files=("$@")
else
	mapfile -t files < <(default_files)
fi

[ ${#files[@]} -gt 0 ] || { echo "FAIL: 没有可扫描的文档"; exit 1; }

# 提取 token：只认以已知资产根开头的路径
# `.pi/plans` 也纳入（2026-12-08 同上）：墓碑 README 的归档判据指针常指 `.pi/plans/*.md`，
# 不加这一段则「指针指向不存在的计划件」永远判不出来。
PAT='`((patches|patches-userland|reports|scripts|rootfs|packaging|bootslot-b|DEVICE|TASKS|RESOURCES|PITFALLS|RUNBOOK-BRINGUP|INDEX\.md|\.pi/plans)[A-Za-z0-9._+%/<>{}…-]*)`'

missing=0
skip=0
checked=0

is_allowed() {
	[ -f "$ALLOWLIST" ] || return 1
	# 只比对第一列（路径），忽略行尾理由
	awk -F'\t' '{print $1}' "$ALLOWLIST" 2>/dev/null | grep -qxF "$1"
}

for f in "${files[@]}"; do
	[ -f "$f" ] || { echo "WARN: 文档不存在，跳过: $f"; continue; }
	# shellcheck disable=SC2013
	while IFS= read -r tok; do
		case "$tok" in
			*'*'*|*'{'*|*'<'*|*'…'*|*'%'*) skip=$((skip + 1)); continue ;;
		esac
		checked=$((checked + 1))
		if [ -e "$tok" ]; then
			continue
		fi
		# 前缀截断（`patches/0011` 指 0011-*.patch）按 glob 解析；目录同样适用。
		# 2026-11-26 架构审计 A15：原实现只要「前缀存在」就 continue，于是任意短前缀都算命中
		# （实测新建一个 md 写 `scripts/ch` / `reports/uefi` / `patches/0` → checked=3 missing=0 PASS，
		# 而真 GitLab 路径全不存在）⇒ 门实际上只验「有个同前缀的东西」。
		# 现收紧为「前缀命中数 ≤3」：真前缀截断（`PITFALLS/sessions/01`、`patches/uefi/20261106R31`）
		# 实测 n=1 仍通过；`scripts/ch*`、`patches/0*`、`reports/uefi*` 这类宽前缀命中一片 ⇒ 判 MISSING。
		glob_n=$(compgen -G "${tok}*" 2>/dev/null | wc -l)
		if [ "$glob_n" -ge 1 ] && [ "$glob_n" -le 3 ]; then
			continue
		fi
		if is_allowed "$tok"; then
			skip=$((skip + 1))
			continue
		fi
		echo "MISSING $tok   ($f)"
		missing=$((missing + 1))
	done < <(grep -oE "$PAT" "$f" | sed 's/^`//; s/`$//' | sort -u)
done

echo
echo "checked=$checked  missing=$missing  skipped=$skip  files=${#files[@]}"
if [ $missing -gt 0 ]; then
	echo "FAIL: $missing 个被引用的路径在仓库里不存在（合入该 lane 分支，或补 $ALLOWLIST）"
	exit 1
fi
echo "PASS: 文档引用的资产路径全部存在"
