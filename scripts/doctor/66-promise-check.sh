#!/bin/bash
# 66-promise-check.sh — §66 外发「口头支票」台账门（versions/promise-ledger.tsv ↔ scripts/promise-check.py）。
#
# 立此节的原因（2026-12-16 用户定，Krzysztof 2026-12-16 邮件触发）：
#   回信里许诺「in the next revision / in v8 / not posted yet」的修订若因频率门排期未到而没投，
#   对方看不到代码也评审不了（原话："Really, where? I see no such code."）。判据本体 =
#   scripts/promise-check.py，真值 = versions/promise-ledger.tsv；本节守：判据在、能判红/判绿、
#   真台账无未上报的开放支票（已上报用户待裁 = warn 不是 FAIL；未上报未来排期/逾期/当日到期 = FAIL）。
#
# 判据（A 静态 / S 夹具 / X 反作弊）：
#   A1 判据可跑（--help rc=0）
#   A2 判据 --selftest 13/13 PASS（正/负夹具 + 坏表 + 扫描 + 未登记提醒）
#   A3 真台账跑一遍（today=UTC 今日）：rc=2（表坏/不可读）⇒ FAIL；行内 [FAIL] 照打
#   S1 必红夹具（open + 未来排期 + escalation=none）⇒ rc=1 且点名「须上报用户裁决是否提前排期」
#   S2 必绿夹具（同件 + escalation=user:date:ok）⇒ rc=0
#   X  反作弊：把判据副本 verdict_fail 的 'FAIL' 改成 'ok' 后，同一必红夹具必须 rc=0
#
# 分档：纯离线 python 短跑（<0.5 s）⇒ 进 fast 档。
. "$(dirname "$0")/_lib.sh"

section '66. 外发口头支票台账（versions/promise-ledger.tsv ↔ promise-check.py）'

CHECKER="$HELPERS/promise-check.py"
LEDGER="$ROOT/versions/promise-ledger.tsv"
FAILS=0
bad() { FAILS=$((FAILS + 1)); printf '  [FAIL] %s\n' "$1"; }

if ! command -v python3 >/dev/null 2>&1; then
	warnf "SKIP：缺 python3（判据未核，不是绿）"
	exit 0
fi
TMPD=$(mktemp -d "${TMPDIR:-/tmp}/doctor66.XXXXXX") || {
	warnf "SKIP：无法建临时目录（判据未核，不是绿）"
	exit 0
}
trap 'rm -rf "$TMPD"' EXIT INT TERM

# ---------------------------------------------------------------- A1/A2 判据本体
if [ ! -f "$CHECKER" ]; then
	bad "A1 缺 scripts/promise-check.py（口头支票判据本体）→ 用 git show 取回再跑"
else
	if timeout -k 2 20 python3 "$CHECKER" --help >/dev/null 2>&1; then
		ok "A1 判据本体可跑（--help rc=0）"
	else
		bad "A1 scripts/promise-check.py --help 非 0 ⇒ 判据失效"
	fi
	_rc=0
	_out=$(timeout -k 2 60 python3 "$CHECKER" --selftest 2>&1) || _rc=$?
	if [ "$_rc" -eq 0 ] && printf '%s' "$_out" | grep -q 'selftest: 13/13 PASS'; then
		ok "A2 判据 --selftest 13/13 PASS（正/负夹具 + 坏表 rc=2 + 疑似支票扫描）"
	else
		bad "A2 判据 --selftest 红（rc=$_rc）：$(printf '%s' "$_out" | tail -2 | tr '\n' ' ')"
	fi
fi

# ---------------------------------------------------------------- A3 真台账
if [ -f "$CHECKER" ] && [ -f "$LEDGER" ]; then
	_today=$(date -u +%F)
	_rc=0
	_out=$(timeout -k 2 30 python3 "$CHECKER" --today "$_today" 2>&1) || _rc=$?
	if [ "$_rc" -eq 2 ]; then
		bad "A3 真台账坏/不可读（promise-check rc=2）：$(printf '%s' "$_out" | tail -2 | tr '\n' ' ')"
	else
		printf '%s\n' "$_out"
		if [ "$_rc" -eq 0 ]; then
			ok "A3 真台账（today=$_today）无 FAIL（已上报待裁行可 WARN）"
		else
			bad "A3 真台账（today=$_today）有开放口头支票未处理（见上方 [FAIL]）"
		fi
	fi
elif [ -f "$CHECKER" ]; then
	bad "A3 缺 versions/promise-ledger.tsv（口头支票唯一真源）"
fi

# ---------------------------------------------------------------- S 夹具真跑
if [ -f "$CHECKER" ]; then
	R="$TMPD/root"
	mkdir -p "$R/out" "$R/art" "$R/versions" "$R/TASKS"
	printf 'promise line\n' > "$R/out/mail.txt"
	printf '## A\n' > "$R/TASKS/HUMAN.md"
	{
		printf 'id\tpromised_at\tto\tevidence\tartifact\tscheduled\tstate\tsent_evidence\tescalation\n'
		printf 'P01\t2026-12-15\tx@y\tout/mail.txt:1\tart\t2026-12-18\topen\t-\tnone\n'
	} > "$TMPD/red.tsv"
	{
		printf 'id\tpromised_at\tto\tevidence\tartifact\tscheduled\tstate\tsent_evidence\tescalation\n'
		printf 'P01\t2026-12-15\tx@y\tout/mail.txt:1\tart\t2026-12-18\topen\t-\tuser:2026-12-16:ok\n'
	} > "$TMPD/green.tsv"

	_rc=0
	_out=$(timeout -k 2 30 python3 "$CHECKER" --root "$R" --ledger "$TMPD/red.tsv" --today 2026-12-16 --scan-days 0 2>&1) || _rc=$?
	if [ "$_rc" -eq 1 ] && printf '%s' "$_out" | grep -q '须上报用户裁决是否提前排期'; then
		ok "S1 必红夹具（open+未来+未上报）⇒ rc=1 且点名「须上报用户裁决是否提前排期」"
	else
		bad "S1 必红夹具期望 rc=1 + 点名未上报，现查 rc=$_rc：$(printf '%s' "$_out" | tail -2 | tr '\n' ' ')"
	fi
	_rc=0
	_out=$(timeout -k 2 30 python3 "$CHECKER" --root "$R" --ledger "$TMPD/green.tsv" --today 2026-12-16 --scan-days 0 2>&1) || _rc=$?
	if [ "$_rc" -eq 0 ]; then
		ok "S2 必绿夹具（同件 + 用户已裁 escalation）⇒ rc=0（判据不是恒红）"
	else
		bad "S2 必绿夹具期望 rc=0，现查 rc=$_rc：$(printf '%s' "$_out" | tail -2 | tr '\n' ' ')"
	fi
fi

# ---------------------------------------------------------------- X 反作弊
if [ -f "$CHECKER" ] && [ -f "$TMPD/red.tsv" ]; then
	cp "$CHECKER" "$TMPD/mutant.py"
	_mut=$(timeout -k 2 15 python3 - "$TMPD/mutant.py" <<'PY'
import sys
p = sys.argv[1]
src = open(p, encoding='utf-8').read()
needle = "return ('FAIL', msg)"
if src.count(needle) != 1:
    print('mutation-target-missing %d' % src.count(needle))
    raise SystemExit(1)
open(p, 'w', encoding='utf-8').write(src.replace(needle, "return ('ok', msg)"))
print('mutated')
PY
) || true
	if [ "$_mut" = "mutated" ]; then
		_rc=0
		_out=$(timeout -k 2 30 python3 "$TMPD/mutant.py" --root "$TMPD/root" --ledger "$TMPD/red.tsv" --today 2026-12-16 --scan-days 0 2>&1) || _rc=$?
		if [ "$_rc" -eq 0 ]; then
			ok "X 副本掏空 verdict_fail 后同一必红夹具 rc=0 ⇒ S1 的红来自真判据（scripts/promise-check.py 未被触碰）"
		else
			bad "X 副本掏空后仍 rc=$_rc：S1 的红不来自 verdict_fail（判据/夹具口径不一致）"
		fi
	else
		bad "X 反作弊自检失效：判据变异锚点不见了（现查 $_mut）"
	fi
fi

exit 0
