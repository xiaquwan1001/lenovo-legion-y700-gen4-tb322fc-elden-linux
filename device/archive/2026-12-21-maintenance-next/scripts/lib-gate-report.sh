#!/usr/bin/env bash
# 报告契约（跨轮共用）：字节下限 + N 组必备 pattern（grep -E，可用 | 交替）。
# 用法：source device/scripts/lib-gate-report.sh
#   a_check_report <report> <min_bytes> <regex>...            # 显式口径
#   GATE_REPORT_MIN=<n>; GATE_REPORT_NEED=(<regex>...)       # 调用方口径（单参调用时生效）
#   a_check_report <report>
# rc：0 = 全部满足；1 = 空/过小/缺项（逐条打印原因）；2 = 未给口径或用法错
# bash device/scripts/lib-gate-report.sh --selftest：临时目录造 1 正 + 每条 pattern 各 1 负 + 1 个字节负样本，
#   打印 PASS/FAIL 计数，全过才 rc=0。
a_check_report() {
	[ $# -ge 1 ] || { echo "usage: a_check_report <report> [<min_bytes> <regex>...]"; return 2; }
	local f=$1 n min; shift
	local -a need
	if [ $# -ge 2 ]; then min=$1; shift; need=("$@")
	else min=${GATE_REPORT_MIN:-0}; need=(${GATE_REPORT_NEED[@]+"${GATE_REPORT_NEED[@]}"}); fi
	[ -s "$f" ] || { echo "report missing/empty: $f"; return 1; }
	n=$(wc -c <"$f")
	[ "$n" -ge "$min" ] || { echo "report too small: $f = $n B < $min"; return 1; }
	[ "${#need[@]}" -gt 0 ] || { echo "no 口径: 未传 pattern，也未设 GATE_REPORT_NEED"; return 2; }
	local re
	for re in "${need[@]}"; do grep -qE -- "$re" "$f" || { echo "缺必备要素: $re"; return 1; }; done
	return 0
}

selftest() {
	local tmp pass=0 bad=0 i j rc
	tmp=$(mktemp -d) || return 1
	trap 'rm -rf "$tmp"' EXIT
	local min=80
	local -a pat=( 'alpha|ALPHA' 'beta\.dot' '中文要素' )
	local -a line=( 'alpha' 'beta.dot' '中文要素' )
	{ printf '%s\n' "${line[@]}"; printf 'x%.0s' {1..200}; } >"$tmp/pos.md"   # 正样本：要素齐 + 超下限
	if a_check_report "$tmp/pos.md" "$min" "${pat[@]}"; then
		echo "  PASS 正样本判绿（rc=0）"; pass=$((pass+1)); else echo "  FAIL 正样本被判红"; bad=$((bad+1)); fi
	for i in "${!pat[@]}"; do   # 每条 pattern 各造一个只缺它的负样本
		for j in "${!line[@]}"; do [ "$i" = "$j" ] || printf '%s\n' "${line[$j]}"; done >"$tmp/neg$i.md"
		printf 'x%.0s' {1..200} >>"$tmp/neg$i.md"
		rc=0; a_check_report "$tmp/neg$i.md" "$min" "${pat[@]}" >/dev/null 2>&1 || rc=$?
		if [ "$rc" = 1 ]; then echo "  PASS 缺第 $((i+1)) 组 pattern（${pat[$i]}）判红"; pass=$((pass+1))
		else echo "  FAIL 缺第 $((i+1)) 组 pattern（${pat[$i]}）rc=$rc"; bad=$((bad+1)); fi
	done
	printf '# stub\n' >"$tmp/small.md"
	rc=0; a_check_report "$tmp/small.md" "$min" "${pat[@]}" >/dev/null 2>&1 || rc=$?
	if [ "$rc" = 1 ]; then echo "  PASS 低于字节下限判红"; pass=$((pass+1)); else echo "  FAIL 低于字节下限 rc=$rc"; bad=$((bad+1)); fi
	echo "selftest: PASS=$pass FAIL=$bad"
	[ "$bad" = 0 ]
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
	case "${1:-}" in
		--selftest) selftest; exit $? ;;
		*) echo "usage: bash $0 --selftest（作为库：source 后调 a_check_report）"; exit 2 ;;
	esac
fi
