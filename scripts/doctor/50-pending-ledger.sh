#!/bin/bash
# 50-pending-ledger.sh — §50 待批台账门（`.pi/pending/ledger.jsonl` 是常驻真值，不是当轮报告）。
#
# 立此节的原因（2026-12-08 门禁机械化盘点 reports/reorg-gates-20261208.md §1.1①）：
#   `.pi/pending/ledger.jsonl` 是「待人工 / 待外发 / 待设备」的唯一真值（.pi/AGENT-OPS.md §5），
#   每天被 host-queue 的 pending-due 作业读、每轮收尾被 close-txn 的 pending 步读。
#   它此前只被 2026-12-04 那两批**一次性轮次门**验过一次；轮次一归档 ⇒ 台账坏了没人知道
#   （缺 id/kind/trigger、id 重复、草稿死链、到期求值器改坏，全都静默变成「今天没有到期项」）。
#   本节只搬判据本体，**不搬**当轮报告路径/12-08 快照这些一次性锚点。
#
# 判据（A 静态不变量 / S 分层自测 / X 阴性控制）：
#   A1 `scripts/pending-queue.py` 可解析（`ast.parse`；不用 py_compile，免得写 __pycache__ 落仓）
#   A2 入口面在：--check/--due/--json/--brief/--selftest/--date/--ledger
#   A3 只读：求值器内 0 处外发/写盘通道（sendmail/send-email/subprocess/os.system/urlopen/
#      requests./shutil.move/git push|commit/gh）
#   A4 真台账 schema 全绿：`--check` rc=0 且印「schema 全绿」（坏台账自己会逐条列 errs）
#   A5 `--json` 形状 + 与 `--brief` 自洽：counts 四键齐、rc==0、
#      due+scheduled+conditions == --brief 的 open、closed == --brief 的 closed
#   S1 求值器自带 `--selftest` 全过（夹具 4 条 + 6 条阴性对照 + 日期回放；实测 0.02 s）
#   S2 日期回放在**夹具副本**上（不读真台账内容 ⇒ 判据不会随台账推进而过期或变绿）：
#      12-08 due=0 / 12-09 只命中 L1 / 12-10 命中 L1+L2 / 12-20 L1 逾期 11 天
#   X1 真台账首行 cp 成副本再复制一行 ⇒ `--check --ledger 副本` 必 rc=1 且印「id 重复」
#      （真台账只读：cp 出去改副本，绝不写 .pi/pending/）
#   X2 夹具里把 L1 的 trigger.date 12-09 改成 12-11 ⇒ S2 的「12-09 命中 L1」必红
#      （证明回放断言对台账内容有判别力，不是恒绿）
# 分档：纯文本 + 十余次 python 短调用（实测 ~0.3 s）⇒ 进 fast 档（不跑全仓扫描、不联网、不碰设备）。
# 反作弊：`--selftest` 只跑 X1/X2 两条阴性控制；默认两者都跑；`--no-selftest` 跳过 X 段。
. "$(dirname "$0")/_lib.sh"

PQ="$HELPERS/pending-queue.py"
LEDGER=".pi/pending/ledger.jsonl"
FAILS=0
bad() { FAILS=$((FAILS + 1)); printf '  [FAIL] %s\n' "$1"; }

SELFTEST_ONLY=0
NO_SELFTEST=0
case "${1:-}" in
--selftest) SELFTEST_ONLY=1 ;;
--no-selftest) NO_SELFTEST=1 ;;
esac

section '50. 待批台账（.pi/pending/ledger.jsonl schema + 到期求值器）'

if ! command -v python3 >/dev/null 2>&1; then
	warnf "SKIP：缺 python3（判据未核，不是绿）"
	exit 0
fi

TMPD=$(mktemp -d "${TMPDIR:-/tmp}/doctor50.XXXXXX") || {
	warnf "SKIP：无法建临时目录（判据未核，不是绿）"
	exit 0
}
trap 'rm -rf "$TMPD"' EXIT INT TERM

# ---------------------------------------------------------------- 夹具台账（S2/X2 共用）
# 4 条：L1 12-09 到期、L2 12-10 到期、L3 只有 condition、L4 已结。
write_fixture() { # $1=目标文件 $2=L1 的日期（X2 用 2026-12-11 改坏）
	cat >"$1" <<EOF
{"id": "L1", "kind": "ping", "title": "夹具：有日期的条目", "action": "-", "trigger": {"date": "$2"}, "owner": "agent", "state": "open"}
{"id": "L2", "kind": "send", "title": "夹具：第二天到期", "action": "-", "trigger": {"date": "2026-12-10"}, "owner": "agent", "state": "open"}
{"id": "L3", "kind": "human", "title": "夹具：仅条件触发", "action": "-", "trigger": {"condition": "人在场"}, "owner": "user", "state": "open"}
{"id": "L4", "kind": "issue", "title": "夹具：已结", "action": "-", "trigger": {"date": "2026-01-01"}, "owner": "agent", "state": "done"}
EOF
}

# 一次 python 调用跑完 4 个回放日期，输出 "rc=<rc> due=<ids> late=<id:days> sched=<n>"
cat >"$TMPD/replay.py" <<'PY'
import json, subprocess, sys

pq, ledger = sys.argv[1], sys.argv[2]
for day in sys.argv[3:]:
    r = subprocess.run([sys.executable, pq, '--json', '--ledger', ledger, '--date', day],
                       capture_output=True, text=True)
    try:
        d = json.loads(r.stdout or '{}')
    except ValueError:
        print('%s rc=%d due=<unparsable> late=- sched=-' % (day, r.returncode))
        continue
    due = ','.join(x['id'] for x in d.get('due', [])) or '-'
    late = ','.join('%s:%d' % (x['id'], x['delta_days']) for x in d.get('due', [])) or '-'
    print('%s rc=%d due=%s late=%s sched=%d'
          % (day, r.returncode, due, late, d.get('counts', {}).get('scheduled', -1)))
PY

# S2 断言族：$1=夹具台账，印 doctor 行并返回失败数
replay_assertions() {
	local fx="$1" out
	out=$(timeout -k 2 15 python3 "$TMPD/replay.py" "$PQ" "$fx" \
		2026-12-08 2026-12-09 2026-12-10 2026-12-20 2>&1) || true
	if printf '%s' "$out" | grep -q '^2026-12-08 rc=0 due=- late=- sched=2$'; then
		ok "S2 12-08 回放：due=0 且 scheduled=2（阴性对照）"
	else
		bad "S2 12-08 回放 期望 'rc=0 due=- sched=2'，现查 '$(printf '%s' "$out" | grep '^2026-12-08 ' || echo 缺失)'"
	fi
	if printf '%s' "$out" | grep -q '^2026-12-09 rc=0 due=L1 late=L1:0 sched=1$'; then
		ok "S2 12-09 回放：只命中 L1（不误伤 L2）"
	else
		bad "S2 12-09 回放 期望 'due=L1 sched=1'，现查 '$(printf '%s' "$out" | grep '^2026-12-09 ' || echo 缺失)'"
	fi
	if printf '%s' "$out" | grep -q '^2026-12-10 rc=0 due=L1,L2 late=L1:1,L2:0 sched=0$'; then
		ok "S2 12-10 回放：命中 L1+L2 且逾期天数正确"
	else
		bad "S2 12-10 回放 期望 'due=L1,L2 late=L1:1,L2:0'，现查 '$(printf '%s' "$out" | grep '^2026-12-10 ' || echo 缺失)'"
	fi
	if printf '%s' "$out" | grep -q '^2026-12-20 rc=0 due=L1,L2 late=L1:11,L2:10 sched=0$'; then
		ok "S2 12-20 回放：迟到 11 天记账"
	else
		bad "S2 12-20 回放 期望 'late=L1:11,L2:10'，现查 '$(printf '%s' "$out" | grep '^2026-12-20 ' || echo 缺失)'"
	fi
}

# ---------------------------------------------------------------- 判据本体
if [ "$SELFTEST_ONLY" = 0 ]; then
	# A1 可解析（ast.parse：只读，不落 __pycache__）
	if [ ! -f "$PQ" ]; then
		bad "缺求值器 scripts/pending-queue.py（台账没有读数入口）"
	else
		if timeout -k 2 15 python3 -c 'import ast,sys; ast.parse(open(sys.argv[1],encoding="utf-8").read())' "$PQ" 2>/dev/null; then
			ok "A1 求值器可解析（ast.parse scripts/pending-queue.py）"
		else
			bad "A1 scripts/pending-queue.py 语法错误（ast.parse 失败）⇒ 到期读数整体不可用"
		fi
		_miss=""
		for f in --check --due --json --brief --selftest --date --ledger; do
			grep -q -- "\"$f\"" "$PQ" || _miss="$_miss $f"
		done
		if [ -z "$_miss" ]; then
			ok "A2 入口面齐全（--check/--due/--json/--brief/--selftest/--date/--ledger）"
		else
			bad "A2 求值器缺入口：${_miss# }（宿主/收尾读台账的路径会断）"
		fi
		_n=$(grep -cE 'sendmail|send-email|subprocess|os\.system|urlopen|requests\.|shutil\.move|git (push|commit)|(^|[^a-z])gh ' "$PQ" || true)
		if [ "$_n" = 0 ]; then
			ok "A3 求值器只读（外发/写盘通道 0 处）"
		else
			bad "A3 求值器出现 $_n 处外发/写盘调用（期望 0；台账求值器必须只读）"
		fi
	fi

	# A4 真台账 schema
	if [ ! -f "$LEDGER" ]; then
		bad "A4 缺台账 $LEDGER（待批/待外发/待设备的真值不见了）"
	else
		_rc=0
		_out=$(timeout -k 2 30 python3 "$PQ" --check 2>&1) || _rc=$?
		_cnt=$(printf '%s' "$_out" | sed -n 's/.*台账 \([0-9]\{1,\}\) 条 schema 全绿.*/\1/p')
		if [ "$_rc" -eq 0 ] && [ -n "$_cnt" ]; then
			ok "A4 真台账 $LEDGER schema 全绿（$_cnt 条）"
		else
			bad "A4 真台账 schema 期望 rc=0 +「schema 全绿」，现查 rc=$_rc：$(printf '%s' "$_out" | grep -m2 'FAIL' | tr '\n' ' ')"
		fi

		# A5 --json 形状 + 与 --brief 自洽
		_rc=0
		_js=$(timeout -k 2 30 python3 "$PQ" --json 2>&1) || _rc=$?
		_br=$(timeout -k 2 30 python3 "$PQ" --brief 2>&1)
		_sum=$(printf '%s' "$_js" | timeout -k 2 15 python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception as e:
    print("unparsable: %s" % e); raise SystemExit(0)
keys = set(d.get("counts") or {})
c = d.get("counts") or {}
print("%d|%d|%d|%d" % (d.get("rc", -1),
      c.get("due", -1) + c.get("scheduled", -1) + c.get("conditions", -1),
      c.get("closed", -1), 1 if keys == {"due","scheduled","conditions","closed"} else 0))' 2>/dev/null)
	_bopen=$(printf '%s' "$_br" | sed -n 's/.* open=\([0-9]\{1,\}\) closed=\([0-9]\{1,\}\).*/\1/p')
	_bclosed=$(printf '%s' "$_br" | sed -n 's/.* open=\([0-9]\{1,\}\) closed=\([0-9]\{1,\}\).*/\2/p')
	IFS='|' read -r _jrc _jopen _jclosed _jkeys <<<"${_sum:-x|x|x|0}"
	if [ "$_jrc" = 0 ] && [ "$_jkeys" = 1 ] && [ "$_jopen" = "${_bopen:-none}" ] && [ "$_jclosed" = "${_bclosed:-none}" ]; then
		ok "A5 --json 形状齐（counts/rc=0）且与 --brief 自洽（open=$_jopen closed=$_jclosed）"
	else
		bad "A5 --json 期望 rc=0 且 counts 四键齐、open/closed 与 --brief 一致；现查 rc=$_jrc keys齐=$_jkeys json(open=$_jopen closed=$_jclosed) brief(open=${_bopen:-?} closed=${_bclosed:-?})"
	fi

		# S1 求值器自带自检
		_rc=0
		_out=$(timeout -k 2 60 python3 "$PQ" --selftest 2>&1) || _rc=$?
		_case=$(printf '%s' "$_out" | sed -n 's/== pending-queue selftest \([0-9]\{1,\}\/[0-9]\{1,\}\) PASS ==/\1/p')
		if [ "$_rc" -eq 0 ] && [ -n "$_case" ]; then
			ok "S1 求值器 --selftest 全过（$_case：夹具 + 阴性对照 + 日期回放）"
		else
			bad "S1 求值器 --selftest 期望 rc=0 且印 PASS 计数，现查 rc=$_rc（$_case）：$(printf '%s' "$_out" | grep -m3 'FAIL' | tr '\n' ' ')"
		fi
	fi

	# S2 日期回放在夹具副本上
	write_fixture "$TMPD/fixture.jsonl" 2026-12-09
	replay_assertions "$TMPD/fixture.jsonl"
fi

# ---------------------------------------------------------------- X 阴性控制
if [ "$NO_SELFTEST" = 0 ]; then
	printf '\n== 50-selftest 阴性控制（改坏必红） ==\n'
	if [ -f "$LEDGER" ]; then
		head -1 "$LEDGER" >"$TMPD/dup.jsonl"
		head -1 "$LEDGER" >>"$TMPD/dup.jsonl"
		_rc=0
		_out=$(timeout -k 2 30 python3 "$PQ" --check --ledger "$TMPD/dup.jsonl" 2>&1) || _rc=$?
		if [ "$_rc" -eq 1 ] && printf '%s' "$_out" | grep -q 'id 重复'; then
			ok "X1 真台账首行复制成两行 ⇒ --check rc=1 且点名「id 重复」（台账只读，副本在 $TMPD）"
		else
			bad "X1 重复 id 期望 rc=1 +「id 重复」，现查 rc=$_rc：$(printf '%s' "$_out" | grep -m1 FAIL | tr -d '\n')"
		fi
	else
		warnf "SKIP X1：真台账不存在（阴性控制未核）"
	fi

	# X2：把夹具 L1 的日期改坏 ⇒ 「12-09 只命中 L1」必须不再成立
	write_fixture "$TMPD/fixture-bad.jsonl" 2026-12-11
	_out=$(timeout -k 2 15 python3 "$TMPD/replay.py" "$PQ" "$TMPD/fixture-bad.jsonl" 2026-12-09 2>&1)
	if printf '%s' "$_out" | grep -q '^2026-12-09 rc=0 due=L1 late=L1:0 sched=1$'; then
		bad "X2 日期改坏后 12-09 回放仍命中 L1（期望不命中）⇒ S2 断言无判别力"
	else
		ok "X2 夹具 L1 日期 12-09→12-11 ⇒ 12-09 回放不再命中（现查：$(printf '%s' "$_out" | tr -d '\n')）"
	fi
fi

[ "$SELFTEST_ONLY" = 1 ] && { [ "$FAILS" -eq 0 ] && echo "  SELFTEST OK（阴性控制全部按预期判红）" || echo "  SELFTEST FAIL（$FAILS 条）"; }
exit 0
