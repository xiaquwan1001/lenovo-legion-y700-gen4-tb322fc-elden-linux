#!/usr/bin/env bash
# 第二十七轮 gate（单体形态；由 scripts/round-gate-split.sh 拆成 gates/<lane>.sh）
# 用法：bash gate.sh --lane <a|b|c> | --all | --list
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$REPO" || exit 2

RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c"

# ---------------------------------------------------------------- lane a: G1-39 黑洞判据
lane_a() {
	echo "== lane a: G1-39 tcp_mtu_probing 确定性黑洞实验室 =="
	local lab=scripts/net-mtu-blackhole-lab.sh rpt=reports/g1-39-tcp-mtu-probing-20261206.md
	[ -x "$lab" ] && ok "A1 实验室脚本在位且可执行（$lab）" || fail "A1 缺 $lab（或不可执行）"
	if [ -x "$lab" ]; then
		if timeout -k 10 120 bash "$lab" --self-test >/tmp/g27a-selftest.log 2>&1; then
			ok "A2 --self-test rc=0（日志 /tmp/g27a-selftest.log）"
		else
			fail "A2 --self-test 非 0（日志 /tmp/g27a-selftest.log）"
			tail -5 /tmp/g27a-selftest.log | sed 's/^/       /'
		fi
	fi
	local arms
	arms=$(ls -1t out/net-mtu-lab-*/arms.tsv 2>/dev/null | head -1)
	if [ -n "$arms" ] && [ -s "$arms" ]; then
		local na nb nc
		na=$(awk -F'\t' '$1=="A" && $3=="hang"' "$arms" | wc -l | tr -d ' ')
		nb=$(awk -F'\t' '$1=="B" && $3=="ok"' "$arms" | wc -l | tr -d ' ')
		nc=$(awk -F'\t' '$1=="C" && $3=="ok"' "$arms" | wc -l | tr -d ' ')
		if [ "$na" = 1 ] && [ "$nb" = 1 ] && [ "$nc" = 1 ]; then
			ok "A3 三臂读数符合预期（A=hang, B=ok, C=ok；$arms）"
		else
			fail "A3 三臂读数不符预期（A=$na/1 B=$nb/1 C=$nc/1；$arms）"
		fi
	else
		fail "A3 缺 out/net-mtu-lab-*/arms.tsv（实验室没跑或没落盘）"
	fi
	if [ -s "$rpt" ]; then
		ok "A4 报告落盘（$rpt，$(wc -c <"$rpt") B）"
	else
		fail "A4 缺报告 $rpt"
	fi
}

# ---------------------------------------------------------------- lane b: 上游 DTS delta 台账核实
lane_b() {
	echo "== lane b: elden DTS v10 delta 台账核实（G4 原始日志 + 自检夹具）=="
	local sdir=patches/upstream/elden-dts-v10-delta-20261205
	local log
	log=$(ls -1 "$sdir"/logs/dtbs-check-20261206*.txt 2>/dev/null | head -1)
	if [ -n "$log" ] && [ -s "$log" ]; then
		if grep -q '50f7cede1d01a45f9c1eb647b4577cc4' "$log"; then
			ok "B1 G4 原始日志已归档且含 DTB md5（$log）"
		else
			fail "B1 $log 里找不到 DTB md5 50f7cede…"
		fi
	else
		fail "B1 缺 $sdir/logs/dtbs-check-20261206*.txt（G4 结果只有表格没有原始日志）"
	fi
	if grep -q 'dtbs-check-20261206' "$sdir/README.md" 2>/dev/null; then
		ok "B2 系列 README 的 G4 行指向归档日志"
	else
		fail "B2 系列 README 的 G4 行没有指向归档日志"
	fi
	# 自检夹具：v10 系列已归档，自检必须能从 archive/ 解析出正样本
	local fx=archive/topics/patches-upstream/elden-dts-v10-20261126
	if ls -1 "$fx"/*.patch >/dev/null 2>&1; then
		ok "B3 自检正样本在归档里（$fx）"
	else
		fail "B3 归档里缺 $fx 的 patch"
	fi
	if grep -q 'archive/topics/patches-upstream' scripts/gate-upstream-dtbs.sh; then
		ok "B4 gate-upstream-dtbs.sh 已带归档路径回退"
	else
		fail "B4 gate-upstream-dtbs.sh 仍只认 patches/upstream/elden-dts-v10-20261126（空壳 ⇒ --self-test rc=2）"
	fi
	if [ "${GATE_HEAVY:-0}" = 1 ]; then
		if timeout -k 10 3600 bash scripts/gate-upstream-dtbs.sh --self-test >/tmp/g27b-selftest.log 2>&1; then
			ok "B5 --self-test rc=0（重，日志 /tmp/g27b-selftest.log）"
		else
			fail "B5 --self-test 非 0（重，日志 /tmp/g27b-selftest.log）"
		fi
	else
		skip "B5 --self-test 未跑（重活：真起内核树 + dtbs_check，GATE_HEAVY=1 才跑）"
	fi
}

# ---------------------------------------------------------------- lane c: 门禁拆分
lane_c() {
	echo "== lane c: 本轮门禁拆分形态 =="
	# 单体与拆分后两种调用点都要能定位轮次目录：gate.sh 在轮次目录，gates/<lane>.sh 在下一层
	local self
	self=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)
	[ -f "$self/gate.monolith.sh" ] || self=$(cd "$self/.." && pwd)
	[ -f "$self/gate.monolith.sh" ] || fail "C1 缺 gate.monolith.sh（未拆分或原件丢了）"
	[ -d "$self/gates" ] || fail "C1 缺 gates/ 目录（未拆分）"
	if [ -x scripts/round-gate-split.sh ]; then
		if bash scripts/round-gate-split.sh --check "$self" >/tmp/g27c-check.log 2>&1; then
			ok "C2 round-gate-split --check rc=0（$(tail -1 /tmp/g27c-check.log)）"
		else
			fail "C2 round-gate-split --check 非 0"
			tail -5 /tmp/g27c-check.log | sed 's/^/       /'
		fi
	else
		fail "C2 缺 scripts/round-gate-split.sh"
	fi
	local list
	list=$([ -x "$self/gate.sh" ] && bash "$self/gate.sh" --list 2>/dev/null | tr '\n' ' ')
	if [ "$(echo "$list" | tr -s ' ')" = "a b c " ]; then
		ok "C3 薄调度器 --list = a b c"
	else
		fail "C3 薄调度器 --list 异常（'$list'）"
	fi
	local n
	n=$(find "$self/gates" -maxdepth 1 -type f -name '*.sh' ! -name '_common.sh' 2>/dev/null | wc -l | tr -d ' ')
	[ "$n" = 3 ] && ok "C4 gates/ 下 3 个 lane 入口" || fail "C4 gates/ 下 $n 个入口（应为 3）"
}

SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: bash $0 --lane <lane>"; exit 2; }
    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane <lane>（可选：$LANES）"; exit 2 ;; esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane <lane>|--list]（可选：$LANES）"; exit 0 ;;
  *) echo "usage: $0 [--lane <lane>]"; exit 2 ;;
esac

for l in "${SEL[@]}"; do "lane_$l"; done
echo "== gate rc=$RC =="
exit "$RC"
