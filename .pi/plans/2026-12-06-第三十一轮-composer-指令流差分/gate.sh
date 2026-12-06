#!/usr/bin/env bash
# 2026-12-06 第三十一轮 gate（lane A：composer 指令流差分）
# 用法：bash gate.sh --lane a | --all | --list | --selftest
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." 2>/dev/null && pwd)
cd "$REPO" || exit 2

RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b"
D=out/droidloom-composer-abi-20261206
RPT=reports/droidloom-composer-instruction-diff-r31-20261206.md
SRC=build/droidloom-61-src
TOOLS=scripts/droidloom-composer-diff

shape_diff() { # $1 = P|A  -> 形状 diff 行数（去立即数后）
	local k=$1
	./fdiff/extract2.sh composer-55.dylib.so "$(sym "$k")" /tmp/g31-55.s 2>/dev/null
	./fdiff/extract2.sh composer-61.dylib.so "$(sym "$k")" /tmp/g31-61.s 2>/dev/null
	diff <(sed -E 's/#(0x[0-9a-f]+|[0-9]+)/#N/g' /tmp/g31-55.s) \
	     <(sed -E 's/#(0x[0-9a-f]+|[0-9]+)/#N/g' /tmp/g31-61.s) | grep -c '^[<>]' || true
}
sym() {
	case $1 in
	P) echo _RNvMs1_Cs53BvO5gIhaC_18droidloom_composerNtB5_8Composer15present_display ;;
	A) echo _RNvMs1_Cs53BvO5gIhaC_18droidloom_composerNtB5_8Composer22accept_display_changes ;;
	R) echo _RNvMCs53BvO5gIhaC_18droidloom_composerNtB2_13TaskWindowSet7reserve ;;
	esac
}

lane_a() {
	echo "== lane A: composer 55 vs 61 指令流差分 =="
	# a1 报告与结构
	if [ -s "$RPT" ]; then
		ok "a1 报告在（$RPT）"
		local n
		n=$(awk '/^## 0\./,/^## 1\./' "$RPT" | grep -cE '^[0-9]+\. \*\*')
		[ "$n" -ge 5 ] && ok "a2 结论行 $n 条（≥5）" || fail "a2 结论行仅 $n 条"
		grep -q 'RefreshRates' "$RPT" && ok "a3 报告点出 RefreshRates 变体位移" || fail "a3 报告未提 RefreshRates"
		grep -q 'DenialMessage' "$RPT" && ok "a4 报告覆盖 DenialMessage" || fail "a4 报告未覆盖 DenialMessage"
	else
		fail "a1 缺报告 $RPT"
	fi

	# a5 61 源码树与两个新字段（源码对账的实物前提）
	if [ -s "$SRC/graphics/droidloom-composer/src/lib.rs" ]; then
		grep -q 'refresh_rates: Vec<u32>' "$SRC/graphics/droidloom-composer/src/lib.rs" \
			&& ok "a5 61 源码含 refresh_rates: Vec<u32>" || fail "a5 61 源码无 refresh_rates 字段"
		grep -q 'chosen_rate: Option<u32>' "$SRC/graphics/droidloom-composer/src/lib.rs" \
			&& ok "a6 61 源码含 chosen_rate: Option<u32>" || fail "a6 61 源码无 chosen_rate 字段"
	else
		fail "a5 缺 $SRC（61 源码树）"
	fi

	# a7/a8 变体顺序（判位移的源码判据）：19→20、10→11，且 RefreshRates 在第 10 / 第 3 位
	local p54=$REPO/build/droidloom-54-src/graphics/droidloom-denial-protocol/src/lib.rs
	local p61=$SRC/graphics/droidloom-denial-protocol/src/lib.rs
	if [ -s "$p54" ] && [ -s "$p61" ]; then
		local n54 n61 i61
		n54=$(awk '/pub enum DenialMessage/,/^}/' "$p54" | grep -cE '^ {4}[A-Z][A-Za-z]+')
		n61=$(awk '/pub enum DenialMessage/,/^}/' "$p61" | grep -cE '^ {4}[A-Z][A-Za-z]+')
		i61=$(awk '/pub enum DenialMessage/,/^}/' "$p61" | grep -oE '^ {4}[A-Z][A-Za-z]+' | tr -d ' ' | grep -n '^RefreshRates$' | cut -d: -f1)
		[ "$n54" = 19 ] && [ "$n61" = 20 ] && ok "a7 DenialMessage 变体 19→20" \
			|| fail "a7 DenialMessage 变体数 $n54→$n61（期望 19→20）"
		[ "$i61" = 10 ] && ok "a8 RefreshRates 在 DenialMessage 第 10 位（中段插入）" \
			|| fail "a8 RefreshRates 位置 = $i61（期望 10）"
		local m54 m61 j61
		m54=$(awk '/pub enum AppliedDenialEvent/,/^}/' "$REPO/droidloom-54-src/graphics/droidloom-composer/src/denial.rs" 2>/dev/null | grep -cE '^ {4}[A-Z][A-Za-z]+')
		m61=$(awk '/pub enum AppliedDenialEvent/,/^}/' "$SRC/graphics/droidloom-composer/src/denial.rs" | grep -cE '^ {4}[A-Z][A-Za-z]+')
		j61=$(awk '/pub enum AppliedDenialEvent/,/^}/' "$SRC/graphics/droidloom-composer/src/denial.rs" | grep -oE '^ {4}[A-Z][A-Za-z]+' | tr -d ' ' | grep -n '^RefreshRates$' | cut -d: -f1)
		[ "$m61" = 11 ] && [ "$j61" = 3 ] && ok "a9 AppliedDenialEvent 11 变体 / RefreshRates 第 3 位" \
			|| fail "a9 AppliedDenialEvent 变体 $m54→$m61，RefreshRates 第 $j61 位（期望 11 / 3）"
	else
		fail "a7 缺 54/61 的 denial-protocol 源码（无法判变体位移）"
	fi

	# a10/a11 二进制形状 diff 的硬数字（报告表格的数字必须能被复跑出来）
	if [ -d "$D/fdiff" ] && [ -s "$D/composer-55.dylib.so" ] && [ -s "$D/composer-61.dylib.so" ]; then
		( cd "$D" && s=$(shape_diff P) && [ "$s" = 4 ] ) && ok "a10 present_display 形状 diff = 4 行" \
			|| fail "a10 present_display 形状 diff ≠ 4（$( cd "$D" && shape_diff P )）"
		( cd "$D" && s=$(shape_diff A) && [ "$s" = 0 ] ) && ok "a11 accept_display_changes 形状 diff = 0 行" \
			|| fail "a11 accept_display_changes 形状 diff ≠ 0（$( cd "$D" && shape_diff A )）"
	else
		fail "a10 缺 $D/fdiff 或两件 .so（形状 diff 无法复跑）"
	fi

	# a12 工具入仓
	for f in extract2.sh surface.sh calls2.sh run.sh README.md; do
		[ -s "$TOOLS/$f" ] && ok "a12 $TOOLS/$f 在" || fail "a12 缺 $TOOLS/$f"
	done

	# a13 文档/索引门
	timeout -k 10 180 python3 scripts/reports-index.py --check >/tmp/g31-index.log 2>&1 \
		&& ok "a13 reports-index --check rc=0" || fail "a13 reports-index 非 0（/tmp/g31-index.log）"
	timeout -k 10 180 python3 scripts/reports-orphan-check.py --check >/tmp/g31-orphan.log 2>&1 \
		&& ok "a14 reports-orphan-check --check rc=0" || fail "a14 orphan 非 0（/tmp/g31-orphan.log）"
	if [ -x "$HOME/.pi/agent/bin/docs-health" ]; then
		timeout -k 10 180 "$HOME/.pi/agent/bin/docs-health" --brief >/tmp/g31-dh.log 2>&1 \
			&& ok "a15 docs-health 0 FAIL" || fail "a15 docs-health 有 FAIL（/tmp/g31-dh.log）"
	else
		skip "a15 docs-health 未安装"
	fi
	[ -z "$(git status --porcelain | grep '^ D ')" ] && ok "a16 无 git 跟踪件被删" || fail "a16 有跟踪件被删"
}

selftest() {
	echo "== gate 自测（阴性控制：坏样本必须判红） =="
	local t; t=$(mktemp -d)
	printf '## 0. 结论行\n1. **x**\n' > "$t/rpt.md"
	local n; n=$(awk '/^## 0\./,/^## 1\./' "$t/rpt.md" | grep -cE '^[0-9]+\. \*\*')
	[ "$n" -lt 5 ] && ok "s1 结论行不足 5 条时判据会红（实测 $n）" || fail "s1 结论行判据无判别力"
	if { ( cd "$D" && s=$(shape_diff P) && [ "$s" = 0 ] ); }; then
		fail "s2 形状 diff 判据无判别力（把 4 当 0 也绿）"
	else
		ok "s2 形状 diff 期望值写错时必须红"
	fi
	grep -q 'RefreshRates' "$t/rpt.md" && fail "s3 RefreshRates 判据无判别力" || ok "s3 缺 RefreshRates 时必须红"
	rm -rf "$t"
}

lane_b() {
	echo "== lane B: m8-mdss v6 预检复跑 =="
	local rpt=reports/send-preflight-m8-r31-20261206.md
	[ -s "$rpt" ] && ok "b1 报告在（$rpt）" || { fail "b1 缺 $rpt"; return; }
	grep -q 'PREFLIGHT_FAIL m8-mdss-v6-20261202' "$rpt" && ok "b2 记了裸跑 FAIL receipt" || fail "b2 未记裸跑 receipt"
	grep -q 'PREFLIGHT_OK m8-mdss-v6-20261202' "$rpt" && ok "b3 记了豁免后 OK receipt" || fail "b3 未记 OK receipt"
	local n
	n=$(ls reports/artifacts/send-preflight/m8-mdss-v6-20261202-2026*txt 2>/dev/null | wc -l | tr -d ' ')
	[ "$n" -ge 2 ] && ok "b4 receipt 实物 $n 份（≥2）" || fail "b4 receipt 实物仅 $n 份"
	grep -q 'PREFLIGHT_OK m8-mdss-v6-20261202' reports/artifacts/send-preflight/m8-mdss-v6-20261202-2026*.txt 2>/dev/null \
		&& ok "b5 至少一份 receipt 含 PREFLIGHT_OK" || fail "b5 没有 PREFLIGHT_OK receipt"
	grep -q 'PREFLIGHT_FAIL' reports/artifacts/send-preflight/m8-mdss-v6-20261202-2026*.txt 2>/dev/null \
		&& ok "b6 至少一份 receipt 含 PREFLIGHT_FAIL（对照）" || fail "b6 无反例 receipt"
	# b7 基线等价：两 tag 上四个 pre-image blob 相同（不依赖网络，本地树）
	local T=$HOME/elden-cache/src/geekidos-linux
	if [ -d "$T/.git" ]; then
		local same=0 f
		for f in Documentation/devicetree/bindings/display/msm/mdss-common.yaml \
		         Documentation/devicetree/bindings/display/msm/qcom,sm8750-mdss.yaml \
		         drivers/gpu/drm/msm/msm_mdss.c arch/arm64/boot/dts/qcom/sm8750.dtsi; do
			[ "$(git -C "$T" rev-parse -q --verify "v7.3-rc7:$f")" = "$(git -C "$T" rev-parse -q --verify "v7.3.6:$f")" ] && same=$((same+1))
		done
		[ "$same" = 4 ] && ok "b7 v7.3-rc7 与 v7.3.6 的 4 个 pre-image blob 相同" || fail "b7 仅 $same/4 blob 相同（基线不等价）"
	else
		skip "b7 本地 pristine 树不在（$T）"
	fi
}

case "${1:-}" in
--list) echo "lanes: $LANES"; exit 0 ;;
--lane) case "${2:-}" in a|b) "lane_${2}" ;; *) echo "usage: $0 --lane a|b" >&2; exit 2 ;; esac ;;
--all) for l in $LANES; do "lane_$l"; done ;;
--selftest) selftest ;;
*) echo "usage: $0 --lane a|b|--all|--list|--selftest" >&2; exit 2 ;;
esac
[ "$RC" = 0 ] && echo "== RESULT: PASS (--all) ==" || echo "== RESULT: FAIL =="
exit "$RC"
