# ===== gates/_common.sh（由 scripts/round-gate-split.sh 生成，源：gate.monolith.sh）=====
# 共享库：变量 / fail|ok|skip / 判据助手 / 各 lane_<x> 函数；不含参数解析与派发尾。
#!/usr/bin/env bash
# 第二十七轮 gate（单体形态；由 scripts/round-gate-split.sh 拆成 gates/<lane>.sh）
# 用法：bash gate.sh --lane <a|b|c> | --all | --list
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." 2>/dev/null && pwd)   # gates/_common.sh 在 .pi/plans/<slug>/gates/ ⇒ 仓根 = 上四级
cd "$REPO" || exit 2

RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c d e"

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
	local list want
	want=$(printf '%s\n' $LANES | tr '\n' ' ')
	list=$([ -x "$self/gate.sh" ] && bash "$self/gate.sh" --list 2>/dev/null | tr '\n' ' ')
	if [ "$(echo "$list" | tr -s ' ')" = "$(echo "$want" | tr -s ' ')" ]; then
		ok "C3 薄调度器 --list = $LANES"
	else
		fail "C3 薄调度器 --list 异常（'$list'，期望 '$want'）"
	fi
	local n nwant
	nwant=$(printf '%s\n' $LANES | grep -c .)
	n=$(find "$self/gates" -maxdepth 1 -type f -name '*.sh' ! -name '_common.sh' 2>/dev/null | wc -l | tr -d ' ')
	[ "$n" = "$nwant" ] && ok "C4 gates/ 下 $n 个 lane 入口（= LANES 数）" || fail "C4 gates/ 下 $n 个入口（应为 $nwant）"
}



# ---------------------------------------------------------------- lane d: T107 真库 OpenSLES 出声（idle 轮追加）
lane_d() {
	echo "== lane d: T107 真库 libOpenSLES 沙箱档 ran_ok + audible =="
	local rpt=reports/atl-opensles-real-r27-20261206.md
	[ -s "$rpt" ] && ok "D1 报告落盘（$rpt，$(wc -c <"$rpt") B）" || fail "D1 缺报告 $rpt"
	[ -x scripts/atl-audio-probe.sh ] && ok "D2 atl-audio-probe.sh 有可执行位" || fail "D2 atl-audio-probe.sh 缺 +x（文档里的用法会 Permission denied）"
	if timeout -k 10 180 bash scripts/atl-sandbox.sh --self-test >/tmp/g27d-sb.log 2>&1; then
		ok "D3 atl-sandbox.sh --self-test rc=0（$(tail -1 /tmp/g27d-sb.log)）"
	else
		fail "D3 atl-sandbox.sh --self-test 非 0（/tmp/g27d-sb.log）"
	fi
	if timeout -k 10 240 bash scripts/atl-audio-probe.sh --self-test >/tmp/g27d-ap.log 2>&1; then
		ok "D4 atl-audio-probe.sh --self-test rc=0（判据有牙：静音⇒silent / 正弦⇒audible）"
	else
		fail "D4 atl-audio-probe.sh --self-test 非 0（/tmp/g27d-ap.log）"
	fi
	local pair apk verdict stage
	for pair in "real-lib:out/atl-audio-r27-real-opensles-c" "shim:out/atl-audio-r27-shimbase"; do
		apk=${pair%%:*}; dir=${pair#*:}
		# verdict.tsv 是**转义**写法（字面 `verdict\taudible`，不是真 tab）——2026-12-06 实测
		verdict=$(sed -n 's/^verdict\\taudible$/audible/p' "$dir/ndk_sample_endless_tunnel/verdict.tsv" 2>/dev/null)
		stage=$(awk -F'\t' 'NR==2{print $2"/"$3}' "$dir/ndk_sample_endless_tunnel-sandbox/ndk_sample_endless_tunnel/stages.tsv" 2>/dev/null)
		if [ "$verdict" = audible ] && [ "$stage" = "5-window/ran_ok" ]; then
			ok "D5 $apk 档：stage=$stage verdict=$verdict"
		else
			fail "D5 $apk 档读数不符（stage='${stage:-缺}' verdict='${verdict:-缺}'；期望 5-window/ran_ok + audible）"
		fi
	done
}

# ---------------------------------------------------------------- lane e: G1-38 OSK 自动弹出断点取证（idle 轮追加）
lane_e() {
	echo "== lane e: G1-38 OSK 自动弹出（phoc→stevia relay）取证 =="
	local rpt=reports/g1-38-osk-autoshow-relay-20261206.md
	[ -s "$rpt" ] && ok "E1 报告落盘（$rpt，$(wc -c <"$rpt") B）" || fail "E1 缺报告 $rpt"
	if grep -q 'zwp_input_method_v2#48.deactivate()' "$rpt" && grep -q 'zwp_text_input_v3#57.enable()' "$rpt"; then
		ok "E2 报告含两段协议原始日志（客户端 enable / IM 侧只有 deactivate）"
	else
		fail "E2 报告缺协议原始日志（判据不可复核）"
	fi
	if grep -q 'SetVisible b true' "$rpt" && grep -q 'Visible=true' "$rpt"; then
		ok "E3 报告含渲染面对照（SetVisible true ⇒ 出完整键盘）"
	else
		fail "E3 报告缺渲染面对照"
	fi
	if grep -q 'g1-38-osk-autoshow-relay-20261206.md' TASKS/G1.md; then
		ok "E4 G1-38 行已指向本报告"
	else
		fail "E4 TASKS/G1.md 的 G1-38 行没有指向本报告"
	fi
	for k in 'idle-delay' 'lock-enabled' 'ignore-hw-keyboards'; do
		grep -q "$k" "$rpt" || fail "E5 报告缺设备复原读数：$k"
	done
	grep -q 'idle-delay' "$rpt" && ok "E5 报告记录设备复原读数（三个 gsettings 键 + 单元状态）"
}
