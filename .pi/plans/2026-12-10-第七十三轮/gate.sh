#!/usr/bin/env bash
# gate.sh — 第七十三轮（2026-12-10）逐 lane 门禁
# 用法：gate.sh --lane a|b|c|d|e|f | --all | --list
# 退出码：0 = 全绿；1 = 有 FAIL；2 = 用法错
# 口径：每条判据指向「产物 + 原始读数」；拿不到 = SKIP（不计 PASS，也不判 FAIL）。
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$REPO" || exit 2
FAIL=0; PASS=0; SKIP=0
ok()   { printf '  PASS  %s\n' "$*"; PASS=$((PASS+1)); }
bad()  { printf '  FAIL  %s\n' "$*"; FAIL=$((FAIL+1)); }
skip() { printf '  SKIP  %s\n' "$*"; SKIP=$((SKIP+1)); }

need_file() { if compgen -G "$1" >/dev/null 2>&1; then ok "产物在：$1"; else bad "缺产物：$1"; fi; }
need_grep() { # $1=file $2=ERE $3=描述
	if [ ! -f "$1" ]; then bad "缺文件 $1（判据：$3）"; return; fi
	if grep -Eq "$2" "$1"; then ok "$3"; else bad "$3（$1 未命中 /$2/）"; fi
}
latest() { local pat=$1; ls -1t $pat 2>/dev/null | head -1; }

# --- lane a: Mobian 动向 + 追评稿 ---------------------------------------
lane_a() {
	echo "== lane a: Mobian 上游动向 =="
	local rep; rep=$(latest 'reports/mobian-upstream-survey-r73-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/mobian-upstream-survey-r73-*.md"; return; fi
	ok "报告：$rep"
	need_grep "$rep" '7\.3\.8|7\.3\.7' '报告含 7.3.x 实际版本读数'
	need_grep "$rep" 'milos' '报告解剖 milos 7.3 范本'
	need_grep "$rep" 'Source:' '报告给出 Source: 命名证据'
	need_grep "$rep" 'quilt|树内 payload|树内' '报告给出 payload 形态证据'
	need_grep "$rep" '#61' '报告含 issue #61 现状'
	need_grep "$rep" '^(结论|## 结论)' '报告有结论段'
	need_file 'out/mobian-r73/issue-61-followup-draft.md'
	if [ -f out/mobian-r73/issue-61-followup-draft.md ]; then
		need_grep 'out/mobian-r73/issue-61-followup-draft.md' 'AI|assistant|LLM|模型' '追评稿含 AI 披露'
		local n; n=$(wc -l < out/mobian-r73/issue-61-followup-draft.md)
		if [ "$n" -le 30 ]; then ok "追评稿行数 = $n（≤30）"; else bad "追评稿行数 = $n（>30）"; fi
	fi
	# 零外发：草稿必须在仓内、且 send-log 无本轮新增
	local sent; sent=$(awk -F'\t' '$1 >= "2026-12-10T06:40:00Z"' versions/send-log.tsv | wc -l)
	if [ "$sent" -eq 0 ]; then ok "零外发（send-log ≥06:40Z 新增 0 行）"; else bad "send-log 本轮新增 $sent 行（应 0）"; fi
}

# --- lane b: 7.3 rebase 预演 --------------------------------------------
lane_b() {
	echo "== lane b: mobian-sm8750-7.3 rebase 预演 =="
	local rep; rep=$(latest 'reports/mobian-7.3-rebase-preflight-r73-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/mobian-7.3-rebase-preflight-r73-*.md"; return; fi
	ok "报告：$rep"
	need_grep "$rep" 'v7\.3\.8|salsa-v7\.3\.8' '报告引用 v7.3.8 tag'
	need_grep "$rep" 'git log' '报告含分支形状读数'
	need_grep "$rep" 'diff --stat|files changed' '报告含 diffstat 读数'
	need_grep "$rep" '冲突|cherry-pick|rebase' '报告记录移植方式与冲突'
	need_file 'out/mobian-r73/rebase/*'
	# 工作树形状（不采信报告自报）：wip 分支在、7.2 指针未被删、7.3 tag 已取到
	local TREE=$HOME/elden-cache/build/replay-20261129/pristine-7.2.15
	if [ -d "$TREE/.git" ]; then
		if git -C "$TREE" rev-parse --verify -q wip/mobian-sm8750-7.3 >/dev/null; then
			ok "wip/mobian-sm8750-7.3 存在（$(git -C "$TREE" rev-parse --short wip/mobian-sm8750-7.3)）"
		else bad "wip/mobian-sm8750-7.3 不存在"; fi
		if git -C "$TREE" rev-parse --verify -q refs/heads/mobian-sm8750-7.2 >/dev/null; then
			ok "mobian-sm8750-7.2 指针仍在（$(git -C "$TREE" rev-parse --short mobian-sm8750-7.2)）"
		else bad "mobian-sm8750-7.2 指针丢失"; fi
		if git -C "$TREE" rev-parse --verify -q salsa-v7.3.8 >/dev/null; then
			ok "salsa-v7.3.8 tag 已取到"
		else skip "salsa-v7.3.8 tag 未取到（fetch 失败也要在报告里说明）"; fi
	else bad "工作树不存在：$TREE"; fi
	# 不 push：本地无法离线证明，收口由 L0 用 ls-remote 核
	skip "未 push 判据离线不可证（L0 收口 ls-remote 核）"
}

# --- lane c: T114 上游化成品 -------------------------------------------
lane_c() {
	echo "== lane c: T114 phoc 上游化成品 =="
	local D=patches/upstream/phoc-osk-activate-intent-20261210
	local rep; rep=$(latest 'reports/phoc-t114-upstream-r73-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/phoc-t114-upstream-r73-*.md"; return; fi
	ok "报告：$rep"
	need_file "$D/0001-*.patch"
	need_file "$D/issue-body.md"
	need_file "$D/mr-body.md"
	need_file "$D/SEND-PLAN.md"
	if [ -f "$D/issue-body.md" ]; then
		need_grep "$D/issue-body.md" 'AI|assistant|LLM|模型' 'issue 正文含 AI 披露'
		local n; n=$(wc -l < "$D/issue-body.md"); [ "$n" -le 40 ] && ok "issue 正文 $n 行（≤40）" || bad "issue 正文 $n 行（>40）"
	fi
	if [ -f "$D/mr-body.md" ]; then
		local n; n=$(wc -l < "$D/mr-body.md"); [ "$n" -le 45 ] && ok "MR 正文 $n 行（≤45）" || bad "MR 正文 $n 行（>45）"
	fi
	# 补丁可应用 + 风格门（不采信自报：本门自己去 apply --check 到已知 phoc 树）
	local p; p=$(latest "$D/0001-*.patch")
	if [ -n "$p" ]; then
		need_grep "$rep" 'apply --check|git apply' '报告含补丁可应用读数'
		need_grep "$rep" 'msg-style|GREEN|checkpatch' '报告含风格门读数'
		if [ -d out/phoc-t114-upstream-r73/tree ]; then
			( cd out/phoc-t114-upstream-r73/tree && git apply --check "$REPO/$p" ) 2>/dev/null \
				&& ok "补丁对 out/phoc-t114-upstream-r73/tree apply --check 通过" \
				|| bad "补丁 apply --check 失败（$p）"
		else skip "无干净 phoc 树快照 ⇒ apply --check 由报告读数承担"; fi
	fi
	# 编译面：PASS 或诚实 SKIP
	need_grep "$rep" 'RESULT: PASS|SKIP' '编译读数存在（PASS 或诚实 SKIP）'
	need_grep "$rep" '不外发|未外发' '报告声明不外发'
}

# --- lane d: phosh 平台面 -----------------------------------------------
lane_d() {
	echo "== lane d: phosh 平台面判读 =="
	local rep; rep=$(latest 'reports/phosh-pipeline-r73-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/phosh-pipeline-r73-*.md"; return; fi
	ok "报告：$rep"
	need_grep "$rep" '1161145' '报告判读 1161145'
	need_grep "$rep" 'ba689419|commit-log-check' '报告给出 1161145 失败根因'
	need_grep "$rep" '1161994' '报告给出替代管线读数'
	need_grep "$rep" 'abi-compliance' '报告给出 abi-compliance 判定'
	need_grep "$rep" 'play|不 play' '报告给出 play 建议'
	need_grep "$rep" 'H25|H26' '报告覆盖两个待裁项'
	need_grep "$rep" '谁在等谁|等待方' '报告给出「谁在等谁」表'
}

# --- lane e: 通信闸门 ---------------------------------------------------
lane_e() {
	echo "== lane e: 通信闸门 =="
	local rep; rep=$(latest 'reports/d10-monitor-r73-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/d10-monitor-r73-*.md"; return; fi
	ok "报告：$rep"
	need_grep "$rep" '人类|human' '报告含人类/机器人计数'
	need_grep "$rep" 'send-rate' '报告含频门 rc 读数'
	need_file 'out/mail-r73/calendar-proposal.md'
	if [ -f out/mail-r73/calendar-proposal.md ]; then
		local days; days=$(grep -Ec '2026-12-(1[1-9]|2[01])' out/mail-r73/calendar-proposal.md)
		if [ "$days" -ge 8 ]; then ok "日历建议覆盖 $days 个日期行（≥8）"; else bad "日历建议只覆盖 $days 天（<8）"; fi
		need_grep 'out/mail-r73/calendar-proposal.md' 'rc[ =:]+0|rc=0' '日历建议带 rc=0 读数'
	fi
	need_grep "$rep" 'aw88461' '报告覆盖 aw88461 回信齐备度'
	need_grep "$rep" '零外发|未外发|未 send' '报告声明零外发'
	local sent; sent=$(awk -F'\t' '$1 >= "2026-12-10T06:40:00Z"' versions/send-log.tsv | wc -l)
	[ "$sent" -eq 0 ] && ok "零外发（send-log 新增 0 行）" || bad "send-log 本轮新增 $sent 行（应 0）"
}

# --- lane f: T120 最小修 ------------------------------------------------
lane_f() {
	echo "== lane f: T120 抽屉拖拽最小修 =="
	local D=patches-userland/phosh-T120-drag-r73
	local rep; rep=$(latest 'reports/phosh-t120-drag-r73-*.md')
	if [ -z "$rep" ]; then bad "缺 reports/phosh-t120-drag-r73-*.md"; return; fi
	ok "报告：$rep"
	need_file "$D/0001-*.patch"
	if [ -n "$(latest "$D/0001-*.patch")" ]; then
		local add; add=$(grep -c '^+' "$(latest "$D/0001-*.patch")" 2>/dev/null || echo 0)
		local del; del=$(grep -c '^-' "$(latest "$D/0001-*.patch")" 2>/dev/null || echo 0)
		if [ $((add+del)) -le 80 ]; then ok "补丁规模 +$add/−$del（≤80 行）"; else bad "补丁规模 +$add/−$del（>80 行，超出最小修口径）"; fi
	fi
	need_file 'scripts/t120-drag-probe.sh'
	if [ -x scripts/t120-drag-probe.sh ] || [ -f scripts/t120-drag-probe.sh ]; then
		if timeout -k 10 120 bash scripts/t120-drag-probe.sh --selftest >/tmp/t120-selftest.log 2>&1; then
			ok "探针 --selftest rc=0（$(grep -Eo 'PASS=[0-9]+ ?FAIL=[0-9]+' /tmp/t120-selftest.log | tail -1)）"
		else bad "探针 --selftest 失败（/tmp/t120-selftest.log）"; fi
	fi
	need_grep "$rep" 'RESULT: PASS|SKIP' '编译读数存在（PASS 或诚实 SKIP）'
	need_grep "$rep" '回滚|rollback' '报告给回滚命令'
	need_grep "$rep" '不部署|未部署' '报告声明未部署（本轮不写设备）'
}

case "${1:-}" in
	--list) echo "a b c d e f"; exit 0 ;;
	--lane) [[ ${2:-} =~ ^[a-f]$ ]] || { echo "用法: $0 --lane a|b|c|d|e|f"; exit 2; }
		"lane_$2"; printf '\n== lane %s 汇总: PASS=%d FAIL=%d SKIP=%d ==\n' "$2" "$PASS" "$FAIL" "$SKIP"
		[ "$FAIL" -eq 0 ] || exit 1; exit 0 ;;
	--all)
		for l in a b c d e f; do "lane_$l"; done
		printf '\n== 总汇总: PASS=%d FAIL=%d SKIP=%d ==\n' "$PASS" "$FAIL" "$SKIP"
		[ "$FAIL" -eq 0 ] || exit 1; exit 0 ;;
	*) echo "用法: $0 --lane a|b|c|d|e|f | --all | --list"; exit 2 ;;
esac
