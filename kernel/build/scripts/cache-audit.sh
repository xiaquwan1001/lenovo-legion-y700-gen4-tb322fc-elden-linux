#!/bin/bash
# 核对登记目录本身，不递归核验内容。路径状态由 presence 声明，与体积无关。
# --check（默认）核对磁盘和布局表；--list 看账；--sizes 用 du 现查（慢）。
set -uo pipefail
cd -P "$(dirname "$0")/../../.." || exit 1
TSV=kernel/build/versions/cache-ledger.tsv
LAYOUT=device/versions/layout.tsv
MODE=${1:---check}

case "$MODE" in
--check|--list|--sizes) ;;
*) echo "用法: $0 [--check|--sizes|--list]"; exit 2 ;;
esac

# 先验完整表，避免坏行被过滤、空表或读取失败误报 PASS。
rows=$(awk -F'\t' '
	/^#/ || !NF {next}
	!header++ {
		if ($0 != "path\tphysical\tclass\tsize\tregen\tshare\tnote\tpresence") exit 1
		next
	}
	NF != 8 || /^\t|\t\t|\t$/ || seen[$1]++ || $1 ~ /(^|\/)[.][.]?(\/|$)|^\/|\/\// {exit 1}
	$2 != "仓库内" && $2 !~ /^~\/.+/ {exit 1}
	$8 !~ /^(required|on-demand|absent)$/ {exit 1}
	{print; n++}
	END {if (!n) exit 1}
' "$TSV") || { echo "FAIL: $TSV 缺失、空表、重复路径或格式错误"; exit 1; }

fail=0
present=0
absent=0
pending=0
declare -A presence
if [[ $MODE == --list ]]; then
	printf '%-42s %-12s %-12s %-8s %-10s %s\n' PATH PRESENCE CLASS SIZE PHYSICAL REGEN
fi
while IFS=$'\t' read -r p ph cl sz rg _ _ state; do
	presence[$p]=$state
	pc=${p%/}  # -L 必须用裸名，否则会跟随目录软链
	if [[ $MODE == --list ]]; then
		printf '%-42s %-12s %-12s %-8s %-10s %s\n' "$p" "$state" "$cl" "$sz" "$ph" "$rg"
		continue
	fi
	if [[ $state == absent ]]; then
		if [[ -e $pc || -L $pc ]]; then
			echo "FAIL: 原路径重现，复核后更新台账：$p"; fail=1
		fi
		((absent++))
		continue
	fi
	if [[ $state == on-demand && ! -e $pc && ! -L $pc ]]; then
		((pending++))
		continue
	fi
	if [[ ! -d $pc ]]; then
		echo "FAIL: 登记目录不存在或不是目录：$p"; fail=1; continue
	fi
	case "$ph" in
	仓库内)
		if [[ -L $pc || $(readlink -f "$pc") != "$PWD/$pc" ]]; then
			echo "FAIL: $p 应为仓库内实目录，路径经过软链"; fail=1; continue
		fi ;;
	\~/*)
		want="$HOME/${ph#\~/}"
		if [[ ! -L $pc || $(readlink -f "$pc") != "${want%/}" ]]; then
			echo "FAIL: $p 软链目标与台账 $ph 不符"; fail=1; continue
		fi ;;
	esac
	if [[ $cl == clone && ! -d $pc/.git ]]; then
		echo "FAIL: 登记的克隆缺少 .git 目录：$p"; fail=1; continue
	fi
	((present++))
	if [[ $MODE == --sizes ]]; then
		size=$(du -sh -- "$p") || fail=1
		printf '%-42s %-8s %s\n' "$p" "$sz" "${size%%$'\t'*}"
	fi
done <<< "$rows"
[[ $MODE == --check ]] || exit "$fail"

# layout 中声明为 cache 的必须是常驻目录，不能用历史行或按需行抵数。
cache=$(awk -F'\t' '
	/^#/ || !NF {next}
	!header++ {if ($0 != "zone\tpath\tvcs\tnote") exit 1; next}
	NF != 4 || !$2 || seen[$2]++ {exit 1}
	$1=="cache" {print $2; n++}
	END {if (!n) exit 1}
' "$LAYOUT") || { echo "FAIL: $LAYOUT 缺失、cache 区为空或格式错误"; exit 1; }
count=0
while IFS= read -r q; do
	((count++))
	if [[ ${presence[$q]-} != required ]]; then
		echo "FAIL: layout.tsv zone=cache 的 $q 未登记为 required"; fail=1
	fi
done <<< "$cache"

if ((fail == 0)); then
	echo "PASS: 缓存台账一致（在盘 $present，按需未建 $pending，确认缺位 $absent；cache zone = $count 项）"
fi
exit "$fail"
