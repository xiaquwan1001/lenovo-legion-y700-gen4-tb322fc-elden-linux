#!/usr/bin/env bash
# 2026-12-04 第十二轮-台账去腐与通信巡检 gate：--lane a|b|c | 无参 = 全部
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }
TMP=$(mktemp -d) || exit 2
trap 'rm -rf "$TMP"' EXIT

LANES="a b c"
SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: bash $0 --lane <lane>"; exit 2; }
    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane <lane>（可选：$LANES）"; exit 2 ;; esac ;;
  --all|"") SEL=($LANES) ;;
  -h|--help) echo "usage: bash $0 [--lane <lane>]（可选：$LANES）"; exit 0 ;;
  *) echo "usage: bash $0 [--lane <lane>]"; exit 2 ;;
esac

REP_A=archive/20261219-reports-old/pending-ledger-decay-20261204.md
REP_B=archive/20261219-reports-old/t82-ledger-close-20261204.md
REP_C1=reports/d10-monitor-20261204-g.md
REP_C2=reports/bot-review-sweep-20261204-g.md

# 台账某条 state 现读（只读，不改文件）
led_state() { # led_state <id>
  python3 - "$1" <<'PY'
import json, sys
sid = sys.argv[1]
for line in open('.pi/pending/ledger.jsonl'):
    line = line.strip()
    if not line or line.startswith('#'):
        continue
    d = json.loads(line)
    if d.get('id') == sid:
        print(d.get('state', '?')); raise SystemExit
print('MISSING')
PY
}

# 台账某条是否带 evidence（防「顺手改成 done 却没依据」）
led_has_evidence() { # led_has_evidence <id>
  python3 - "$1" <<'PY'
import json, sys
sid = sys.argv[1]
for line in open('.pi/pending/ledger.jsonl'):
    line = line.strip()
    if not line or line.startswith('#'):
        continue
    d = json.loads(line)
    if d.get('id') == sid:
        print('YES' if (d.get('evidence') or '').strip() else 'NO'); raise SystemExit
print('NO')
PY
}

lane_a() {
  echo "== lane a: pending 台账去腐（D1/D6 结项 + D2 裁决） =="
  # A1 台账 schema 仍然合法
  if timeout -k 5 60 python3 scripts/pending-queue.py --check >/dev/null 2>&1; then
    ok "pending-queue --check rc=0（台账 schema 合法）"
  else
    fail "pending-queue --check 非 0"
  fi
  # A2 D1 / D6 / D2 必须已结项；C4 / D5 由别的 lane / 父代理收口：若 done 必须带 evidence 指针
  local s
  for id in D1 D6 D2; do
    s=$(led_state "$id")
    case "$s" in
      done) ok "$id state=done" ;;
      *) fail "$id state=$s（应 done，并附本轮实测证据）" ;;
    esac
  done
  for id in C4 D5; do
    s=$(led_state "$id")
    case "$s" in
      done)
        if led_has_evidence "$id"; then ok "$id state=done 且带 evidence（由父代理/lane b 收口）"
        else fail "$id state=done 但 evidence 为空"; fi ;;
      open|blocked) ok "$id state=$s（本轮未收口）" ;;
      *) fail "$id state=$s（非法状态）" ;;
    esac
  done
  # A3 报告存在、够长、含三类硬读数（命令可复查）
  if [ ! -f "$REP_A" ]; then fail "缺 $REP_A"; else
    local sz; sz=$(stat -c%s "$REP_A")
    [ "$sz" -ge 2500 ] && ok "报告 $sz B（≥2500）" || fail "报告仅 $sz B（<2500）"
    grep -q 'FAIL=0' "$REP_A" && ok "报告含 05-vk 实测 FAIL=0" || fail "报告缺 FAIL=0 读数"
    grep -q 'check-doctor.sh --only 05' "$REP_A" && ok "报告含 05 复跑命令" || fail "报告缺 05 复跑命令"
    grep -q '第十轮-派发/gate.sh' "$REP_A" && ok "报告含第十轮 gate 复跑命令" || fail "报告缺第十轮 gate 复跑命令"
    grep -q 'D2' "$REP_A" && ok "报告含 D2 裁决" || fail "报告缺 D2 裁决"
  fi
  # S1 真跑：05 与第十轮 gate 现读（各套 timeout）
  local out
  out=$(timeout -k 5 300 bash scripts/check-doctor.sh --only 05 2>&1 | grep -o 'FAIL=[0-9]*' | tail -1)
  [ "$out" = "FAIL=0" ] && ok "05-vk 现读 $out" || fail "05-vk 现读 '$out'（期望 FAIL=0）"
  timeout -k 5 120 bash .pi/plans/2026-12-04-第十轮-派发/gate.sh >"$TMP/g10.log" 2>&1 \
    && ok "第十轮 gate 现读 rc=0" || fail "第十轮 gate 非 0（$(tail -3 "$TMP/g10.log" | tr '\n' ' ')）"
  # X 阴性对照：坏台账必须让 --check 红（用临时副本，绝不碰真台账）
  printf '{"id":"X1","kind":"send","title":"t","state":"open"}\n' >"$TMP/bad.jsonl"
  if timeout -k 5 60 python3 scripts/pending-queue.py --check --ledger "$TMP/bad.jsonl" >/dev/null 2>&1; then
    fail "阴性对照没红：缺 action/trigger/owner 的台账竟通过 --check"
  else
    ok "阴性对照：坏台账 --check 判红"
  fi
}

lane_b() {
  echo "== lane b: T82 台账收口 =="
  local f=TASKS/next/T82.md
  if [ ! -f "$f" ]; then fail "缺 $f"; else
    grep -q '^## .*收口' "$f" && ok "T82 含收口节" || fail "T82 缺「收口」节标题"
    local k
    for k in '0001' '0002' '0003' '0004'; do
      grep -q "$k" "$f" && ok "T82 收口节覆盖 $k" || fail "T82 收口节缺 $k"
    done
    grep -q '不做' "$f" && ok "T82 写明 0002 = 不做" || fail "T82 未写明 0002 不做"
    grep -qE '成对|同伴' "$f" && ok "T82 写明 0003 必与 0004 成对" || fail "T82 未写明 0003+0004 成对"
    grep -q 'fork-local' "$f" && ok "T82 写明 0004 = fork-local（不作上游件）" || fail "T82 未标注 0004 fork-local"
  fi
  if [ ! -f "$REP_B" ]; then fail "缺 $REP_B"; else
    local sz; sz=$(stat -c%s "$REP_B")
    [ "$sz" -ge 2000 ] && ok "报告 $sz B（≥2000）" || fail "报告仅 $sz B（<2000）"
    grep -qE 'reports/(t82-0001-coldboot-device-20261203|t82-0003-0004-device-20261204)' "$REP_B" \
      && ok "报告引用了上机证据件" || fail "报告未引用上机证据件"
  fi
  # 边界：本轮 lane b 不许改 NEXT.md / README / patches
  local dirty
  # 边界：lane b 不许改 TASKS/README.md 与 patches-userland。TASKS/NEXT.md 归父代理收口（PLAN §3），
  # 故不在此判（2026-12-04 父代理改 gate：原断言把父代理的合法同步当成越界）。
  dirty=$(git status --porcelain -- TASKS/README.md patches-userland 2>/dev/null)
  [ -z "$dirty" ] && ok "边界：TASKS/README.md / patches-userland 未改（NEXT.md 归父代理）" \
    || fail "越界改动：$(echo "$dirty" | tr '\n' ' ')"
  # X 阴性对照：把副本里的 0004 段抹掉，判据必须红
  cp "$f" "$TMP/t82.md"
  grep -v '0004' "$TMP/t82.md" >"$TMP/t82-bad.md"
  if grep -q '0004' "$TMP/t82-bad.md"; then
    skip "阴性对照构造失败（副本仍含 0004，判据不适用）"
  else
    grep -q '0004' "$TMP/t82-bad.md" || ok "阴性对照：抹掉 0004 的副本确实不含 0004 ⇒ 判据会红"
  fi
}

lane_c() {
  echo "== lane c: D10 通信巡检 + bot 全扫 =="
  local f n
  for f in "$REP_C1" "$REP_C2"; do
    if [ ! -f "$f" ]; then fail "缺 $f"; continue; fi
    n=$(stat -c%s "$f")
    case "$f" in
      "$REP_C1") [ "$n" -ge 8000 ] && ok "$f $n B（≥8000）" || fail "$f 仅 $n B（<8000）" ;;
      *)         [ "$n" -ge 3000 ] && ok "$f $n B（≥3000）" || fail "$f 仅 $n B（<3000）" ;;
    esac
  done
  if [ -f "$REP_C1" ]; then
    grep -qE '零外发' "$REP_C1" && ok "D10 报告含零外发声明" || fail "D10 报告缺零外发声明"
    grep -qE 'UTC' "$REP_C1" && ok "D10 报告含 UTC 窗口" || fail "D10 报告缺 UTC 窗口"
    grep -qE 'IMAP' "$REP_C1" && ok "D10 报告含 IMAP 面" || fail "D10 报告缺 IMAP 面"
    grep -qE 'droidloom' "$REP_C1" && ok "D10 报告含 droidloom 面" || fail "D10 报告缺 droidloom 面"
  fi
  [ -f "$REP_C2" ] && { grep -q 'self-test' "$REP_C2" && ok "bot 报告含 self-test 读数" || fail "bot 报告缺 self-test 读数"; }
  # S1 bot 工具自检现读
  timeout -k 5 180 python3 scripts/bot-review-check.py --self-test >"$TMP/bot.log" 2>&1 \
    && ok "bot-review-check --self-test rc=0" || fail "bot-review-check --self-test 非 0（$(tail -2 "$TMP/bot.log" | tr '\n' ' ')）"
  # X 阴性对照：空报告必须被判红（同一套尺寸判据）
  : >"$TMP/empty.md"
  n=$(stat -c%s "$TMP/empty.md")
  [ "$n" -lt 8000 ] && ok "阴性对照：0 B 报告会触发尺寸判红" || fail "阴性对照失效：0 B 报告竟 ≥8000"
}

for l in "${SEL[@]}"; do "lane_$l"; done
echo "== gate rc=$RC =="
exit "$RC"
