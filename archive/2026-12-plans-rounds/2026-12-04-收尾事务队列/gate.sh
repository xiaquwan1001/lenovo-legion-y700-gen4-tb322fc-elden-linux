#!/usr/bin/env bash
# 收尾事务队列 gate：--lane c（事务件）| --lane d（接线）| 无参 = 两条都跑
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
#
# 设计口径（全局技能 acceptance-gate-design）：
#   A* = 静态不变量（不跑被测件也能判）；S* = 分层自测（真跑，带硬截止盒）；X* = 反向控制（门会红）。
set -uo pipefail
REPO=/home/xuqianhui/y700-elden
cd "$REPO" || exit 2
SELF=$(basename "$0")
fail() { echo "  FAIL: $*"; RC=1; }
ok() { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

RC=0
DO_C=0
DO_D=0
case "${1:---all}" in
--lane) case "${2:-}" in c) DO_C=1 ;; d) DO_D=1 ;; *) echo "usage: $SELF --lane c|d"; exit 2 ;; esac ;;
--all | "") DO_C=1; DO_D=1 ;;
*) echo "usage: $SELF [--lane c|d]"; exit 2 ;;
esac

MAIN=scripts/close-txn.sh
ST=scripts/close-txn-selftest.sh

# ---------------- lane C：事务件 ----------------
lane_c() {
	echo "== lane C：scripts/close-txn.sh + 自检 =="

	# A1 语法
	bash -n "$MAIN" && ok "A1 bash -n $MAIN" || fail "A1 bash -n $MAIN"
	bash -n "$ST" && ok "A1 bash -n $ST" || fail "A1 bash -n $ST"

	# A2 不得裸碰设备/远端（事务件只调现有入口）
	local dev
	dev=$(grep -cE 'ssh +(-[a-zA-Z]+ +)*[a-z]*@|192\.168\.7\.1|fastboot' "$MAIN" || true)
	[ "$dev" = 0 ] && ok "A2 不裸 ssh/设备地址/fastboot（0 处）" || fail "A2 事务件出现 $dev 处设备通道"

	# A3 外部命令必套 timeout -k（全局规则 14）
	local tb
	tb=$(grep -c 'timeout -k' "$MAIN" || true)
	[ "$tb" -ge 3 ] && ok "A3 timeout -k 包裹 $tb 处" || fail "A3 timeout -k 仅 $tb 处（应 ≥3）"

	# A4 三个安全开关与三态退出码在位
	for f in --dry-run --selftest --json; do
		grep -q -- "^\s*$f)" "$MAIN" && ok "A4 支持 $f" || fail "A4 缺 $f"
	done
	grep -q 'exit 2' "$MAIN" && grep -q 'rc=3\|return 3' "$MAIN" && ok "A4 三态退码（0/1/3 + 用法 2）" || fail "A4 三态退码缺失"

	# A5 远端必须是 SSH：https 出现即拒推（全局规则 14）
	grep -q '\*https://\*' "$MAIN" && ok "A5 https 远端拒推分支在位" || fail "A5 缺 https 拒推分支"

	# A6 默认只读：**全部** git 写动作必须落在 step_git 内（默认档不提交/不推送）
	local wall win
	wall=$(grep -c 'CTX_GIT" \(add\|commit\|push\)' "$MAIN" || true)
	win=$(awk '/^step_git\(\)/,/^}/' "$MAIN" | grep -c 'CTX_GIT" \(add\|commit\|push\)' || true)
	[ "$wall" -ge 3 ] && [ "$wall" = "$win" ] && ok "A6 git 写动作 $wall 处全在 step_git 内" \
		|| fail "A6 git 写动作 $wall 处 / step_git 内 $win 处（应全在内）"

	# S1 离线自检全套
	local out rc
	out=$(timeout -k 5 300 bash "$ST" 2>&1)
	rc=$?
	if [ "$rc" = 0 ]; then
		ok "S1 自检 $(printf '%s' "$out" | sed -n 's/== close-txn selftest \([0-9]*\/[0-9]*\) PASS ==/\1/p')"
	else
		fail "S1 自检 rc=$rc：$(printf '%s' "$out" | grep '  FAIL' | head -3 | tr '\n' ' ')"
	fi
	local n
	n=$(printf '%s' "$out" | sed -n 's/== close-txn selftest \([0-9]*\)\/.*/\1/p')
	[ "${n:-0}" -ge 12 ] && ok "S1 断言数 $n ≥ 12" || fail "S1 断言数 ${n:-0} < 12"

	# S2 真件 --dry-run：不建日志目录、不改工作区
	local before after
	before=$(git status --porcelain | wc -l)
	out=$(timeout -k 5 60 bash "$MAIN" --dry-run --device --push 2>&1)
	rc=$?
	after=$(git status --porcelain | wc -l)
	[ "$rc" = 0 ] && ok "S2 --dry-run rc=0" || fail "S2 --dry-run rc=$rc"
	[ "$before" = "$after" ] && ok "S2 --dry-run 不改工作区（$before 项）" || fail "S2 --dry-run 改了工作区（$before→$after）"

	# S3 真件只读步（preflight）：在真仓上能出表
	out=$(timeout -k 5 120 bash "$MAIN" --only preflight 2>&1)
	rc=$?
	[ "$rc" = 0 ] && printf '%s' "$out" | grep -q '\[PASS\] preflight' \
		&& ok "S3 真仓 preflight rc=0 且出表" || fail "S3 真仓 preflight 异常（rc=$rc）"

	# X 反向控制：doctor 红 ⇒ 主件必须 rc=1（门不是恒绿）
	local tmp stub
	tmp=$(mktemp -d "${TMPDIR:-/tmp}/close-txn-gate.XXXXXX") || { fail "X 无法建临时目录"; return; }
	stub=$tmp/doctor
	printf '#!/bin/bash\necho %s\nexit 1\n' "'{\"fail\":2,\"warn\":0}'" >"$stub"
	chmod +x "$stub"
	out=$(CTX_DOCTOR=$stub CTX_OUT=$tmp/out CTX_REMOTES="github" timeout -k 5 120 bash "$MAIN" --json 2>&1)
	rc=$?
	if [ "$rc" = 1 ] && printf '%s' "$out" | grep -q '"rc":1' \
		&& printf '%s' "$out" | grep -q '"name":"doctor","status":"FAIL"'; then
		ok "X 反向控制：doctor 红 ⇒ rc=1（门会红）"
	else
		fail "X 反向控制失败：doctor 红时 rc=$rc"
	fi
	rm -rf "$tmp"
}

# ---------------- lane D：接线 ----------------
lane_d() {
	echo "== lane D：文档接线与注册 =="

	# A1 新入口已进生成索引
	if timeout -k 5 120 python3 scripts/gen-scripts-index.py --check-struct >/dev/null 2>&1; then
		ok "A1 scripts/README.md 结构最新（新入口已注册）"
	else
		fail "A1 scripts/README.md 过期 → python3 scripts/gen-scripts-index.py"
	fi
	grep -q 'close-txn.sh' scripts/README.md && ok "A1 索引含 close-txn.sh" || fail "A1 索引无 close-txn.sh"

	# A2 收尾定义指向本件（唯一行为入口 = .pi/AGENT-OPS.md §5）
	grep -q 'scripts/close-txn.sh' .pi/AGENT-OPS.md && ok "A2 AGENT-OPS §5 已指向 close-txn.sh" || fail "A2 AGENT-OPS 缺指针"

	# A3 不是孤儿：至少 3 个文件引用它（脚本自身不算）
	local refs
	refs=$(grep -rl 'close-txn' --include='*.md' --include='*.sh' . 2>/dev/null | grep -v 'scripts/close-txn' | grep -v '^./out/' | wc -l)
	[ "$refs" -ge 3 ] && ok "A3 被 $refs 个文件引用" || fail "A3 引用者仅 $refs 个（应 ≥3）"

	# A4 lane 前置件齐（规则 26）
	local P=.pi/plans/2026-12-04-收尾事务队列
	for f in "$P/PLAN.md" "$P/gate.sh" "$P/REPORT.md"; do
		[ -f "$f" ] && ok "A4 存在 $f" || fail "A4 缺 $f"
	done

	# S1 全量 doctor：新脚本不得引入门红
	local out rc
	out=$(timeout -k 5 900 bash scripts/check-doctor.sh 2>&1)
	rc=$?
	local nf
	nf=$(printf '%s' "$out" | grep -c '  \[FAIL\]' || true)
	if [ "$rc" = 0 ] && [ "$nf" = 0 ]; then
		ok "S1 全量 check-doctor FAIL=0"
	else
		fail "S1 check-doctor rc=$rc FAIL=$nf：$(printf '%s' "$out" | grep '  \[FAIL\]' | head -3 | tr '\n' ' ')"
	fi
}

[ "$DO_C" = 1 ] && lane_c
[ "$DO_D" = 1 ] && lane_d

echo "== gate rc=$RC =="
exit "$RC"
