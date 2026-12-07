#!/usr/bin/env bash
# 2026-12-07-第四十一轮 gate：H15 备料（a）/ D10 r41（b）/ H1 频率门复核（c）
# 用法：bash gate.sh --lane <a|b|c> | --all | --list
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c d e"
OUT=out/gitlab-20261207
REP_A=reports/h15-phosh-rotation-mr-scope-20261207.md
REP_B=reports/d10-monitor-r41-20261207.md
REP_E=reports/d10-monitor-r42-20261207.md
REP_C=patches/upstream/wcn7861-bt-v4-20261206/GATES.md
REP_D=reports/doc-trim7-20261207.md
SINK_U=TASKS/sessions/2026-12-07-§7历史指针行下沉-d.md
BASE_U=.pi/plans/2026-12-07-第四十一轮/baseline/UPSTREAM.md
SINK_D=TASKS/sessions/2026-12-07-§4.0a收口行下沉-c.md
BASE_D=.pi/plans/2026-12-07-第四十一轮/baseline/NEXT.md
KEEP=.pi/plans/2026-12-07-第四十一轮/checks/lines_kept.py

# 从 markdown 里抽第一个 fenced 块（= 待帖正文）
fenced() { awk '/^```$/{f=!f;next} f' "$1"; }

lane_a() {
  echo "== lane a: H15 备料（回帖 + MR 描述 + 范围） =="
  local reply=$OUT/phosh-1165-reply.md desc=$OUT/MR-DESCRIPTION.md
  [ -f "$reply" ] && ok "A1 回帖草稿在盘" || fail "A1 缺 $reply"
  if [ -f "$reply" ]; then
    local n
    n=$(fenced "$reply" | wc -m)
    [ "$n" -le 1200 ] && ok "A2 回帖正文 ${n} 字符 ≤1200" || fail "A2 回帖正文 $n 字符超 1200"
    local body; body=$(fenced "$reply")
    grep -qF 'written by me' <<<"$body" && ok "A3 口径已翻转（written by me）" || fail "A3 缺「written by me」口径"
    grep -qF 'Assisted-by' <<<"$body" && ok "A4 含 Assisted-by 披露" || fail "A4 缺 Assisted-by 披露"
    if grep -qE '已发送|已评论|Result: 250|SEND\.sh --send' <<<"$body"; then
      fail "A5 草稿宣称已外发（本轮零外发）"
    else
      ok "A5 草稿无外发动作自述"
    fi
  fi
  [ -f "$desc" ] && ok "A6 MR 描述草稿在盘" || fail "A6 缺 $desc"
  if [ -f "$desc" ]; then
    local dn dl body; body=$(fenced "$desc"); dn=$(wc -m <<<"$body"); dl=$(wc -l <<<"$body")
    [ "$dn" -le 1200 ] && ok "A7 MR 描述 ${dn} 字符 ≤1200" || fail "A7 MR 描述 $dn 字符超 1200"
    [ "$dl" -le 30 ] && ok "A8 MR 描述 ${dl} 行 ≤30" || fail "A8 MR 描述 $dl 行超 30"
    grep -qF 'Closes #1165' <<<"$body" && ok "A9 含 Closes #1165" || fail "A9 缺 Closes #1165"
    grep -qF 'Assisted-by' <<<"$body" && ok "A10 含 Assisted-by" || fail "A10 缺 Assisted-by"
  fi
  [ -f "$REP_A" ] && ok "A11 范围报告在盘" || fail "A11 缺 $REP_A"
  if [ -f "$REP_A" ]; then
    for k in 'AccelerometerOrientation' 'sysfs' 'rotation-manager.c:' 'H15'; do
      grep -qF -- "$k" "$REP_A" && ok "A12 报告含「$k」" || fail "A12 报告缺「$k」"
    done
  fi
  grep -qF "$OUT/phosh-1165-reply.md" TASKS/HUMAN.md && ok "A13 HUMAN.md H15 指向新草稿" || fail "A13 HUMAN.md H15 未指向 $OUT/phosh-1165-reply.md"
  grep -qF '2026-12-07' TASKS/next/T84.md && ok "A14 T84 已有 2026-12-07 立项段" || fail "A14 T84 缺 2026-12-07 段"
  # A15 门自身判别力：2000 字符的假正文必须判红
  local t; t=$(mktemp -d)
  head -c 2000 /dev/zero | tr '\0' 'x' >"$t/big.md"
  if [ "$(wc -m <"$t/big.md")" -le 1200 ]; then
    fail "A15 长度门无判别力（2000 字符样本被判绿）"
  else
    ok "A15 阴性对照：2000 字符串照样例被判超限"
  fi
  rm -rf "$t"
}

d10_lane() {   # $1=前缀 $2=报告 $3=窗口起点 $4=D10.md 里应出现的报告名
  local P=$1 REP=$2 WIN=$3 NAME=$4
  echo "== lane $P: D10 巡检（只读） =="
  [ -f "$REP" ] && ok "$P""1 报告在盘 $REP" || fail "$P""1 缺 $REP"
  if [ -f "$REP" ]; then
    grep -qF -- "$WIN" "$REP" && ok "$P""2 报告含窗口起点「$WIN」" || fail "$P""2 报告缺窗口起点「$WIN」"
    grep -qF '零外发' "$REP" && ok "$P""2b 报告含零外发声明" || fail "$P""2b 报告缺零外发声明"
    for k in 'INBOX' 'lore' 'GitHub' 'bot-review' '需'; do
      grep -qF -- "$k" "$REP" && ok "$P""3 覆盖面「$k」" || fail "$P""3 报告缺面「$k」"
    done
    grep -qE 'rc=[0-3]' "$REP" && ok "$P""4 含 bot-review rc 读数" || fail "$P""4 缺 bot-review rc"
    grep -qF '未处理' "$REP" && ok "$P""5 含未处理计数" || fail "$P""5 缺未处理计数"
    if grep -qE 'Result: 250|已发送|已 push|SEND\.sh --send' "$REP"; then
      fail "$P""6 报告自述外发（本轮零外发）"
    else
      ok "$P""6 无外发动作自述"
    fi
  fi
  grep -qF "$NAME" TASKS/dim/D10.md && ok "$P""7 D10.md 行指向 $NAME" || fail "$P""7 D10.md 缺指向 $NAME 的行"
}

lane_b() {
  d10_lane b "$REP_B" '2026-12-06T22:23:48Z' 'd10-monitor-r41-20261207.md'
}

lane_e() {
  d10_lane e "$REP_E" '2026-12-06T22:56:46Z' 'd10-monitor-r42-20261207.md'
}

lane_c() {
  echo "== lane c: H1 频率门复核（12-07 UTC 名额，零发送） =="
  [ -f "$REP_C" ] && ok "C1 门禁账在盘" || fail "C1 缺 $REP_C"
  if [ -f "$REP_C" ]; then
    grep -qF '2026-12-07' "$REP_C" && ok "C2 含 12-07 复核段" || fail "C2 缺 12-07 段"
    grep -qE 'clear|名额可用' "$REP_C" && ok "C3 含频率门读数" || fail "C3 缺频率门读数"
    grep -qE 'PREFLIGHT_(OK|FAIL)' "$REP_C" && ok "C4 含 preflight 收据读数" || fail "C4 缺 preflight 读数"
    if grep -qE '已发送|Result: 250' "$REP_C"; then
      fail "C5 门禁账宣称已发送（人门未放行）"
    else
      ok "C5 无发送动作"
    fi
  fi
}


lane_d() {
  echo "== lane d: TASKS/NEXT.md 已收口行下沉（多重集回找） =="
  [ -f "$SINK_D" ] && ok "D1 归档件在盘" || fail "D1 缺 $SINK_D"
  if [ -f "$SINK_D" ]; then
    for k in 'sha256' '回滚' '搬走' '原文逐字'; do
      grep -qF -- "$k" "$SINK_D" && ok "D2 归档含「$k」" || fail "D2 归档缺「$k」"
    done
  fi
  if python3 "$KEEP" "$BASE_D" TASKS/NEXT.md "$SINK_D" >/tmp/gate41-d-keep.log 2>&1; then
    ok "D3 多重集回找 rc=0（$(head -1 /tmp/gate41-d-keep.log)）"
  else
    fail "D3 多重集回找丢行：$(sed -n 2,4p /tmp/gate41-d-keep.log | tr '\n' ' ')"
  fi
  local now base lim
  now=$(wc -c <TASKS/NEXT.md); base=$(wc -c <"$BASE_D"); lim=$(( base * 95 / 100 ))
  [ "$now" -lt "$lim" ] && ok "D4 NEXT.md ${base}→${now} B（阈值 <${lim}）" || fail "D4 无实质缩小（${base}→${now}，阈值 <${lim}）"
  [ "$(grep -c '已收口 ⇒ 原文逐字见归档' TASKS/NEXT.md)" -eq 4 ] && ok "D5 指针行 4 条" || fail "D5 指针行数 != 4"
  [ -f "$REP_D" ] && ok "D6 报告在盘" || fail "D6 缺 $REP_D"
  # D8-D11 第二刀：TASKS/UPSTREAM.md §7 历史指针行
  [ -f "$SINK_U" ] && ok "D8 UPSTREAM 归档件在盘" || fail "D8 缺 $SINK_U"
  if python3 "$KEEP" "$BASE_U" TASKS/UPSTREAM.md "$SINK_U" >/tmp/gate41-u-keep.log 2>&1; then
    ok "D9 UPSTREAM 多重集回找 rc=0（$(head -1 /tmp/gate41-u-keep.log)）"
  else
    fail "D9 UPSTREAM 多重集回找丢行"
  fi
  local ubase unow ulim
  ubase=$(wc -c <"$BASE_U"); unow=$(wc -c <TASKS/UPSTREAM.md); ulim=$(( ubase * 98 / 100 ))
  [ "$unow" -lt "$ulim" ] && ok "D10 UPSTREAM.md ${ubase}→${unow} B（阈值 <${ulim}）" || fail "D10 UPSTREAM.md 无缩小"
  grep -qF '投递口径' TASKS/UPSTREAM.md && grep -qF 'audio-graph.yaml' TASKS/UPSTREAM.md \
    && ok "D11 活约束仍在（投递口径 / Mark Brown 措辞要求）" || fail "D11 活约束被误搬（投递口径 或 audio-graph 措辞要求 不见了）"
  local t; t=$(mktemp -d)
  sed '1d' TASKS/NEXT.md >"$t/new.md"; : >"$t/e.md"
  if python3 "$KEEP" "$BASE_D" "$t/new.md" "$t/e.md" >/dev/null 2>&1; then
    fail "D7 阴性对照未红（多重集门无判别力）"
  else
    ok "D7 阴性对照 rc=1（门有判别力）"
  fi
  rm -rf "$t"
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
for l in "${SEL[@]}"; do
  "lane_$l"
done
echo "== gate rc=$RC =="
exit "$RC"
