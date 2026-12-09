#!/bin/bash
# gate.sh — 第七十轮（T113 cell 出网取 PI 读数 / Krzysztof 线程处置）
# 用法: gate.sh [--lane a|e|r|all] [--selftest]
# 退出码: 0 全绿 / 1 有 FAIL / 2 用法错。SKIP 必须打印理由。
set -uo pipefail
SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
cd "$(dirname "$0")/../../.." || exit 2
ROOT=$(pwd)
LANE=all
[ "${1:-}" = "--lane" ] && LANE=${2:-all}
[ "${1:-}" = "--selftest" ] && LANE=selftest

PASS=0; FAIL=0; SKIP=0
ok()   { PASS=$((PASS+1)); printf 'PASS  %s\n' "$*"; }
bad()  { FAIL=$((FAIL+1)); printf 'FAIL  %s\n' "$*"; }
skip() { SKIP=$((SKIP+1)); printf 'SKIP  %s\n' "$*"; }

have()  { [ -s "$1" ]; }
grepq() { grep -qE "$2" "$1" 2>/dev/null; }

DEV_REPORT=${DEV_REPORT:-reports/t113-egress-r70-20261209.md}
MAIL_REPORT=${MAIL_REPORT:-reports/wcn7861-krzysztof-thread-r70-20261209.md}
REVIEW_REPORT=${REVIEW_REPORT:-reports/r70-review.md}
EGRESS_SCRIPT=${EGRESS_SCRIPT:-scripts/cell-egress-proxy.sh}

lane_a() {
	have "$DEV_REPORT" || { bad "a: 缺报告 $DEV_REPORT"; return; }
	# 判据 1：cell→droidguard 原始输出（阴性对照 + 通路）
	grepq "$DEV_REPORT" 'droidguard\.googleapis\.com' && ok "a1: 报告含 droidguard 端点读数" || bad "a1: 报告未含 droidguard 读数"
	grepq "$DEV_REPORT" 'Connection timed out|超时' && ok "a1b: 含直连超时（阴性对照）" || bad "a1b: 缺阴性对照（直连超时原始行）"
	# 判据 2：verdict 或诚实 SKIP
	if grepq "$DEV_REPORT" 'deviceRecognitionVerdict' && grepq "$DEV_REPORT" 'MEETS_'; then
		ok "a2: 报告含 deviceRecognitionVerdict + MEETS_*"
	elif grepq "$DEV_REPORT" 'SKIP' && grepq "$DEV_REPORT" '断在'; then
		skip "a2: 诚实 SKIP（报告写明断点与下一步）"
	else
		bad "a2: 既无 verdict 数组也无诚实 SKIP 段"
	fi
	# 判据 3：日期/build
	grepq "$DEV_REPORT" 'release 61|release61|"release": 61' && ok "a3: 记了 release" || bad "a3: 缺 release 记录"
	# 判据 4：回滚
	grepq "$DEV_REPORT" '包数 139|包数=139|139 ' && ok "a4: 包数 139 回原值" || bad "a4: 缺包数回原值读数"
	grepq "$DEV_REPORT" 'net-selfheal' && ok "a4b: 含 net-selfheal 回滚读数" || bad "a4b: 缺 net-selfheal 回滚读数"
	# 工具件
	if [ -x "$EGRESS_SCRIPT" ]; then
		ok "a5: $EGRESS_SCRIPT 可执行"
		if bash "$EGRESS_SCRIPT" --selftest >/tmp/r70-egress-selftest.log 2>&1; then
			ok "a5b: cell-egress-proxy --selftest rc=0"
		else
			bad "a5b: cell-egress-proxy --selftest rc!=0（见 /tmp/r70-egress-selftest.log）"
		fi
	if grep -qE '(^|[^-])revert' "$EGRESS_SCRIPT"; then ok "a5c: 脚本含 revert 面（apply/revert/check 子命令形态）"; else bad "a5c: 脚本缺 revert 面"; fi
	else
		bad "a5: 缺 $EGRESS_SCRIPT"
	fi
	# 不留后台/锁
	pgrep -fa 'socat .*LISTEN' >/dev/null 2>&1 && bad "a6: 残留 socat 监听进程" || ok "a6: 无残留 socat 监听"
	scripts/device-lock.sh --status 2>/dev/null | grep -q '^free' && ok "a7: 设备锁 free" || bad "a7: 设备锁非 free"
}

lane_e() {
	have "$MAIL_REPORT" || { bad "e: 缺报告 $MAIL_REPORT"; return; }
	grepq "$MAIL_REPORT" 'Same comments as before' && ok "e1: 引了他 12-07 原话" || bad "e1: 未引用被处理的那封信"
	grepq "$MAIL_REPORT" 'build/test|build 命令|dt_binding_check' && ok "e2: 覆盖 build 命令这条" || bad "e2: 未覆盖 build 命令意见"
	grepq "$MAIL_REPORT" 'MID|lore\.kernel\.org' && ok "e3: 引用带 MID/lore 可回查" || bad "e3: 论断缺 MID/lore"
	grepq "$MAIL_REPORT" '风格偏好' && ok "e4: 有风格偏好段" || bad "e4: 缺风格偏好段"
	grepq "$MAIL_REPORT" '12-15|2026-12-15' && ok "e5: 含 12-15 投前必改项" || bad "e5: 缺 12-15 投前清单"
	if grepqi "$MAIL_REPORT" 'v5'; then ok "e6: 落到 v5 判定"; else bad "e6: 未落到 v5 判定"; fi
}

lane_r() {
	have "$REVIEW_REPORT" || { bad "r: 缺复核报告 $REVIEW_REPORT"; return; }
	grepq "$REVIEW_REPORT" '独立重跑|自己重跑|re-run' && ok "r1: 复核含独立重跑记录" || bad "r1: 复核未说明独立重跑"
	if grepq "$REVIEW_REPORT" 'ACCEPT|FAIL=0|无 FAIL'; then ok "r2: 复核给出 ACCEPT 结论"; else bad "r2: 复核未给 ACCEPT/无 FAIL 结论"; fi
}

grepqi() { grep -qiE "$2" "$1" 2>/dev/null; }

selftest() {
	# 造坏 ①：报告全缺 ⇒ rc=1；造坏 ②：只缺 EGRESS_SCRIPT ⇒ a5 红
	local rc
	DEV_REPORT=/nonexistent/x.md MAIL_REPORT=/nonexistent/y.md REVIEW_REPORT=/nonexistent/z.md \
		bash "$SELF" --lane all >/dev/null 2>&1; rc=$?
	[ "$rc" = 1 ] && ok "selftest: 缺全部报告 ⇒ rc=1（造坏有效）" || bad "selftest: 缺报告却 rc=$rc"
	# 造好：把现有报告复制成合成绿样本（仅 a2/a4 这类可造）——用假报告验证不误红缺件
	local t; t=$(mktemp -d)
	printf 'droidguard.googleapis.com\nConnection timed out\nSKIP 断在 DNS 层\n"release": 61\n包数 139\nnet-selfheal rc=0\n' > "$t/dev.md"
	DEV_REPORT="$t/dev.md" bash "$SELF" --lane a >/dev/null 2>&1
	grep -q 'FAIL  a2' <(DEV_REPORT="$t/dev.md" bash "$SELF" --lane a 2>&1) && bad "selftest: 诚实 SKIP 样本被误判 a2 红" || ok "selftest: 诚实 SKIP 样本不误红 a2"
	rm -rf "$t"
}

case "$LANE" in
	a) lane_a ;;
	e) lane_e ;;
	r) lane_r ;;
	all) lane_a; lane_e; lane_r ;;
	selftest) selftest ;;
	*) echo "usage: gate.sh [--lane a|e|r|all] [--selftest]" >&2; exit 2 ;;
esac
printf '\n== PASS=%d FAIL=%d SKIP=%d ==\n' "$PASS" "$FAIL" "$SKIP"
[ "$FAIL" -eq 0 ]
