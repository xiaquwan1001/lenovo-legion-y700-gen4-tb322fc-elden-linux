#!/bin/bash
# 40-style-calibration.sh — §40 上游风格校准门（reviewer 批评 → 本地规则，2026-12-01 新要求之一）。
#
# 立此节的原因（2026-12-02 lane A）：2026-12-01 把「reviewer 批评抽检 → 规则」落成
#   scripts/style-calibration.py（分类器 + 台账 versions/style-calibration.tsv + 报告），
#   判据书 = .pi/skills/upstream-kernel-style/SKILL.md。但它没接进 check-doctor ⇒ 分类正则被
#   静默改坏（改一个词就漏一整类意见）没人发现，而下游 msg-style-check.py 与投递风格就跟着漂。
#
# 接口（★被委托件**没有** `--check`：实际接口 = collect/classify/report + --from-local/--selftest）：
#   本门用 `--selftest`（纯离线、0.02 s）。因此本门判的是**分类器不退化**（13 条 gold + 3 条
#   规则改坏阴性对照），**不判**台账滞后/未消费反馈 —— 那一面没有机器判据，缺口登记在
#   archive/20261219-reports-old/gate-matrix-refresh-20261202.md「未接线项」，这里不假装覆盖。
#   台账列数（7 列：date/source/reviewer/category/my_snippet/rule/status）另做一道结构检查：
#   它被 msg-style-check 与人工抽检共用，畸形行会让下游按空规则走。
#
# 判据：
#   --selftest rc=0 且 13/13 gold ⇒ [ok]；rc≠0 ⇒ [FAIL]（规则被改坏）
#   台账缺/列数不为 7 ⇒ [FAIL]（下游规则的输入坏了）
#
# 反作弊（与 §24 同思路：把规则真改坏一次，门必须响）：
#   在 mktemp 里 copy 被委托件，把两条分类正则分别换成永不匹配的 `__NEVERMATCH__`，
#   各自跑一次 --selftest ⇒ 必须 rc≠0；真件全程只读。若 sed 没改动文件（模式与当前代码不匹配）
#   也算失败 —— 那是「反作弊自己空转」。
#
# 耗时：--selftest 0.02 s ×3 + 台账扫描 ⇒ 实测 ~0.1 s，纳入 fast。
. "$(dirname "$0")/_lib.sh"

section '40. 上游风格校准（分类器 gold/阴性对照 + 台账结构）'

CAL="$HELPERS/style-calibration.py"
LEDGER="$ROOT/versions/style-calibration.tsv"

if [ ! -f "$CAL" ]; then
  bad "scripts/style-calibration.py 缺失（本门的真值实现）→ 恢复它再跑"
  exit 0
fi
if ! command -v python3 >/dev/null 2>&1; then
  warnf "SKIP：环境缺 python3，风格校准判据未核（不是绿）"
  exit 0
fi

# ---- 台账结构（7 列；畸形行直接判红）----
if [ ! -f "$LEDGER" ]; then
  bad "versions/style-calibration.tsv 缺失（校准台账）→ 用 scripts/style-calibration.py collect/report 重建"
else
  BADROWS=$(awk -F'\t' 'NF!=7 {n++} END{print n+0}' "$LEDGER")
  NROWS=$(( $(grep -cve '^#' -e '^$' "$LEDGER") - 1 ))   # 减表头
  if [ "$BADROWS" -ne 0 ]; then
    bad "校准台账有 $BADROWS 行列数 != 7（date/source/reviewer/category/my_snippet/rule/status）：$(awk -F'\t' 'NF!=7 {printf "行%d(%d列) ", NR, NF}' "$LEDGER")"
  else
    ok "校准台账 ${NROWS} 行 / 7 列结构一致"
  fi
fi

# ---- 反作弊：把规则真改坏，门必须响 ----
# 变异用「按 category 名整块替换」而不是写死正则字面量：后者一改代码格式就静默失配（实测
# claim-bogus 的 regex 跨两行，单行 sed 根本改不到）—— 那会让反作弊自己空转。
_sbx=$(mktemp -d "${TMPDIR:-/tmp}/style-cal-sbx.XXXXXX") || { bad "反作弊准备失败：无法建临时目录"; exit 0; }
trap 'rm -rf "$_sbx"' EXIT INT TERM
_mutate() {  # $1=文件, $2=规则名 ⇒ rc=0 已改到，rc=3 category 未命中
  python3 - "$1" "$2" <<'PY'
import re, sys
path, name = sys.argv[1], sys.argv[2]
src = open(path, encoding='utf-8').read()
pat = re.compile(r'\("%s", re\.compile\([\s\S]*?\)\)' % re.escape(name))
src2, n = pat.subn('("%s", re.compile("__NEVERMATCH__"))' % name, src)
if n != 1:
    sys.exit(3)
open(path, 'w', encoding='utf-8').write(src2)
PY
}
_anti() {  # $1=规则名
  cp -f "$CAL" "$_sbx/style-calibration.py"
  if ! _mutate "$_sbx/style-calibration.py" "$1"; then
    bad "反作弊未生效（$1）：副本里找不到该 category 的 re.compile(...) 块（分类表结构变了）⇒ 这门现在证明不了任何事"
    return
  fi
  if cmp -s "$CAL" "$_sbx/style-calibration.py"; then
    bad "反作弊未生效（$1）：副本与真件相同 ⇒ 变异写了但没生效"
    return
  fi
  _rc=0; _out=$(timeout 60 python3 "$_sbx/style-calibration.py" --selftest 2>&1) || _rc=$?
  if [ "$_rc" -ne 0 ]; then
    ok "反作弊通过（$1 规则改成永不匹配 ⇒ --selftest rc=$_rc：$(printf '%s' "$_out" | grep -m1 -E 'SELFTEST FAIL|NOT caught' | cut -c1-110)）"
  else
    bad "反作弊失败（$1 规则改成永不匹配，--selftest 仍 rc=0 ⇒ 阴性对照空转）"
  fi
}
_anti "duplicate-post"
_anti "claim-bogus"
trap - EXIT INT TERM; rm -rf "$_sbx" 2>/dev/null

# ---- 现有分类器实跑 ----
_rc=0; _out=$(timeout 120 python3 "$CAL" --selftest 2>&1) || _rc=$?
GOLD=$(printf '%s\n' "$_out" | sed -n 's/^selftest gold: \([0-9]*\)\/\([0-9]*\) passed$/\1\/\2/p')
NEGS=$(printf '%s\n' "$_out" | grep -c 'caught (rule mutation detectable)' || true)
if [ "$_rc" -eq 0 ]; then
  ok "分类器 gold ${GOLD:-?} 全过；规则改坏阴性对照 ${NEGS:-0} 条均被检出（判据书 .pi/skills/upstream-kernel-style/SKILL.md）"
else
  bad "分类器 --selftest 判红（rc=$_rc，gold ${GOLD:-?}）：$(printf '%s' "$_out" | grep -m1 'SELFTEST FAIL' | cut -c1-160)"
fi
exit 0
