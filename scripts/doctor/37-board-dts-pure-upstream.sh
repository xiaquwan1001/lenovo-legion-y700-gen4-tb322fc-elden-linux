#!/bin/bash
# 37-board-dts-pure-upstream.sh — §37 纯上游 schema 下的板级 DTS 诊断数门（T82 第一件）。
#
# 立此节的原因（2026-12-01）：archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md §2 量化了
#   「合规 ≠ 完整」—— 日常线 dtbs_check 只报 1 条，是因为树里自带 6 个新 binding + 改过 18 个
#   binding 把 44 条 schema 诊断兜住了；换回上游原样 schema 是 45 条。那组数字当时是手敲脚本得到
#   的，没有门：本地 binding 再放宽一条、或多带一个私有 binding，现有门（gate-upstream-dtbs G4）
#   都不会响。真值实现 = scripts/gate-board-dts-pure-upstream.sh（两个 run：树内原样 vs 纯上游
#   schema），基线账 = versions/dt-pure-upstream-baseline.tsv（一个 tree sha 一行）。
#
# 三态（对应被委托件的退出码，缺一态就等于把未知装成 PASS）：
#   rc=0 → [ok]    数字与基线持平（或首次记账）
#   rc=1 → [FAIL]  run C 相对基线上升 / DTBS 构建或 dt-validate 失败（门红，先修 DT 或 binding）
#   rc=2 → [warn]  SKIP：被检树不存在 / 基线 tag 不在仓库 / 缺工具 —— 判据**未核**，不是绿
#   其余 rc（124 超时 / 崩溃）→ [warn] 判据异常退出，不当成 PASS。
#
# 耗时预算（本条是唯一超过单门 16 s 预算的门，说明为什么这样安排）：
#   全量真跑 = 两个 run（run A 树内原样 + run C 纯上游 schema），冷 obj 实测 **88–91 s**
#   （-j6；schema 生成占大头）。恒跑 1–2 min 会让 full 档从 11–15 s 涨到 ~100 s，并且每次都给
#   调度器两条恒响的墙钟 WARN（「恒响的告警等于没告警」正是 check-doctor 要拆的形态）。
#   ⇒ 本门默认走**账本命中即判绿**：versions/dt-pure-upstream-baseline.tsv 已有当前树 HEAD 的
#   一行（同一 tree_sha + 同一基线 tag）时，数字就是那次真跑的结果，本门 0.02 s 打印出来判绿；
#   没有这一行（树换了 HEAD、基线 tag 变了、或账本被删）才真跑 1–2 min 补齐。两种路径的判据
#   是同一个（run C ↔ 基线），差别只在「这一行是刚刚算的还是账上已有的」。
#   强制真跑（例如怀疑账本是旧的）：FORCE=1 scripts/doctor/37-board-dts-pure-upstream.sh
#   注意：被委托件测的是**树 HEAD**，不是树的脏工作区（它 `worktree add --detach HEAD`），
#   所以未提交的 DTS/binding 改动本门看不见 —— 那类改动的门是 gate-upstream-dtbs.sh。
#
# 只进 ALL 档，不进 FAST：fast 档是「纯文本、总预算 6 s」的入库前档，本门最坏路径分钟级。
. "$(dirname "$0")/_lib.sh"

section '37. 纯上游 schema 下的板级 DTS 诊断数（run A vs run C，基线账 ratchet）'

GATE="$HELPERS/gate-board-dts-pure-upstream.sh"
TREE="$ROOT/build/replay-20261129/pristine-7.3.6"
BOARD_TAG="${GATE_PURE_TAG:-v7.3.6-base}"
LEDGER="$ROOT/versions/dt-pure-upstream-baseline.tsv"
JOBS="${GATE_PURE_DOCTOR_JOBS:-4}"

if [ ! -x "$GATE" ]; then
  bad "scripts/gate-board-dts-pure-upstream.sh 缺失或不可执行（本门的真值实现）→ 恢复它再跑"
  exit 0
fi
if [ ! -d "$TREE" ]; then
  warnf "SKIP：内核树 $TREE 不存在（被检树缺失，判据未核，不是绿）"
  exit 0
fi
if ! git -C "$TREE" rev-parse --verify --quiet "${BOARD_TAG}^{commit}" >/dev/null; then
  warnf "SKIP：基线 tag $BOARD_TAG 不在 $TREE 的仓库里（判据未核，不是绿）"
  exit 0
fi

SHA=$(git -C "$TREE" rev-parse HEAD 2>/dev/null) || SHA=""
[ -n "$SHA" ] || { warnf "SKIP：取不到 $TREE 的 HEAD（判据未核）"; exit 0; }

# 账本查询：同一 (tree_sha, kernel_base_tag) 的行；列 = tree_sha run_a run_c date kernel_base_tag
ROW=""
if [ -f "$LEDGER" ]; then
  ROW=$(awk -F'\t' -v s="$SHA" -v t="$BOARD_TAG" '!/^#/ && NF>=5 && $1==s && $5==t {r=$0} END{if (r!="") print r}' "$LEDGER")
fi

if [ -n "$ROW" ] && [ "${FORCE:-0}" != 1 ]; then
  RUN_A=$(printf '%s' "$ROW" | cut -f2)
  RUN_C=$(printf '%s' "$ROW" | cut -f3)
  WHEN=$(printf '%s' "$ROW" | cut -f4)
  ok "账本命中：树 ${SHA:0:12}（$BOARD_TAG）run A=$RUN_A / run C=$RUN_C，记于 $WHEN —— 数字即那次真跑的结果，本次不重跑（真跑 1–2 min，见本节头；FORCE=1 强制）"
  exit 0
fi

# 不删这份日志：rc=1/异常路径的诊断行要从它抄给别人看，删了等于让人重跑 1–2 min。
OUT=$(mktemp "${TMPDIR:-/tmp}/pure-upstream-gate.XXXXXX") || { warnf "无法建临时文件（判据未核）"; exit 0; }

RC=0
timeout 1200 "$GATE" --tree "$TREE" --jobs "$JOBS" >"$OUT" 2>&1 || RC=$?
A=$(grep -oE '^run A.*诊断 = [0-9]+' "$OUT" | grep -oE '[0-9]+$' || true)
C=$(grep -oE '^run C.*诊断 = [0-9]+' "$OUT" | grep -oE '[0-9]+$' || true)
VERDICT=$(grep -E '^判据: ' "$OUT" | tail -1 || true)

case "$RC" in
  0)
    ok "纯上游 schema 诊断数：run A=${A:-?} / run C=${C:-?}（树 ${SHA:0:12}，$BOARD_TAG）—— ${VERDICT#判据: }"
    ;;
  1)
    bad "纯上游 schema 诊断数门红：run A=${A:-?} / run C=${C:-?}（树 ${SHA:0:12}）—— ${VERDICT#判据: }；日志 ~/elden-cache/trees/gate-pure/logs/run-{a,c}.log"
    grep -E '^arch/[^:]*\.dtb: ' "$OUT" | head -5 | sed 's/^/         /'
    ;;
  2)
    warnf "SKIP：环境不满足（rc=2）⇒ 判据未核，不是绿：$(grep -m1 'ENV-FAIL' "$OUT" | sed 's/^ENV-FAIL: //')"
    ;;
  *)
    warnf "判据异常退出（rc=$RC，124=超时）⇒ 不当成 PASS；完整输出在 $OUT（已保留）"
    ;;
esac
exit 0
