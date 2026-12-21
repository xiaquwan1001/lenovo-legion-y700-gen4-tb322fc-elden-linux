#!/usr/bin/env bash
# 2026-12-07 第四十轮：D10 r40 巡检 + D10 台账轮次读数下沉（由 scripts/round-gate-split.sh --write 拆成 gates/）
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." 2>/dev/null && pwd)   # gate.sh 在 .pi/plans/<slug>/ ⇒ 仓根 = 上三级
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b"

REP_A=reports/d10-monitor-r40-20261207.md
REP_B=reports/doc-trim6-20261207.md
SINK=TASKS/sessions/2026-12-07-D10轮次读数下沉.md
BASE=.pi/plans/2026-12-07-第四十轮/baseline/D10.md
KEEP=.pi/plans/2026-12-07-第四十轮/checks/lines_kept.py

lane_a() {
  echo "== lane a: D10 r40 巡检（只读） =="
  [ -f "$REP_A" ] && ok "A1 报告在盘 $REP_A" || fail "A1 缺报告 $REP_A"
  if [ -f "$REP_A" ]; then
    for k in '2026-12-06T14:52Z' '零外发'; do
      grep -qF -- "$k" "$REP_A" && ok "A2 报告含「$k」" || fail "A2 报告缺「$k」"
    done
    for k in 'INBOX' 'lore' 'GitHub' 'bot-review' '需'; do
      grep -qF -- "$k" "$REP_A" && ok "A3 报告覆盖面关键词「$k」" || fail "A3 报告缺面关键词「$k」"
    done
    grep -qE 'rc=[0-3]' "$REP_A" && ok "A4 报告含 bot-review 退出码读数" || fail "A4 报告缺 bot-review rc 读数"
    grep -qE '未处理' "$REP_A" && ok "A5 报告含未处理计数" || fail "A5 报告缺未处理计数"
    # 零外发自查：不得出现实发动作自述
    if grep -qE 'Result: 250|已发送|已 push|gh issue comment .*--|SEND\.sh --send' "$REP_A"; then
      fail "A6 报告自述外发动作（本轮零外发）"
    else
      ok "A6 报告无外发动作自述"
    fi
  fi
  if grep -q 'd10-monitor-r40-20261207.md' TASKS/dim/D10.md; then
    ok "A7 TASKS/dim/D10.md 已有 r40 行指向本报告"
  else
    fail "A7 TASKS/dim/D10.md 缺 r40 行（或其未指向 $REP_A）"
  fi
}

lane_b() {
  echo "== lane b: D10 台账轮次读数下沉（多重集回找） =="
  local now
  now=$(wc -c <TASKS/dim/D10.md 2>/dev/null || echo 0)
  local base_sz
  base_sz=$(wc -c <"$BASE" 2>/dev/null || echo 0)
  [ -f "$SINK" ] && ok "B1 下沉件在盘 $SINK" || fail "B1 缺下沉件 $SINK"
  if [ -f "$SINK" ]; then
    grep -qE 'sha256|sha256sum' "$SINK" && ok "B2 下沉件写明基线 sha256" || fail "B2 下沉件缺基线 sha256"
    grep -qE '回滚' "$SINK" && ok "B3 下沉件含回滚命令" || fail "B3 下沉件缺回滚命令"
    grep -qE '原文行号|行号' "$SINK" && ok "B4 下沉件含搬走区间行号" || fail "B4 下沉件缺搬走区间"
  fi
  # B5 多重集回找（丢一行必红）
  if python3 "$KEEP" "$BASE" TASKS/dim/D10.md "$SINK" >/tmp/gate40-b-keep.log 2>&1; then
    ok "B5 多重集回找 rc=0（$(head -1 /tmp/gate40-b-keep.log)）"
  else
    fail "B5 多重集回找丢行：$(sed -n 2,4p /tmp/gate40-b-keep.log | tr '\n' ' ')"
  fi
  # B6 下沉收益：新 D10.md < 基线 70%
  local lim=$(( base_sz * 70 / 100 ))
  if [ "$now" -gt 0 ] && [ "$now" -lt "$lim" ]; then
    ok "B6 D10.md 缩小 ${base_sz}→${now} B（阈值 <${lim}）"
  else
    fail "B6 D10.md 无实质缩小（base=${base_sz} now=${now} 阈值<${lim}）"
  fi
  # B7 指针行数 ≥1 且仍保留最后 6 轮（以 12-0 起表行的最末 6 条仍在盘为准）
  if grep -qE '已下沉' TASKS/dim/D10.md; then
    ok "B7 D10.md 留有 ⟪已下沉⟫ 指针行"
  else
    fail "B7 D10.md 无下沉指针行"
  fi
  if [ "$(grep -c '^| ' TASKS/dim/D10.md)" -ge 6 ]; then
    ok "B7b D10.md 仍保留 ≥6 条表行"
  else
    fail "B7b D10.md 表行 <6（最后几轮读数被搬走了？）"
  fi
  # B8 报告在盘
  [ -f "$REP_B" ] && ok "B8 报告在盘 $REP_B" || fail "B8 缺报告 $REP_B"
  # B9 门自身判别力（阴性对照：删一行 ⇒ rc=1）
  local tmpd
  tmpd=$(mktemp -d)
  sed '1d' TASKS/dim/D10.md >"$tmpd/new.md"
  : >"$tmpd/empty.md"
  if python3 "$KEEP" "$BASE" "$tmpd/new.md" "$tmpd/empty.md" >/dev/null 2>&1; then
    fail "B9 阴性对照未红（多重集门无判别力）"
  else
    ok "B9 阴性对照 rc=1（门有判别力）"
  fi
  rm -rf "$tmpd"
}

SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: bash $0 --lane <lane>"; exit 2; }
    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane <lane>（可选：$LANES）"; exit 2 ;; esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane <lane>|--list]（可选：$LANES）"; exit 0 ;;
  *) echo "usage: $0 [--lane <lane>]"; exit 2 ;;
esac
for l in "${SEL[@]}"; do "lane_$l"; done
echo "== gate rc=$RC =="
exit "$RC"
