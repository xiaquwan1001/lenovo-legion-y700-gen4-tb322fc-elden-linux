#!/usr/bin/env bash
# .pi/plans/2026-12-06-第三十八轮/gate.sh —— 本轮 lane 可执行 gate（L0 写，lane 不许改）
#
# 用法：bash gate.sh DOC|CAL|T110|D10
# 退出码：0 = 全绿；1 = 有 FAIL；2 = 用法/环境错
set -uo pipefail

_selfdir=$(cd "$(dirname "$0")" && pwd)
REPO=$_selfdir
while [ "$REPO" != "/" ] && [ ! -f "$REPO/versions/send-log.tsv" ]; do REPO=$(dirname "$REPO"); done
[ -f "$REPO/versions/send-log.tsv" ] || { echo "gate: 找不到仓库根" >&2; exit 2; }
cd "$REPO" || exit 2

LANE=${1:-}
[ -n "$LANE" ] || { echo "gate: 用法 bash gate.sh DOC|CAL|T110|D10" >&2; exit 2; }

FAILS=0
ok()   { echo "ok:   $*"; }
fail() { echo "FAIL: $*"; FAILS=$((FAILS + 1)); }

# 越界写入检查：只允许「本轮四个 lane 的边界 ∪ L0 产物」出现在 git status 里。
# 说明（2026-12-06 L0 裁定）：四条 lane 共享同一工作树、收尾才统一提交 ⇒ 按 lane 各自比对
# 会把别人的写入误判成自己的越界。此门改为**全局归属门**：只要路径属于本轮任一 lane 就算合法，
# 并打印它属于哪个 lane 供 L0 复核；真正无人认领的写入（scripts/、TASKS/README.md …）才 FAIL。
# 另：git 默认 core.quotePath=true 会把非 ASCII 路径转义成 \302\247，故此处强制 false。
boundary_check() {
  local lane=$1; shift
  local own=("$@")
  local all=("$@" \
    'TASKS/UPSTREAM.md' 'TASKS/sessions/2026-12-06-§7增量叙事下沉.md' 'reports/doc-trim5-20261206.md' \
    'out/mail-20261209/' 'versions/mail-subscriptions.tsv' 'reports/mail-calendar-r38-20261206.md' \
    'out/mail-20261206-droidloom106/' 'reports/droidloom-t110-106-reply-r38-20261206.md' \
    'reports/d10-monitor-r38-20261206.md' 'reports/artifacts/' '.pi/plans/')
  local p bad=0 hit=0 a
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    hit=0
    for a in "${all[@]}"; do
      case "$p" in "$a"*) hit=1 ;; esac
    done
    if [ "$hit" -eq 0 ]; then fail "无人认领的写入：$p"; bad=1; fi
  done < <(GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.quotePath GIT_CONFIG_VALUE_0=false \
             git status --porcelain -uall 2>/dev/null | sed -e 's/^...//' -e 's/^.* -> //')
  local mine=0
  for p in "${own[@]}"; do
    GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.quotePath GIT_CONFIG_VALUE_0=false \
      git status --porcelain -uall 2>/dev/null | sed -e 's/^...//' -e 's/^.* -> //' | grep -qF "${p%\*}" && mine=$((mine + 1))
  done
  [ "$bad" -eq 0 ] && ok "边界：无无人认领的写入（本 lane 命中 $mine 条自有路径）"
}

CHECKS="$_selfdir/checks"
ARCHIVE='TASKS/sessions/2026-12-06-§7增量叙事下沉.md'
BASELINE='.pi/plans/2026-12-06-第三十八轮/baseline/TASKS-UPSTREAM.md'

gate_doc() {
  local live=TASKS/UPSTREAM.md
  [ -f "$BASELINE" ] || { fail "缺基线件 $BASELINE（L0 应已备份）"; return; }
  [ -f "$ARCHIVE" ]  || { fail "缺归档件 $ARCHIVE（只搬不删 ⇒ 必须有归档）"; }
  [ -f reports/doc-trim5-20261206.md ] || fail "缺报告 reports/doc-trim5-20261206.md"

  # --- D1 多重集行保持：基线每一行都能在 (新 §7 ∪ 归档) 里按出现次数找回 ---
  local out rc
  out=$(python3 "$CHECKS/lines_kept.py" "$BASELINE" "$live" "$ARCHIVE" 2>&1); rc=$?
  [ "$rc" -eq 0 ] && ok "D1 $out" || fail "D1 $out"

  # --- D2 体量：§7 ≤ 72 000 B，且归档 ≥ 11 000 B（证明真的搬走了一大块） ---
  local nb ab
  nb=$(wc -c < "$live"); ab=$(wc -c < "$ARCHIVE" 2>/dev/null || echo 0)
  [ "$nb" -le 72000 ] && ok "D2a §7 $nb B ≤ 72000" || fail "D2a §7 $nb B > 72000（精简不够）"
  [ "$ab" -ge 11000 ] && ok "D2b 归档 $ab B ≥ 11000" || fail "D2b 归档 $ab B < 11000（搬得太少/归档没落盘）"

  # --- D3 台账行与缺口行逐字留在 §7（不许把 M 表搬走） ---
  out=$(python3 "$CHECKS/rows_kept.py" "$BASELINE" "$live" 2>&1); rc=$?
  [ "$rc" -eq 0 ] && ok "D3 $out" || fail "D3 $out"

  # --- D4 口径/规则行必须在 §7（这些不是叙事，搬走即事故） ---
  local k
  for k in '投递口径' '归档复核口径' '上游化规则/违例清单' '## 发信频率政策' '## 指针（' \
           'M 系列的当前状态只读上面' 'Mark Brown 对 `widgets` 措辞'; do
    grep -qF "$k" "$live" && ok "D4 保留口径：$k" || fail "D4 口径行被搬走：$k"
  done

  # --- D5 归档文件必须自带来源/基线/回滚（可复查） ---
  local m
  for m in '基线' 'sha256' '回滚' 'TASKS/UPSTREAM.md'; do
    grep -qF "$m" "$ARCHIVE" 2>/dev/null && ok "D5 归档头含：$m" || fail "D5 归档头缺：$m"
  done

  # --- D6 文档门禁 ---
  out=$(timeout -k 10 300 python3 "$HOME/.pi/agent/bin/docs-health" --brief 2>&1); rc=$?
  [ "$rc" -eq 0 ] && ok "D6 docs-health rc=0（$(echo "$out" | tail -1)）" || fail "D6 docs-health rc=$rc：$(echo "$out" | tail -3 | tr '\n' ' ')"
  if [ -f scripts/check-doc-assets.sh ]; then
    out=$(timeout -k 10 300 bash scripts/check-doc-assets.sh 2>&1); rc=$?
    [ "$rc" -eq 0 ] && ok "D7 check-doc-assets rc=0" || fail "D7 check-doc-assets rc=$rc：$(echo "$out" | tail -3 | tr '\n' ' ')"
  else
    ok "D7 check-doc-assets 不存在（SKIP，诚实跳过）"
  fi

  boundary_check DOC TASKS/UPSTREAM.md "$ARCHIVE" reports/doc-trim5-20261206.md .pi/plans/
}

CAL_DIR=out/mail-20261209

gate_cal() {
  local cal=$CAL_DIR/CALENDAR.tsv
  [ -f "$cal" ] || { fail "缺 $cal"; return; }
  grep -qF $'\t' "$cal" || { fail "$cal 不是 TSV"; return; }

  # --- C1 每行文件存在 + 列数 + 日期形态 ---
  local out rc
  out=$(python3 "$CHECKS/cal_tsv.py" "$cal" 2>&1); rc=$?
  [ "$rc" -eq 0 ] && ok "C1 $(echo "$out" | tail -1)" || fail "C1 $out"

  # --- C2 rc 列必须全 0 ---
  local nz
  nz=$(awk -F'\t' '!/^#/ && NF==6 && $6 != 0 {print}' "$cal" | wc -l)
  [ "$nz" -eq 0 ] && ok "C2 rc 列全 0" || fail "C2 有 $nz 行 rc≠0"

  # --- C3 频率键：逐行重跑 send-rate（不信自述），并做同日键不相交判定 ---
  local line p day to cc series r
  while IFS=$'\t' read -r p day to cc series r; do
    case "$p" in ''|'#'*) continue ;; esac
    [ "$(printf '%s' "$p" | cut -c1)" = "#" ] && continue
    out=$(timeout -k 10 300 python3 scripts/send-rate.py --check --to "$to" --cc "$cc" --series "$series" --date "$day" 2>&1); rc=$?
    if [ "$rc" -eq 0 ]; then
      ok "C3 $(basename "$p") @ $day → rc=0"
    else
      fail "C3 $(basename "$p") @ $day → rc=$rc：$(echo "$out" | grep -E '拒发|已用满' | head -2 | tr '\n' ' ')"
    fi
  done < "$cal"

  out=$(python3 "$CHECKS/cal_keys.py" "$cal" 2>&1); rc=$?
  [ "$rc" -eq 0 ] && ok "C4 $(echo "$out" | tail -1)" || fail "C4 $out"

  # --- C5 稿面硬要求：回复型要 In-Reply-To，全部要有 AI 披露 ---
  local f nm=0
  for f in "$CAL_DIR"/ping-*.txt "$CAL_DIR"/subscribe-*.txt; do
    [ -f "$f" ] || continue
    nm=$((nm + 1))
    case "$(basename "$f")" in
      ping-*)
        grep -qE '^In-Reply-To:' "$f" && ok "C5a $(basename "$f") 有 In-Reply-To" || fail "C5a $(basename "$f") 缺 In-Reply-To"
        grep -qiE 'AI|assisted|assistance' "$f" && ok "C5b $(basename "$f") 有 AI 披露" || fail "C5b $(basename "$f") 缺 AI 披露"
        grep -qE '^(Subject|To|Cc):' "$f" && ok "C5c $(basename "$f") 有头部" || fail "C5c $(basename "$f") 缺邮件头"
        ;;
    esac
  done
  [ "$nm" -ge 4 ] && ok "C6 草稿数 $nm ≥ 4" || fail "C6 草稿数 $nm < 4"

  # --- C7 pstore 收件面：必须含 linux-fsdevel、不得含 linux-arm-msm ---
  # 只看邮件头（To:/Cc: 块），不看前置说明段 —— 说明段里会写「删了 linux-arm-msm@」，
  # 用全文 grep 会把「说明删了」误判成「还在 Cc」（2026-12-06 L0 修）。
  local ps=$CAL_DIR/ping-08-pstore-v1-ping2.txt
  if [ -f "$ps" ]; then
    local hdr
    hdr=$(awk '/^To:/{f=1} f&&(/^[A-Za-z-]+:/||/^[ \t]/){print; next} f{exit}' "$ps")
    if [ -z "$hdr" ]; then
      fail "C7 pstore 取不到 To:/Cc: 头块"
    else
      grep -q 'linux-fsdevel@' <<<"$hdr" && ok "C7a pstore 头块已补 linux-fsdevel@" || fail "C7a pstore 头块缺 linux-fsdevel@"
      grep -q 'linux-arm-msm@' <<<"$hdr" && fail "C7b pstore 头块仍 Cc linux-arm-msm@" || ok "C7b pstore 头块已删 linux-arm-msm@"
      grep -qE 'viro|brauner|jack@' <<<"$hdr" && ok "C7c pstore 头块 Cc 了 VFS 维护者" || fail "C7c pstore 头块未 Cc VFS 维护者"
    fi
  else
    fail "C7 缺 $ps"
  fi

  # --- C8 订阅台账：未确认的必须是 unknown，不许自封 confirmed ---
  if grep -qE 'linux-fsdevel' versions/mail-subscriptions.tsv; then
    out=$(grep -E 'linux-fsdevel' versions/mail-subscriptions.tsv | head -1)
    case "$out" in
      *unknown*|*pending*) ok "C8 linux-fsdevel 仍待确认（诚实）" ;;
      *confirmed*) fail "C8 linux-fsdevel 自封 confirmed（须有 Welcome）" ;;
      *) ok "C8 linux-fsdevel 行状态：$(echo "$out" | awk -F'\t' '{print $NF}')" ;;
    esac
  else
    ok "C8 订阅台账未新增 linux-fsdevel 行（SKIP，允许）"
  fi

  boundary_check CAL "$CAL_DIR" versions/mail-subscriptions.tsv reports/mail-calendar-r38-20261206.md .pi/plans/
}

gate_t110() {
  local dir=out/mail-20261206-droidloom106
  [ -f $dir/comment-106.md ] || fail "缺 $dir/comment-106.md"
  [ -f $dir/README.md ]      || fail "缺 $dir/README.md"
  [ -f reports/droidloom-t110-106-reply-r38-20261206.md ] || fail "缺报告 reports/droidloom-t110-106-reply-r38-20261206.md"

  local c=$dir/comment-106.md
  if [ -f "$c" ]; then
    local n
    n=$(wc -c < "$c")
    [ "$n" -ge 600 ] && [ "$n" -le 6000 ] && ok "T1 评论长度 $n B（600–6000）" || fail "T1 评论长度 $n B 越界"
    for k in 'debian' 'arm64' 'droidloom-cell' 'droidloom-base'; do
      grep -qF "$k" "$c" && ok "T2 含要点：$k" || fail "T2 缺要点：$k"
    done
    grep -qiE 'AI|assisted|assistance' "$c" && ok "T3 有 AI 披露" || fail "T3 缺 AI 披露"
    grep -qE '^(file:|`?[A-Za-z0-9_./-]+\.(rs|sh|yml|md|desktop):[0-9]+)' "$c" && ok "T4 有 file:line 证据指针" || fail "T4 缺 file:line 证据指针"
    # 不许出现未验证承诺
    grep -qE '保证|guarantee|一定会' "$c" && fail "T5 出现过度承诺措辞" || ok "T5 无过度承诺措辞"
  fi

  # 现查 #106 仍是 open（只读）
  local out rc
  out=$(timeout -k 10 120 gh api repos/denialwm/droidloom/issues/106 --jq '[.state,.title,(.comments|tostring)]|@tsv' 2>&1); rc=$?
  [ "$rc" -eq 0 ] && grep -q '^open' <<<"$out" && ok "T6 #106 现态 open（$(echo "$out" | cut -f2 | cut -c1-40)）" \
    || fail "T6 #106 现查失败或已非 open：$out"

  boundary_check T110 "$dir" reports/droidloom-t110-106-reply-r38-20261206.md .pi/plans/
}

gate_d10() {
  local f=reports/d10-monitor-r38-20261206.md
  [ -f "$f" ] || { fail "缺 $f"; return; }
  local k n
  for k in '未核' '未投递' '未处理' '球在谁' 'bot-review' 'Mobian' '裁定'; do
    grep -qF "$k" "$f" && ok "D10a 含段落：$k" || fail "D10a 缺段落：$k"
  done
  n=$(wc -l < "$f")
  [ "$n" -ge 20 ] && ok "D10b 报告 $n 行" || fail "D10b 报告仅 $n 行"
  grep -qE 'rc=[0-9]+' "$f" && ok "D10c 记录了 bot-review rc" || fail "D10c 未记录 bot-review 退出码"
  boundary_check D10 "$f" .pi/plans/
}

case "$LANE" in
  DOC)  gate_doc ;;
  CAL)  gate_cal ;;
  T110) gate_t110 ;;
  D10)  gate_d10 ;;
  *)    echo "gate: 未知 lane $LANE" >&2; exit 2 ;;
esac

echo "== gate $LANE: FAIL=$FAILS =="
[ "$FAILS" -eq 0 ] || exit 1
