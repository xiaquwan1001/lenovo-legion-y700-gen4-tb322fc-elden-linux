#!/bin/bash
# 59-mail-ledger.sh — §59 台账阈值表门（versions/mail-ledger-thresholds.tsv ↔ scripts/mail-ledger-check.py）。
#
# 立此节的原因（2026-12-08 仓库重整，reports/reorg-gates-20261208.md §1.2 ⑧）：
#   「bot-review 未核 N / 未投递 M 读数必须达到某轮阈值」这条判据，此前被第三十七 / 第三十九 /
#   第二十九轮三份 gate 各硬编码一遍（未核 ≤13 / 未投递 ≥17、未核 0 / 未投递 24、已修系列 ≥3）。
#   轮次一归档（archive/2026-12-plans-rounds/、.pi/plans/）阈值就没地方查了。判据本体已抽成
#   `scripts/mail-ledger-check.py`（阈值落 `versions/mail-ledger-thresholds.tsv`），本节只守两件事：
#   ① 表与判据还在、还没空转（结构 + 自检）；② 判据真能判红（必红/必绿夹具 + 副本掏空的反作弊）。
#
# 判据（A 静态 / S 真跑夹具 / X 反作弊）：
#   A1 表在、表头逐字 `scope<TAB>metric<TAB>op<TAB>limit<TAB>evidence`、数据行 ≥6、scope ≥3 类
#      （第三十七 / 第三十九 / 第二十九 = 三处读数；每行 5 列且非空）
#   A2 判据本体在且可跑（`--help` rc=0）
#   A3 判据 `--selftest` 绿：18 条（正①..⑦ + 负①..④ + 表坏 ×5 + 用法错 ×2）
#   S1 必红夹具（r39 未核 7 > 0，其余达标）在**真表**上 --scope r39 ⇒ rc=1 且点名「未核」
#   S2 必绿夹具（r39 未核 0 / 未投递 24 / rc=0）⇒ rc=0
#   X  反作弊：把判据副本的违约判定掏空（`'violation' if bad else 'ok'` → `'ok'`）后，
#      同一必红夹具必须 rc=0 —— 证明 S1 的红来自真判据，不是夹具或环境噪声（真件未被触碰）
#
# 为什么本节不复跑三处历史报告：轮次报告是**一次性证据**，搬进 archive 或改路径都会让常驻门变红
# （§55 的「表 vs 工作区」口径同理：门只守真值与判据，历史读数由报告与 gate.sh 各自留证）。
# 分档：3 次 python 短跑（实测 <0.4 s），不联网、不碰设备 ⇒ 进 fast 档。
# 反作弊：见 X 段；`--no-selftest` 可跳过 X（A/S 照跑）。
. "$(dirname "$0")/_lib.sh"

section '59. 台账阈值表（versions/mail-ledger-thresholds.tsv ↔ mail-ledger-check.py）'

TSV="$ROOT/versions/mail-ledger-thresholds.tsv"
CHECKER="$HELPERS/mail-ledger-check.py"
TAB=$'\t'
FAILS=0
bad() { FAILS=$((FAILS + 1)); printf '  [FAIL] %s\n' "$1"; }

NO_SELFTEST=0
[ "${1:-}" = "--no-selftest" ] && NO_SELFTEST=1

if ! command -v python3 >/dev/null 2>&1; then
	warnf "SKIP：缺 python3（判据未核，不是绿）"
	exit 0
fi

TMPD=$(mktemp -d "${TMPDIR:-/tmp}/doctor59.XXXXXX") || {
	warnf "SKIP：无法建临时目录（判据未核，不是绿）"
	exit 0
}
trap 'rm -rf "$TMPD"' EXIT INT TERM

# ---------------------------------------------------------------- A1 表结构
if [ ! -f "$TSV" ]; then
	bad "A1 缺 versions/mail-ledger-thresholds.tsv（阈值表的唯一真值）→ 用 git show 取回再跑"
else
	_hdr=$(awk '/^#/ || /^[[:space:]]*$/ {next} {print; exit}' "$TSV")
	if [ "$_hdr" = "scope${TAB}metric${TAB}op${TAB}limit${TAB}evidence" ]; then
		ok "A1 阈值表在，表头逐字 scope/metric/op/limit/evidence"
	else
		bad "A1 表头不符（期望 scope<TAB>metric<TAB>op<TAB>limit<TAB>evidence，现查「$(printf '%s' "$_hdr" | tr '\t' '/')」）"
	fi
	_stats=$(awk -F'\t' '
		/^#/ || /^[[:space:]]*$/ {next}
		{n++; if (n==1) next
		 if (NF!=5) next_cols=next_cols " " NR
		 for (i=1; i<=5; i++) if ($i=="" ) empty=empty " " NR
		 scopes[$1]=1}
		END {printf "%d|%d|%s|%s\n", n-1, length(scopes), (next_cols==""?"-":substr(next_cols,2)), (empty==""?"-":substr(empty,2))}' "$TSV")
	IFS='|' read -r _rows _scopes _badcols _empties <<<"$_stats"
	if [ "${_badcols}" = "-" ] && [ "${_empties}" = "-" ]; then
		ok "A1 每行 5 列且非空（$_rows 行数据，$_scopes 类 scope）"
	else
		bad "A1 表结构坏：列数≠5 的行 ${_badcols}；有空列的行 ${_empties}（evidence 空 = 阈值没出处）"
	fi
	if [ "${_rows:-0}" -ge 6 ] && [ "${_scopes:-0}" -ge 3 ]; then
		ok "A1 读数覆盖面够（$_rows ≥6 行 / $_scopes ≥3 类 scope：第三十七、三十九、二十九）"
	else
		bad "A1 读数覆盖面不足（现查 $_rows 行 / $_scopes 类 scope；期望 ≥6 行、≥3 类）"
	fi
fi

# ---------------------------------------------------------------- A2/A3 判据本体
if [ ! -f "$CHECKER" ]; then
	bad "A2 缺 scripts/mail-ledger-check.py（判据本体）→ 本节退回「只有一张表、没有判据」"
else
	if timeout -k 2 20 python3 "$CHECKER" --help >/dev/null 2>&1; then
		ok "A2 判据本体可跑（--help rc=0）"
	else
		bad "A2 scripts/mail-ledger-check.py 跑不起来（--help 非 0）⇒ 判据失效"
	fi
	_rc=0
	_out=$(timeout -k 2 60 python3 "$CHECKER" --selftest 2>&1) || _rc=$?
	_nok=$(printf '%s\n' "$_out" | grep -c '^ok(S): ')
	_nfail=$(printf '%s\n' "$_out" | grep -c '^FAIL(S): ')
	_case=$(printf '%s\n' "$_out" | sed -n 's/^== mail-ledger-check selftest \([0-9]\{1,\}\/[0-9]\{1,\}\) PASS ==$/\1/p')
	if [ "$_rc" -eq 0 ] && [ "${_nfail:-0}" -eq 0 ] && [ "${_nok:-0}" -ge 6 ]; then
		ok "A3 判据 --selftest 绿（$_case：正/负夹具 + 表坏 5 类 + 用法错 2 类）"
	else
		bad "A3 判据 --selftest 红（rc=$_rc，失败 ${_nfail:-0} 条，通过 ${_nok:-0} 条）⇒ 阈值判据本身失效：$(printf '%s\n' "$_out" | grep '^FAIL(S)' | head -2 | tr '\n' ' ')"
	fi
fi

# ---------------------------------------------------------------- S 夹具真跑（真表 + CLI）
if [ -f "$TSV" ] && [ -f "$CHECKER" ]; then
	printf '未核 7，未投递 24；rc=0；已修系列 9 个\n' >"$TMPD/red.md"
	printf '未核 0，未投递 24；rc=0；已修系列 9 个\n' >"$TMPD/green.md"

	_rc=0
	_out=$(timeout -k 2 30 python3 "$CHECKER" --tsv "$TSV" --report "$TMPD/red.md" --scope r39 2>&1) || _rc=$?
	if [ "$_rc" -eq 1 ] && printf '%s' "$_out" | grep -q '\[FAIL\] r39 未核 le 0'; then
		ok "S1 必红夹具（r39 未核 7）⇒ rc=1 且点名「r39 未核 le 0」（判据有判别力）"
	else
		bad "S1 必红夹具期望 rc=1 +「[FAIL] r39 未核 le 0」，现查 rc=$_rc：$(printf '%s' "$_out" | grep -m2 '\[' | tr '\n' ' ')"
	fi

	_rc=0
	_out=$(timeout -k 2 30 python3 "$CHECKER" --tsv "$TSV" --report "$TMPD/green.md" --scope r39 2>&1) || _rc=$?
	if [ "$_rc" -eq 0 ] && printf '%s' "$_out" | grep -q '^rc=0'; then
		ok "S2 必绿夹具（r39 未核 0 / 未投递 24 / rc=0）⇒ rc=0（判据不是恒红）"
	else
		bad "S2 必绿夹具期望 rc=0，现查 rc=$_rc：$(printf '%s' "$_out" | tail -2 | tr '\n' ' ')"
	fi
fi

# ---------------------------------------------------------------- X 反作弊（掏空副本必绿 = 证明 S1 的红来自判据）
if [ "$NO_SELFTEST" = 0 ] && [ -f "$CHECKER" ] && [ -f "$TMPD/red.md" ]; then
	printf '\n== 59-selftest 阴性控制（掏空被检脚本副本必绿 ⇒ 真判据才判红） ==\n'
	cp "$CHECKER" "$TMPD/mutant.py"
	_mut=$(timeout -k 2 15 python3 - "$TMPD/mutant.py" <<'PY'
import sys
p = sys.argv[1]
src = open(p, encoding='utf-8').read()
needle = "'violation' if bad else 'ok'"
if src.count(needle) != 1:
    print('mutation-target-missing %d' % src.count(needle))
    raise SystemExit(1)
open(p, 'w', encoding='utf-8').write(src.replace(needle, "'ok'"))
print('mutated')
PY
) || true
	if [ "$_mut" = "mutated" ]; then
		_rc=0
		_out=$(timeout -k 2 30 python3 "$TMPD/mutant.py" --tsv "$TSV" --report "$TMPD/red.md" --scope r39 2>&1) || _rc=$?
		if [ "$_rc" -eq 0 ]; then
			ok "X 副本掏空违约判定后同一必红夹具 rc=0 ⇒ S1 的红由真判据决定（scripts/mail-ledger-check.py 未被触碰）"
		else
			bad "X 副本掏空后仍 rc=$_rc：S1 的红不来自违约判定（判据/夹具口径不一致，本节空转）：$(printf '%s' "$_out" | tail -2 | tr '\n' ' ')"
		fi
	else
		bad "X 反作弊自检失效：判据里的变异锚点不见了（现查 $_mut）⇒ 本节无法证明 S1 的红来自判据"
	fi
fi

exit 0
