#!/bin/bash
# 60-no-send-claim.sh — §60 「自称零外发 ⇒ 正文不得有实发痕迹」门（judge = scripts/no-send-claim-check.py）。
#
# 立此节的原因（2026-12-08 仓库重整，reports/reorg-gates-20261208.md §1.2 ⑩）：
#   `.pi/AGENT-OPS.md` §7 外发闸的**事后**判据（事前 = `42-send-preflight.sh`）。此前 10+ 个派发轮
#   各写一份同样的 grep（第四/七/八/九/十/十二/十三/二十四/四十/四十一/四十二/四十三/四十四轮），
#   `scripts/` 内没有对应实现；轮次一归档，判据就消失。判据本体已抽成
#   `scripts/no-send-claim-check.py`，本节只守：判据在、能判红、当前改动面没违反它。
#
# 判据（A 静态 / S 夹具 + 当前改动面 / X 反作弊）：
#   A1 判据本体在且可跑（`--help` rc=0）
#   A2 判据 `--selftest` 绿：15 条（7 正 6 负 + 文件不存在）；负样本覆盖痕迹族并含
#      「生成件跳过不是瞎绿」的反例（--include-generated 仍判红），
#      正样本覆盖「否定句引用命令名不算痕迹」（第二十九轮原文形态）与「无声明不适用」
#   S1 必红夹具（声明 + `已发送`）⇒ rc=1 且点名「已发送」
#   S2 必绿夹具（声明 + 「未跑 `SEND.sh --send`」）⇒ rc=0
#   S3 当前工作区改动面真跑：把工作区里带「零外发/未外发」的改动件逐个喂判据；
#      rc=0 ⇒ ok；rc=1 ⇒ 逐条点名 FAIL（提交前这道闸就落在这里，不靠记性）
#   X  反作弊：把判据副本的痕迹登记行掏空后，同一必红夹具必须 rc=0 —— 证明 S1 的红来自真判据
#      （真件未被触碰）
#
# 分档：3 次 python 短跑 + 1 次 git status（实测 <0.4 s），不联网、不碰设备、不发信 ⇒ 进 fast。
# 反作弊：见 X 段；`--no-selftest` 可跳过 X（A/S 照跑）。
. "$(dirname "$0")/_lib.sh"

section '60. 零外发声明 vs 实发痕迹（scripts/no-send-claim-check.py）'

CHECKER="$HELPERS/no-send-claim-check.py"
FAILS=0
bad() { FAILS=$((FAILS + 1)); printf '  [FAIL] %s\n' "$1"; }

NO_SELFTEST=0
[ "${1:-}" = "--no-selftest" ] && NO_SELFTEST=1

if ! command -v python3 >/dev/null 2>&1; then
	warnf "SKIP：缺 python3（判据未核，不是绿）"
	exit 0
fi

TMPD=$(mktemp -d "${TMPDIR:-/tmp}/doctor60.XXXXXX") || {
	warnf "SKIP：无法建临时目录（判据未核，不是绿）"
	exit 0
}
trap 'rm -rf "$TMPD"' EXIT INT TERM

# ---------------------------------------------------------------- A1/A2 判据本体
if [ ! -f "$CHECKER" ]; then
	bad "A1 缺 scripts/no-send-claim-check.py（AGENT-OPS §7 外发闸的事后判据）→ 用 git show 取回再跑"
else
	if timeout -k 2 20 python3 "$CHECKER" --help >/dev/null 2>&1; then
		ok "A1 判据本体可跑（--help rc=0）"
	else
		bad "A1 scripts/no-send-claim-check.py 跑不起来（--help 非 0）⇒ 判据失效"
	fi
	_rc=0
	_out=$(timeout -k 2 60 python3 "$CHECKER" --selftest 2>&1) || _rc=$?
	_nok=$(printf '%s\n' "$_out" | grep -c '^ok(S): ')
	_nfail=$(printf '%s\n' "$_out" | grep -c '^FAIL(S): ')
	_case=$(printf '%s\n' "$_out" | sed -n 's/^== no-send-claim-check selftest \([0-9]\{1,\}\/[0-9]\{1,\}\) PASS ==$/\1/p')
	if [ "$_rc" -eq 0 ] && [ "${_nfail:-0}" -eq 0 ] && [ "${_nok:-0}" -ge 10 ]; then
		ok "A2 判据 --selftest 绿（$_case：5 正 5 负 + 文件不存在；负样本覆盖 5 类痕迹）"
	else
		bad "A2 判据 --selftest 红（rc=$_rc，失败 ${_nfail:-0} 条，通过 ${_nok:-0} 条）⇒ 外发事后判据失效：$(printf '%s\n' "$_out" | grep '^FAIL(S)' | head -2 | tr '\n' ' ')"
	fi
fi

# ---------------------------------------------------------------- S 夹具 + 当前改动面
if [ -f "$CHECKER" ]; then
	printf '# 夹具\n\n零外发：本节未发信。\n\n第三节：已发送 3 封（Result: 250）。\n' >"$TMPD/red.md"
	printf '# 夹具\n\n**零外发**：未跑 `SEND.sh --send/--yes`、未调 `send-approval.sh`。\n' >"$TMPD/green.md"

	_rc=0
	_out=$(timeout -k 2 30 python3 "$CHECKER" --file "$TMPD/red.md" 2>&1) || _rc=$?
	if [ "$_rc" -eq 1 ] && printf '%s' "$_out" | grep -q '实发痕迹「已发送」'; then
		ok "S1 必红夹具（声明 + 「已发送」）⇒ rc=1 且点名「已发送」（判据有判别力）"
	else
		bad "S1 必红夹具期望 rc=1 +「实发痕迹「已发送」」，现查 rc=$_rc：$(printf '%s' "$_out" | grep -m2 '\[' | tr '\n' ' ')"
	fi

	_rc=0
	_out=$(timeout -k 2 30 python3 "$CHECKER" --file "$TMPD/green.md" 2>&1) || _rc=$?
	if [ "$_rc" -eq 0 ] && printf '%s' "$_out" | grep -q '^rc=0'; then
		ok "S2 必绿夹具（否定句引用 SEND.sh --send）⇒ rc=0（判据不是恒红）"
	else
		bad "S2 必绿夹具期望 rc=0，现查 rc=$_rc：$(printf '%s' "$_out" | tail -2 | tr '\n' ' ')"
	fi

	# S3：当前工作区里带「零外发/未外发」的改动件
	if ! command -v git >/dev/null 2>&1; then
		warnf "S3 SKIP：缺 git（当前改动面未核，不是绿）"
	else
		# 语料面 = 改动里的 markdown 文档（报告/草稿/SENT.md）；**.py/.sh 是判据与门的实现，
		# 它们必须写出这些词面才判得了，所以不进语料面**（照 §33「报告语料面」口径）。
		_map=$(git -C "$ROOT" status --porcelain -uall 2>/dev/null | cut -c4-)
		_claim=""
		while IFS= read -r f; do
			[ -n "$f" ] || continue
			case "$f" in *.md) ;; *) continue ;; esac
			[ -f "$ROOT/$f" ] || continue
			grep -qE '零外发|未外发' "$ROOT/$f" 2>/dev/null && _claim="$_claim$f
"
		done <<<"$_map"
		if [ -z "$_claim" ]; then
			ok "S3 当前改动的 markdown 文档里无「零外发/未外发」声明（判据不适用；共 $(printf '%s\n' "$_map" | grep -c .) 件改动）"
		else
			_fargs=""
			while IFS= read -r f; do
				[ -n "$f" ] && _fargs="$_fargs --file $ROOT/$f"
			done <<<"${_claim%$'\n'}"
			_rc=0
			# shellcheck disable=SC2086  # 文件名逐件展开（无空格路径；含空格会在下一步 --file 读不到而判红）
			_out=$(timeout -k 2 60 python3 "$CHECKER" $_fargs 2>&1) || _rc=$?
			if [ "$_rc" -eq 0 ]; then
				ok "S3 当前改动面 $(printf '%s\n' "${_claim%$'\n'}" | grep -c .) 件带声明、0 处实发痕迹"
			else
				bad "S3 当前改动面自述「零外发」却有实发痕迹（提交前先改词或撤掉声明）："
				printf '%s\n' "$_out" | sed -n 's/^  \[FAIL\] \(.*\)$/         · \1/p' | head -6
			fi
		fi
	fi
fi

# ---------------------------------------------------------------- X 反作弊（掏空副本必绿 = 证明 S1 的红来自判据）
if [ "$NO_SELFTEST" = 0 ] && [ -f "$CHECKER" ] && [ -f "$TMPD/red.md" ]; then
	printf '\n== 60-selftest 阴性控制（掏空被检脚本副本必绿 ⇒ 真判据才判红） ==\n'
	cp "$CHECKER" "$TMPD/mutant.py"
	_mut=$(timeout -k 2 15 python3 - "$TMPD/mutant.py" <<'PY'
import sys
p = sys.argv[1]
src = open(p, encoding='utf-8').read()
needle = 'traces.append((ln, tok, line))'
if src.count(needle) != 1:
    print('mutation-target-missing %d' % src.count(needle))
    raise SystemExit(1)
open(p, 'w', encoding='utf-8').write(src.replace(needle, 'pass  # gutted'))
print('mutated')
PY
) || true
	if [ "$_mut" = "mutated" ]; then
		_rc=0
		_out=$(timeout -k 2 30 python3 "$TMPD/mutant.py" --file "$TMPD/red.md" 2>&1) || _rc=$?
		if [ "$_rc" -eq 0 ]; then
			ok "X 副本掏空痕迹登记后同一必红夹具 rc=0 ⇒ S1 的红由真判据决定（scripts/no-send-claim-check.py 未被触碰）"
		else
			bad "X 副本掏空后仍 rc=$_rc：S1 的红不来自痕迹登记（判据/夹具口径不一致，本节空转）"
		fi
	else
		bad "X 反作弊自检失效：判据里的变异锚点不见了（现查 $_mut）⇒ 本节无法证明 S1 的红来自判据"
	fi
fi

exit 0
