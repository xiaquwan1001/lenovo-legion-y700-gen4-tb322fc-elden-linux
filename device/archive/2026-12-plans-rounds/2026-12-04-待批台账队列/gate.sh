#!/usr/bin/env bash
# 待批台账队列 gate：--lane e（求值器）| --lane f（接线）| 无参 = 两条都跑
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=/home/xuqianhui/y700-elden
cd "$REPO" || exit 2
SELF=$(basename "$0")
fail() { echo "  FAIL: $*"; RC=1; }
ok() { echo "  ok:   $*"; }

RC=0
DO_E=0
DO_F=0
case "${1:---all}" in
--lane) case "${2:-}" in e) DO_E=1 ;; f) DO_F=1 ;; *) echo "usage: $SELF --lane e|f"; exit 2 ;; esac ;;
--all | "") DO_E=1; DO_F=1 ;;
*) echo "usage: $SELF [--lane e|f]"; exit 2 ;;
esac

PQ=scripts/pending-queue.py
LEDGER=.pi/pending/ledger.jsonl

lane_e() {
	echo "== lane E：pending-queue 求值器 + 台账 =="

	# A1 语法与入口
	python3 -m py_compile "$PQ" && ok "A1 py_compile $PQ" || fail "A1 py_compile $PQ"
	for f in --check --due --json --brief --selftest --date; do
		grep -q -- "\"$f\"" "$PQ" && ok "A1 支持 $f" || fail "A1 缺 $f"
	done

	# A2 只读：不得有任何外发/写盘通道
	local n
	n=$(grep -cE 'sendmail|send-email|subprocess|os\.system|urlopen|requests\.|shutil\.move|git (push|commit)|(^|[^a-z])gh ' "$PQ" || true)
	[ "$n" = 0 ] && ok "A2 无外发/写盘通道（0 处）" || fail "A2 出现 $n 处外发/写盘调用"

	# A3 真台账 schema
	local out
	out=$(timeout -k 5 120 python3 "$PQ" --check 2>&1)
	if [ $? -eq 0 ] && printf '%s' "$out" | grep -q 'schema 全绿'; then
		ok "A3 真台账 $LEDGER schema 全绿（$(printf '%s' "$out" | sed -n 's/.*台账 \([0-9]*\) 条.*/\1/p') 条）"
	else
		fail "A3 真台账 schema 红：$(printf '%s' "$out" | grep FAIL | head -2 | tr '\n' ' ')"
	fi

	# S1 自检
	out=$(timeout -k 5 120 python3 "$PQ" --selftest 2>&1)
	local rc=$?
	local cnt
	cnt=$(printf '%s' "$out" | sed -n 's/== pending-queue selftest \([0-9]*\/[0-9]*\) PASS ==/\1/p')
	[ "$rc" = 0 ] && ok "S1 自检 $cnt" || fail "S1 自检 rc=$rc：$(printf '%s' "$out" | grep '  FAIL' | head -3 | tr '\n' ' ')"

	# S2 日期回放双向（阴性 + 阳性）
	out=$(timeout -k 5 120 python3 "$PQ" --date 2026-12-08 --brief 2>&1)
	printf '%s' "$out" | grep -q 'due=0' && ok "S2 12-08 回放 due=0（阴性对照）" || fail "S2 12-08 回放非 0：$out"
	out=$(timeout -k 5 120 python3 "$PQ" --date 2026-12-10 --brief 2>&1)
	local miss=""
	for id in B1 B3 B4; do
		printf '%s' "$out" | grep -q "$id" || miss="$miss $id"
	done
	[ -z "$miss" ] && ok "S2 12-10 回放命中 B1/B3/B4" || fail "S2 12-10 回放缺：$miss"

	# S3 --json 结构
	out=$(timeout -k 5 120 python3 "$PQ" --json 2>&1)
	if printf '%s' "$out" | python3 -c 'import json,sys; d=json.load(sys.stdin); assert set(d["counts"])=={"due","scheduled","conditions","closed"}; assert d["rc"]==0' 2>/dev/null; then
		ok "S3 --json 结构（counts/rc 齐）"
	else
		fail "S3 --json 结构不符"
	fi

	# X 反向控制：坏台账必须判红（重复 id）
	local tmp
	tmp=$(mktemp -d "${TMPDIR:-/tmp}/pending-gate.XXXXXX") || { fail "X 无法建临时目录"; return; }
	head -1 "$LEDGER" >"$tmp/bad.jsonl"
	head -1 "$LEDGER" >>"$tmp/bad.jsonl"
	out=$(timeout -k 5 60 python3 "$PQ" --check --ledger "$tmp/bad.jsonl" 2>&1)
	rc=$?
	if [ "$rc" = 1 ] && printf '%s' "$out" | grep -q 'id 重复'; then
		ok "X 反向控制：重复 id ⇒ rc=1"
	else
		fail "X 反向控制失败：rc=$rc"
	fi
	rm -rf "$tmp"
}

lane_f() {
	echo "== lane F：接线（close-txn 的 pending 步 + 文档） =="

	# A1 步骤真在脚本里
	grep -q 'step_pending()' scripts/close-txn.sh && ok "A1 close-txn 有 step_pending" || fail "A1 缺 step_pending"
	grep -q 'ALL_STEPS="preflight gens counts pending doctor device git"' scripts/close-txn.sh \
		&& ok "A1 ALL_STEPS 含 pending" || fail "A1 ALL_STEPS 未含 pending"
	grep -q 'CTX_PENDING' scripts/close-txn.sh && ok "A1 有 CTX_PENDING 接缝" || fail "A1 缺 CTX_PENDING"

	# A2 自检覆盖 pending 三态
	local n
	n=$(grep -c 'pending-' scripts/close-txn-selftest.sh || true)
	[ "$n" -ge 3 ] && ok "A2 自检含 pending 用例 $n 条" || fail "A2 自检缺 pending 用例"

	# A3 文档接线
	grep -q 'pending-queue.py' .pi/AGENT-OPS.md && ok "A3 AGENT-OPS 已指向 pending-queue.py" || fail "A3 AGENT-OPS 缺指针"
	[ -f .pi/pending/README.md ] && ok "A3 存在 .pi/pending/README.md" || fail "A3 缺 schema 说明"

	# A4 新入口已进生成索引
	if timeout -k 5 120 python3 scripts/gen-scripts-index.py --check-struct >/dev/null 2>&1; then
		ok "A4 scripts/README.md 结构最新"
	else
		fail "A4 scripts/README.md 过期 → python3 scripts/gen-scripts-index.py"
	fi
	grep -q 'pending-queue.py' scripts/README.md && ok "A4 索引含 pending-queue.py" || fail "A4 索引缺 pending-queue.py"

	# S1 收尾事务自检全过
	local out rc
	out=$(timeout -k 5 300 bash scripts/close-txn-selftest.sh 2>&1)
	rc=$?
	if [ "$rc" = 0 ]; then
		ok "S1 close-txn 自检 $(printf '%s' "$out" | sed -n 's/== close-txn selftest \([0-9]*\/[0-9]*\) PASS ==/\1/p')"
	else
		fail "S1 close-txn 自检 rc=$rc：$(printf '%s' "$out" | grep '  FAIL' | head -3 | tr '\n' ' ')"
	fi

	# S2 真仓 pending 步（只读）
	out=$(timeout -k 5 120 bash scripts/close-txn.sh --only pending 2>&1)
	rc=$?
	if [ "$rc" = 0 ] || [ "$rc" = 3 ]; then
		ok "S2 真仓 pending 步 rc=$rc：$(printf '%s' "$out" | grep -o 'due=[0-9]* \[[^]]*\]' | head -1)"
	else
		fail "S2 真仓 pending 步异常 rc=$rc"
	fi

	# S3 全量 doctor
	out=$(timeout -k 5 900 bash scripts/check-doctor.sh 2>&1)
	rc=$?
	local nf
	nf=$(printf '%s' "$out" | grep -c '  \[FAIL\]' || true)
	[ "$rc" = 0 ] && [ "$nf" = 0 ] && ok "S3 全量 check-doctor FAIL=0" \
		|| fail "S3 check-doctor rc=$rc FAIL=$nf：$(printf '%s' "$out" | grep '  \[FAIL\]' | head -3 | tr '\n' ' ')"
}

[ "$DO_E" = 1 ] && lane_e
[ "$DO_F" = 1 ] && lane_f
echo "== gate rc=$RC =="
exit "$RC"
