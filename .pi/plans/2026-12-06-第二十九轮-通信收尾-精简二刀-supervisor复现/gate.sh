#!/usr/bin/env bash
# 2026-12-06 第二十九轮 gate（lane a/b/c）
# 用法：bash gate.sh --lane <a|b|c> | --all | --list
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." 2>/dev/null && pwd)
cd "$REPO" || exit 2

RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c"

# ---------------------------------------------------------------- lane a
lane_a() {
	echo "== lane a: 通信收尾（零外发）=="
	local rpt=reports/mail-comm-close-r29-20261206.md out=out/mail-close-r29
	[ -s "$rpt" ] && ok "a1 报告落盘（$rpt）" || fail "a1 缺报告 $rpt"
	if [ -s "$out/send-targets.tsv" ]; then
		local n
		n=$(awk -F'\t' 'NF>=3 && $2=="Y"' "$out/send-targets.tsv" | wc -l | tr -d ' ')
		[ "$n" -ge 3 ] && ok "a2 send-targets.tsv 已修系列 $n 个（≥3）" || fail "a2 已修系列仅 $n 个（<3）"
		for k in elden-dts m8-mdss aw88461; do
			awk -F'\t' -v k="$k" 'index($1,k)>0 && $2=="Y"{f=1} END{exit !f}' "$out/send-targets.tsv" \
				&& ok "a2 $k 已修（fixed=Y）" || fail "a2 $k 未修或未登记"
		done
	else
		fail "a2 缺 $out/send-targets.tsv"
	fi
	if timeout -k 10 120 python3 scripts/mail-draft-check.py --self-test >/tmp/g29a-draft.log 2>&1; then
		ok "a3 mail-draft-check --self-test rc=0（含缺 To 必红 NEG）"
	else
		fail "a3 mail-draft-check --self-test 非 0（/tmp/g29a-draft.log）"
	fi
	if timeout -k 10 120 python3 scripts/send-rate.py --self-test >/tmp/g29a-rate.log 2>&1; then
		ok "a4 send-rate --self-test rc=0"
	else
		fail "a4 send-rate --self-test 非 0"
	fi
	if [ -s "$out/baseline.tsv" ]; then
		local rows
		rows=$(awk -F'\t' 'NF>=3 && $3!=""' "$out/baseline.tsv" | wc -l | tr -d ' ')
		[ "$rows" -ge 4 ] && ok "a5 baseline.tsv $rows 行且 tree_ref 非空" || fail "a5 baseline.tsv 有效行 $rows（<4）"
	else
		fail "a5 缺 $out/baseline.tsv"
	fi
	local sent
	sent=$(find out -maxdepth 2 -name 'SENT.md' -path '*20261206*' 2>/dev/null | wc -l | tr -d ' ')
	[ "$sent" = 0 ] && ok "a6 无本轮 SENT.md（零外发）" || fail "a6 出现 $sent 个本轮 SENT.md（疑似外发）"
	grep -q '零外发' "$rpt" && ok "a7 报告声明零外发" || fail "a7 报告未声明零外发"
}

# ---------------------------------------------------------------- lane b
lane_b() {
	echo "== lane b: 精简第二刀 + 文档收口 =="
	local rpt=reports/repo-slim2-r29-20261206.md rec=out/repo-slim2-r29/reclaim2.tsv
	[ -s "$rpt" ] && ok "b1 报告落盘（$rpt）" || fail "b1 缺报告 $rpt"
	if [ -s "$rec" ]; then
		local sum mb
		sum=$(awk -F'\t' 'NF>=3 && $2 ~ /^[0-9]+$/ {s+=$2} END{printf "%d", s+0}' "$rec")
		mb=$((sum / 1048576))
		[ "$mb" -ge 300 ] && ok "b2 reclaim2 合计 ${mb} MiB（≥300）" || fail "b2 reclaim2 合计仅 ${mb} MiB（<300）"
	else
		fail "b2 缺 $rec"
	fi
	if timeout -k 10 180 python3 scripts/reports-index.py --check >/tmp/g29b-index.log 2>&1; then
		ok "b3 reports-index --check rc=0"
	else
		fail "b3 reports-index --check 非 0（/tmp/g29b-index.log）"
	fi
	if timeout -k 10 180 python3 scripts/reports-orphan-check.py --check >/tmp/g29b-orphan.log 2>&1; then
		ok "b4 reports-orphan-check --check rc=0"
	else
		fail "b4 reports-orphan-check 非 0（/tmp/g29b-orphan.log）"
	fi
	if timeout -k 10 240 ~/.pi/agent/bin/docs-health --brief 2>/tmp/g29b-dh.log | grep -q '0 FAIL'; then
		ok "b5 docs-health = 0 FAIL"
	else
		fail "b5 docs-health 非 0 FAIL"
	fi
	if git status --porcelain | grep -q '^ D '; then
		fail "b6 工作区有跟踪文件删除（$(git status --porcelain | grep '^ D ' | head -3 | tr '\n' ' ')）"
	else
		ok "b6 无 git 跟踪文件删除"
	fi
	if grep -q 'df' "$rpt" && grep -qE '还原|restore' "$rpt"; then
		ok "b7 报告含 df 读数与还原口径"
	else
		fail "b7 报告缺 df 读数或还原口径"
	fi
}

# ---------------------------------------------------------------- lane c
lane_c() {
	echo "== lane c: droidloom supervisor 可复现构建 =="
	local rpt=reports/droidloom-supervisor-repro-r29-20261206.md out=out/droidloom-supervisor-repro s=scripts/droidloom-supervisor-repro.sh
	[ -s "$rpt" ] && ok "c1 报告落盘（$rpt）" || fail "c1 缺报告 $rpt"
	[ -x "$s" ] && ok "c2 复现脚本在且可执行" || fail "c2 缺 $s 或不可执行"
	if [ -x "$s" ] && timeout -k 10 300 bash "$s" --self-test >/tmp/g29c.log 2>&1; then
		ok "c3 repro --self-test rc=0"
	else
		fail "c3 repro --self-test 非 0（/tmp/g29c.log）"
	fi
	if [ -s "$out/build/sha256.txt" ]; then
		local sha
		sha=$(awk '{print $1}' "$out/build/sha256.txt" | head -1)
		if [ "${sha:0:8}" = "0f175d5c" ]; then
			ok "c4 逐字节复现（sha=${sha:0:16}）"
		elif [ -s "$out/build/diff.tsv" ] && grep -q 'ROOTCAUSE:' "$rpt"; then
			ok "c4 未逐字节复现但给了 diff.tsv + ROOTCAUSE（可判决）"
		else
			fail "c4 复现 sha=${sha:0:16} 且缺 diff.tsv/ROOTCAUSE"
		fi
	else
		fail "c4 缺 $out/build/sha256.txt（没有构建产物）"
	fi
	grep -q '未上机\|不碰设备\|只读设备' "$rpt" && ok "c5 报告声明未上机" || fail "c5 报告未声明未上机"
}

SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: bash $0 --lane <lane>"; exit 2; }
    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane <lane>（可选：$LANES）"; exit 2 ;; esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane <x>|--all|--list]（可选：$LANES）"; exit 0 ;;
  *) echo "usage: $0 [--lane <x>|--all|--list]"; exit 2 ;;
esac
for l in "${SEL[@]}"; do
  lane_$l
done
echo "== gate rc=$RC =="
exit "$RC"
