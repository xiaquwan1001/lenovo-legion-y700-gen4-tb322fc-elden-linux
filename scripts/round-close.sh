#!/usr/bin/env bash
# round-close.sh — y700 轮次收口三段文本生成器（B1 落地，2026-12-09）
#
# 干什么：把每轮收口时手写的三段（`TASKS/sessions/<date>-第N轮.md` 头部 / `reports/round-N-summary-*.md`
#         §1 lane 表 / `TASKS/NEXT.md` 的 `📚 第N轮…指针` 块）里**可推导**的字段算出来，打印成可直接贴的
#         三段文本。**只读**：不写 TASKS/、不写 reports/、不跑门；贴不贴、贴哪儿由人决定。
#         每 lane 的一句结论一律 `TODO` 占位（脚本不猜读数）。
#
# 输入（`<round-dir>` = 派单目录，如 `.pi/plans/2026-12-09-第七十轮`）：
#   <round-dir>/        必需  目录名须为 `<YYYY-MM-DD>-第<中文数字>轮[后缀]` ⇒ 轮号/日期/轮名
#   <round-dir>/PLAN.md 必需  首行 `# PLAN: <date> <轮名> — <主题>`（主题）＋ `## 1. lane 表` 的行（lane 方向）
#   TASKS/sessions/<date>-第<N>轮.md   可选  存在则读它的 lane 结论/零实发口径（缺 ⇒ 头部与指针里留 TODO）
#   reports/round-<N>-summary-*.md     可选  一页读数（缺 ⇒ 预期路径 + TODO）
#   <round-dir>/logs/*.log | <round-dir>/gate*.log | $GATE_LOG   可选
#                                      门输出（取末条 `PASS=<n> FAIL=<n> [SKIP=<n>]`；缺 ⇒ gate 计数 TODO）
#   仓根 = round-dir 最近的含 `TASKS/NEXT.md` 的祖先（用于定位 sessions/ 与 reports/）
#
# 输出（stdout）：三段「待贴文本」——① 会话文件头 ② summary §1 lane 表骨架 ③ `📚` 指针块；
#                 默认再加「推导阵」（每个字段的取值来源）。`--dry-run` 只打三段文本。
# 退出码：0 = 三段全字段可推；1 = 缺必需输入（不打印文本，stderr 说缺什么）；
#         2 = 用法错；3 = 可选输入不全 ⇒ 文本照出，缺的字段留 `TODO（取数命令）`，**不编造数字**。
#
# 用法：round-close.sh <round-dir> [--dry-run]
#       round-close.sh --self-test        # 临时夹具三例：正常 / 缺 summary / 缺会话文件
#       round-close.sh --help
set -uo pipefail

PROG=$(basename "$0")
MODE=fragments          # fragments | dry-run
ROUND_DIR=""
SELF_TEST=0

usage_short() {
  printf '用法：%s <round-dir> [--dry-run]\n' "$PROG"
  printf '      %s --self-test | --help\n' "$PROG"
  printf '输入：round-dir 名 `<YYYY-MM-DD>-第<中文数字>轮`＋其 PLAN.md（必需）；TASKS/sessions/<date>-第N轮.md、reports/round-N-summary-*.md、round-dir 的 logs/*.log 或 gate*.log / $GATE_LOG（可选）\n'
  printf '输出：stdout 三段待贴文本（会话文件头 / summary §1 lane 表骨架 / 📚 指针块）＋默认的推导阵；只读，不写 TASKS/ 与 reports/\n'
  printf '退出码：0 全字段可推 / 1 缺必需输入 / 2 用法错 / 3 可选输入不全（文本带 TODO 占位，不编造数字）\n'
}

err() { printf '%s: %s\n' "$PROG" "$*" >&2; }

while [ $# -gt 0 ]; do
  case "$1" in
    --help|-h) usage_short; exit 0 ;;
    --self-test) SELF_TEST=1; shift ;;
    --dry-run) MODE=dry-run; shift ;;
    --) shift; break ;;
    -*) err "未知参数 $1"; usage_short >&2; exit 2 ;;
    *) [ -n "$ROUND_DIR" ] && { err "重复的 round-dir：$1"; exit 2; }; ROUND_DIR=$1; shift ;;
  esac
done
[ "$SELF_TEST" = 1 ] && [ -n "$ROUND_DIR" ] && { err "--self-test 不接受 round-dir"; exit 2; }
[ "$SELF_TEST" = 0 ] && [ -z "$ROUND_DIR" ] && { err "缺 round-dir"; usage_short >&2; exit 2; }

find_repo() {
  local d=$1
  while [ -n "$d" ] && [ "$d" != "/" ]; do
    [ -f "$d/TASKS/NEXT.md" ] && { printf '%s' "$d"; return 0; }
    d=$(dirname "$d")
  done
  return 1
}

cn_digit() {
  case "$1" in
    一) echo 1 ;; 二) echo 2 ;; 三) echo 3 ;; 四) echo 4 ;; 五) echo 5 ;;
    六) echo 6 ;; 七) echo 7 ;; 八) echo 8 ;; 九) echo 9 ;; *) return 1 ;;
  esac
}

# 中文数字 → 阿拉伯（只覆盖 1–99，脚本只支持到 99；不可解析返回 1）
cn2int() {
  local s=$1 left right tens ones
  case "$s" in
    *十*)
      left=${s%%十*}; right=${s#*十}
      if [ -z "$left" ]; then tens=1; else tens=$(cn_digit "$left") || return 1; fi
      if [ -z "$right" ]; then ones=0; else ones=$(cn_digit "$right") || return 1; fi
      printf '%s' $(( tens * 10 + ones ))
      ;;
    *) cn_digit "$s" ;;
  esac
}

MISSING=(); TODO=()

collect() {
  local R=$1
  ROUND_DIR_ABS=$(cd "$R" 2>/dev/null && pwd) || { MISSING+=("round-dir 不存在：$R"); return; }
  R=$ROUND_DIR_ABS

  # ── 目录名：<date>-第<CN>轮[后缀]
  local bn; bn=$(basename "$R")
  DIR_NAME=$bn
  local re='^([0-9]{4}-[0-9]{2}-[0-9]{2})-第([一二三四五六七八九十]+)轮(.*)$'
  if [[ $bn =~ $re ]]; then
    ROUND_DATE=${BASH_REMATCH[1]}
    ROUND_CN=第${BASH_REMATCH[2]}轮
    DIR_SUFFIX=${BASH_REMATCH[3]}
    ROUND_N=$(cn2int "${BASH_REMATCH[2]}" 2>/dev/null)
    [ -z "${ROUND_N:-}" ] && MISSING+=("目录名里的中文轮号解析不了（只支持 1–99）：$bn")
  else
    MISSING+=("目录名不是 `<YYYY-MM-DD>-第<中文数字>轮[后缀]` 形态：$bn")
    return
  fi
  DATE_COMPACT=${ROUND_DATE//-/}

  local f_plan=$R/PLAN.md
  [ -f "$f_plan" ] || { MISSING+=("$f_plan"); return; }
  PLAN_ABS=$f_plan

  # ── PLAN.md 首行主题
  local first; first=$(head -1 "$f_plan")
  ROUND_TOPIC=$(printf '%s' "$first" | sed -E 's/^# *PLAN[:：] *//; s/^[0-9]{4}-[0-9]{2}-[0-9]{2} *//; s/^第[一二三四五六七八九十]+轮 *//; s/^[—-]+ *//')
  [ -n "$ROUND_TOPIC" ] || TODO+=("PLAN.md 首行推不出本轮主题 ⇒ 会话头主题 TODO")

  # ── lane 表（PLAN.md 里 `| **a** | <域> | …`）
  LANES=$(grep -E '^[[:space:]]*\|[[:space:]]*\*\*[a-z]\*\*' "$f_plan" | sed -E 's/^[[:space:]]*\|[[:space:]]*\*\*([a-z])\*\*[[:space:]]*\|[[:space:]]*([^|]*).*/\1\t\2/' | sed -E 's/[[:space:]]+$//')
  if [ -z "$LANES" ]; then
    TODO+=("PLAN.md 未解析出 lane 表（形态 '| **a** | <域> |'）⇒ lane 方向 TODO")
    LANE_N=0
  else
    LANE_N=$(printf '%s\n' "$LANES" | grep -c .)
  fi

  # ── 仓根
  local repo; repo=$(find_repo "$R")
  if [ -n "${repo:-}" ]; then
    REPO_ABS=$repo
    SESSION_REL="TASKS/sessions/${ROUND_DATE}-${ROUND_CN}.md"
    SESSION_ABS="$REPO_ABS/$SESSION_REL"
    [ -f "$SESSION_ABS" ] || TODO+=("会话文件不存在：$SESSION_REL（若本片段即用于新建，属预期）")
    # 一页读数：reports/round-<N>-summary-*.md
    local hit
    hit=$(ls -1 "$REPO_ABS"/reports/round-"$ROUND_N"-summary-*.md 2>/dev/null | head -1)
    if [ -n "${hit:-}" ]; then
      SUMMARY_REL=${hit#"$REPO_ABS"/}
    else
      SUMMARY_REL="reports/round-${ROUND_N}-summary-${DATE_COMPACT}.md"
      TODO+=("一页读数不存在：$SUMMARY_REL（预期路径；缺 ⇒ §1 表只剩骨架）")
    fi
  else
    TODO+=("round-dir 祖先里没有 TASKS/NEXT.md ⇒ 会话路径与一页读数 TODO")
    SESSION_REL="TASKS/sessions/${ROUND_DATE}-${ROUND_CN}.md"
    SUMMARY_REL="reports/round-${ROUND_N}-summary-${DATE_COMPACT}.md"
  fi

  # ── gate 输出：round-dir 的 logs/*.log → gate*.log → $GATE_LOG（后者优先）
  local glog=""
  if [ -n "${GATE_LOG:-}" ]; then
    [ -f "$GATE_LOG" ] && glog=$GATE_LOG || TODO+=("GATE_LOG 指向的文件不存在：$GATE_LOG")
  else
    local cand
    for cand in "$R"/logs/*.log "$R"/gate*.log; do
      [ -f "$cand" ] && glog=$cand
    done
  fi
  if [ -n "$glog" ]; then
    GATE_LOG_ABS=$glog
    local tail_line
    tail_line=$(grep -oE 'PASS=[0-9]+[ ,]+FAIL=[0-9]+([ ,]+SKIP=[0-9]+)?' "$glog" 2>/dev/null | tail -1)
    if [ -n "$tail_line" ]; then
      GATE_PASS=$(printf '%s' "$tail_line" | sed -nE 's/.*PASS=([0-9]+).*/\1/p')
      GATE_FAIL=$(printf '%s' "$tail_line" | sed -nE 's/.*FAIL=([0-9]+).*/\1/p')
      GATE_SKIP=$(printf '%s' "$tail_line" | sed -nE 's/.*SKIP=([0-9]+).*/\1/p')
      [ -z "${GATE_SKIP:-}" ] && TODO+=("gate 输出无 SKIP 字段（$glog）⇒ SKIP 计 TODO")
    else
      TODO+=("gate 输出里没有 `PASS=<n> FAIL=<n>` 末行：$glog ⇒ gate 计数 TODO")
    fi
  else
    TODO+=("无 gate 输出（找过 $R/logs/*.log、$R/gate*.log、\$GATE_LOG）⇒ gate 计数 TODO")
  fi

  # ── 零实发口径：summary → 会话文件 → PLAN 里出现「零实发」
  local f
  for f in "$REPO_ABS/$SUMMARY_REL" "${SESSION_ABS:-}" "$R/PLAN.md"; do
    [ -n "$f" ] && [ -f "$f" ] || continue
    if grep -q '零实发' "$f" 2>/dev/null; then ZERO_SEND=1; ZERO_SRC=${f#"${REPO_ABS:-}"/}; break; fi
  done
  [ -z "${ZERO_SEND:-}" ] && TODO+=("推不出「零实发」口径（summary/会话/PLAN 都无该词）⇒ 外发一句 TODO（取数：\`send-rate --stats --days 3\`）")

  # ── 会话文件里已写好的 lane 结论（有就复用，没有就 TODO）
  if [ -f "${SESSION_ABS:-}" ]; then
    SESSION_LINES=$(grep -c . "$SESSION_ABS" 2>/dev/null || true)
  fi
}

or_todo() { if [ -n "$1" ]; then printf '%s' "$1"; else printf 'TODO（%s）' "$2"; fi; }

lane_rows() {
  [ -z "${LANES:-}" ] && return 0
  local l d
  while IFS=$'\t' read -r l d; do
    [ -z "$l" ] && continue
    printf '| %s | %s | TODO（一句结论 + 读数） | TODO（报告路径 + 原始输出位置） |\n' "$l" "$d"
  done <<< "$LANES"
}

lane_pointer_lines() {
  [ -z "${LANES:-}" ] && { printf '> TODO（每 lane 一句结论 + 报告路径）\n'; return 0; }
  local l d n=0 total
  total=$(printf '%s\n' "$LANES" | grep -c .)
  while IFS=$'\t' read -r l d; do
    [ -z "$l" ] && continue
    n=$((n+1))
    if [ "$n" -lt "$total" ]; then
      printf '> %s（%s）：TODO（一句结论 + 报告路径）·\n' "$l" "$d"
    else
      printf '> %s（%s）：TODO（一句结论 + 报告路径）。\n' "$l" "$d"
    fi
  done <<< "$LANES"
}

render() {
  local zero
  if [ -n "${ZERO_SEND:-}" ]; then zero="，零实发"; else zero="，外发口径 TODO（\`send-rate --stats --days 3\` 现查）"; fi
  local gate
  if [ -n "${GATE_PASS:-}" ]; then
    gate="\`gate.sh --all\` **PASS=${GATE_PASS} FAIL=${GATE_FAIL}$( [ -n "${GATE_SKIP:-}" ] && printf ' SKIP=%s' "$GATE_SKIP" )**（\`${GATE_LOG_ABS:-}\`）"
  else
    gate="\`gate.sh --all\` **PASS=TODO FAIL=TODO SKIP=TODO**（取数：\`bash <round-dir>/gate.sh --all\` 的末行）"
  fi
  local lanecount
  if [ "${LANE_N:-0}" -gt 0 ]; then lanecount="${LANE_N} lane"; else lanecount="TODO lane 条数"; fi

  FRAG_HEAD="# ${ROUND_CN}（${ROUND_DATE}，${lanecount}）— $(or_todo "$ROUND_TOPIC" "本轮主题：填 PLAN.md 首行 \`—\` 后的短语")

> 派单 = \`.pi/plans/${DIR_NAME}/PLAN.md\`；门 = 同目录 \`gate.sh\`；一页读数 = \`${SUMMARY_REL}\`。
> 开工三件事：\`git log -5\` + \`TASKS/README.md\` §0 + ledger 现查；设备 \`scripts/device-ctl who\`；邮件 \`out/mail-${DATE_COMPACT}/gate.sh\`。
> 外发口径：$( [ -n "${ZERO_SEND:-}" ] && printf '本轮**零实发**（`send-rate --stats --days 3` 现查确认）' || printf 'TODO（`send-rate --stats --days 3` 现查后填）' )。"

  FRAG_TABLE="## 1. lane 表

| lane | 方向 | 结论（读数） | 证据 |
|---|---|---|---|
$(lane_rows)
| — | 门 | ${gate#\`gate.sh --all\` } | \`${GATE_LOG_ABS:-TODO（gate 输出路径）}\` |
| — | 外发 | $( [ -n "${ZERO_SEND:-}" ] && printf '**零实发**' || printf 'TODO（`send-rate --stats --days 3`）' ) | \`versions/send-log.tsv\` |

> 填法：每 lane 的「结论（读数）」一句 = 判据名 + 原始读数 + 报告路径；拿不到读数就写 \`SKIP + 断点\`，不留空。"

  FRAG_POINTER="> **📚 ${ROUND_CN}（${ROUND_DATE}，${lanecount}${zero}）指针**（过程 = \`${SESSION_REL}\`，一页读数 = \`${SUMMARY_REL}\`）：
$(lane_pointer_lines)"
}

print_fragments() {
  printf '===== ① TASKS/sessions/%s（会话文件头）=====\n%s\n\n' "${ROUND_DATE}-${ROUND_CN}.md" "$FRAG_HEAD"
  printf '===== ② %s §1（lane 表骨架）=====\n%s\n\n' "${SUMMARY_REL}" "$FRAG_TABLE"
  printf '===== ③ TASKS/NEXT.md §4.0a（📚 指针块）=====\n%s\n' "$FRAG_POINTER"
}

print_inputs() {
  printf '\n===== 推导阵（只读；本脚本不写 TASKS/ 与 reports/）=====\n'
  printf '  round-dir     %s\n' "$ROUND_DIR_ABS"
  printf '  轮名/日期     %s / %s（轮号 %s）\n' "$ROUND_CN" "$ROUND_DATE" "${ROUND_N:-?}"
  printf '  PLAN.md       %s（%s lane）\n' "$PLAN_ABS" "${LANE_N:-0}"
  [ -n "${SESSION_LINES:-}" ] && printf '  会话文件      %s（%s 行）\n' "$SESSION_REL" "$SESSION_LINES" || printf '  会话文件      %s（缺）\n' "$SESSION_REL"
  printf '  一页读数      %s\n' "$SUMMARY_REL"
  printf '  gate 输出     %s\n' "${GATE_LOG_ABS:-（缺）}"
  printf '  零实发        %s\n' "${ZERO_SRC:-（推不出）}"
  printf '\n===== TODO 清单（%d 项；贴之前逐条补数，勿猜）=====\n' "${#TODO[@]}"
  if [ ${#TODO[@]} -eq 0 ]; then printf '  （无）\n'; else printf '  - %s\n' "${TODO[@]}"; fi
}

# ── 自测：临时夹具三例（正常 / 缺 summary / 缺会话文件）──────────────────
self_test() {
  local pass=0 fail=0 tmp
  tmp=$(mktemp -d) || { err "mktemp 失败"; exit 1; }
  trap 'rm -rf "$tmp"' EXIT
  st_ok() { pass=$((pass+1)); printf 'SELFTEST PASS  %s\n' "$1"; }
  st_ko() { fail=$((fail+1)); printf 'SELFTEST FAIL  %s\n' "$1"; }

  # 夹具仓：TASKS/NEXT.md + .pi/plans/<round-dir>/{PLAN.md,logs/gate.log} + sessions + reports
  local repo=$tmp/repo rd=$tmp/repo/.pi/plans/2026-12-09-第七十轮
  mkdir -p "$repo/TASKS/sessions" "$repo/reports" "$rd/logs"
  : > "$repo/TASKS/NEXT.md"
  cat > "$rd/PLAN.md" <<'EOF'
# PLAN: 2026-12-09 第七十轮 — 假轮次主题（自测夹具）

## 1. lane 表

| lane | 域 | 标签 | 允许写 | gate | 依赖 |
|---|---|---|---|---|---|
| **a** | 假 lane a：取证面 | worker | `out/**` | `gate.sh --lane a` | 无 |
| **e** | 假 lane e：通信面 | mail-io | `out/mail/**` | `gate.sh --lane e` | 无 |
EOF
  printf 'PASS a1\nPASS e1\n\n== PASS=38 FAIL=0 SKIP=2 ==\n' > "$rd/logs/gate.log"
  printf '# 第七十轮（2026-12-09，2 lane，零实发）\n\n结论略。\n' > "$repo/TASKS/sessions/2026-12-09-第七十轮.md"
  printf '# 第七十轮一页读数（2026-12-09）\n' > "$repo/reports/round-70-summary-20261209.md"

  local out rc
  # ---- 例①「正常」：三类输入齐 ⇒ rc=0 且三段都带可推导字段 ----
  out=$("$0" "$rd" 2>&1); rc=$?
  [ "$rc" -eq 0 ] && st_ok "例① rc=0（三类输入齐）" || st_ko "例① rc=$rc（应为 0）；输出：$out"
  printf '%s' "$out" | grep -q '^# 第七十轮（2026-12-09，2 lane）— 假轮次主题' && st_ok "例① 会话头含轮名/日期/lane 数/主题" || st_ko "例① 会话头第一行错：$(printf '%s' "$out" | head -1)"
  printf '%s' "$out" | grep -q '一页读数 = `reports/round-70-summary-20261209.md`' && st_ok "例① 会话头含会话路径与一页读数路径" || st_ko "例① 会话头缺读数路径"
  printf '%s' "$out" | grep -q 'PASS=38 FAIL=0 SKIP=2' && st_ok "例① lane 表含 gate 计数（38/0/2）" || st_ko "例① lane 表 gate 计数错"
  printf '%s' "$out" | grep -q '| a | 假 lane a：取证面 |' && printf '%s' "$out" | grep -q '| e | 假 lane e：通信面 |' \
    && st_ok "例① lane 表两行方向来自 PLAN.md" || st_ko "例① lane 表方向错"
  printf '%s' "$out" | grep -q '第七十轮（2026-12-09，2 lane，零实发）指针' && st_ok "例① 指针块含轮名/日期/lane 数/零实发" || st_ko "例① 指针块错"
  printf '%s' "$out" | grep -q '过程 = `TASKS/sessions/2026-12-09-第七十轮.md`' && st_ok "例① 指针块含会话路径" || st_ko "例① 指针块缺会话路径"
  printf '%s' "$out" | grep -q 'TODO（一句结论 + 报告路径）' && st_ok "例① 每 lane 结论留 TODO 占位（不编造）" || st_ko "例① lane 结论没留 TODO"
  out=$("$0" "$rd" --dry-run 2>&1)
  printf '%s' "$out" | grep -q '推导阵' && st_ko "--dry-run 仍打了推导阵" || st_ok "--dry-run 只打三段文本"

  # ---- 例②「缺 summary」：一页读数不在 ⇒ rc=3，预期路径 + TODO ----
  rm -f "$repo/reports/round-70-summary-20261209.md"
  out=$("$0" "$rd" 2>&1); rc=$?
  [ "$rc" -eq 3 ] && st_ok "例② 缺 summary ⇒ rc=3" || st_ko "例② rc=$rc（应为 3）"
  printf '%s' "$out" | grep -q 'reports/round-70-summary-20261209.md（预期路径' && st_ok "例② 报出预期的一页读数路径" || st_ko "例② 未报预期路径：$out"
  printf '%s' "$out" | grep -q '一页读数不存在' && st_ok "例② TODO 清单点名缺 summary" || st_ko "例② TODO 清单没点名缺 summary"
  printf '%s' "$out" | grep -q '^## 1\. lane 表' && st_ok "例② 缺 summary 仍出 §1 骨架（可先看结构）" || st_ko "例② 没出 §1 骨架"
  printf '%s' "$out" | grep -q 'PASS=38 FAIL=0 SKIP=2' && st_ok "例② gate 计数仍来自真实门输出（不因缺 summary 退化）" || st_ko "例② gate 计数退化"

  # ---- 例③「缺会话文件」：rc=3，头部/指针仍给路径，结论全 TODO ----
  rm -f "$repo/TASKS/sessions/2026-12-09-第七十轮.md"
  out=$("$0" "$rd" 2>&1); rc=$?
  [ "$rc" -eq 3 ] && st_ok "例③ 缺会话文件 ⇒ rc=3" || st_ko "例③ rc=$rc（应为 3）"
  printf '%s' "$out" | grep -q '会话文件不存在：TASKS/sessions/2026-12-09-第七十轮.md' && st_ok "例③ TODO 点名缺会话文件（该文件本就是本片段的产物）" || st_ko "例③ 未点名缺会话文件"
  printf '%s' "$out" | grep -q '过程 = `TASKS/sessions/2026-12-09-第七十轮.md`' && st_ok "例③ 指针块仍含会话路径" || st_ko "例③ 指针块丢路径"
  printf '%s' "$out" | grep -q '^# 第七十轮（2026-12-09，2 lane）— 假轮次主题' && st_ok "例③ 会话头仍可推（主题来自 PLAN.md，不靠会话文件）" || st_ko "例③ 会话头退化"

  # ---- 例④「非本轮形态的 round-dir」：必需输入错 ⇒ rc=1 ----
  local bad=$tmp/repo/.pi/plans/round-xx
  mkdir -p "$bad"
  out=$("$0" "$bad" 2>&1); rc=$?
  [ "$rc" -eq 1 ] && st_ok "例④ 目录名不可解析 ⇒ rc=1" || st_ko "例④ rc=$rc（应为 1）"
  printf '%s' "$out" | grep -q '第<中文数字>轮' && st_ok "例④ 说明目录名期望形态" || st_ko "例④ 未说明期望形态：$out"
  printf '%s' "$out" | grep -q '📚' && st_ko "例④ 缺必需输入却打了片段" || st_ok "例④ 缺必需输入时不打片段"

  printf '\nSELFTEST 合计：PASS=%d FAIL=%d\n' "$pass" "$fail"
  [ "$fail" -eq 0 ] || exit 1
  exit 0
}

[ "$SELF_TEST" = 1 ] && self_test

collect "$ROUND_DIR"
if [ ${#MISSING[@]} -gt 0 ]; then
  err "缺必需输入（不打印文本，避免静默输出空）："
  printf '  缺  %s\n' "${MISSING[@]}" >&2
  printf '  round-dir 应有名 `<YYYY-MM-DD>-第<中文数字>轮` 与其 PLAN.md\n' >&2
  exit 1
fi
render
print_fragments
[ "$MODE" = dry-run ] || print_inputs
[ ${#TODO[@]} -eq 0 ] && exit 0
[ "$MODE" != dry-run ] && printf '\n%s: 可选输入不全 %d 项 ⇒ exit 3（TODO 处须补实数；会话文件缺属预期的先建后跑）\n' "$PROG" "${#TODO[@]}" >&2
exit 3
