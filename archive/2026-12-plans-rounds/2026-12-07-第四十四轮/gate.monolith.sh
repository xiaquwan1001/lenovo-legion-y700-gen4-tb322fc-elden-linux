#!/bin/bash
# 第四十四轮 lane gate（2026-12-07）：a = device-ctl a11y-click（extents→tap）+ 上机正负控；
# b = D10 r45 巡检；c = 本轮门禁拆分形态（薄调度器 + gates/ + 单体对照）。
# 用法：gate.sh --lane a|b|c | --all | --list
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
REPORT_A=reports/a11y-click-r44-20261207.md
REPORT_B=reports/d10-monitor-r45-20261207.md
RC=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; RC=1; }

lane_a() {
  say "lane a: device-ctl a11y-click（extents→tap）"
  bash -n scripts/device-ctl && ok "A1 device-ctl 语法 rc=0" || bad "A1 device-ctl 语法错"
  if bash scripts/device-ctl --help 2>&1 | grep -q 'a11y-click'; then
    ok "A2 --help 有 a11y-click"
  else
    bad "A2 --help 缺 a11y-click"
  fi
  local st=/tmp/gate44-a-selftest.log
  if bash scripts/device-ctl --selftest >"$st" 2>&1; then
    ok "A3 --selftest rc=0（$(tail -1 "$st")）"
  else
    bad "A3 --selftest rc≠0（见 $st）"
    tail -8 "$st" | sed 's/^/       /'
  fi
  if grep -q 'FAIL' "$st"; then
    bad "A3b --selftest 有 FAIL 行"
    grep 'FAIL' "$st" | head -5 | sed 's/^/       /'
  else
    ok "A3b --selftest 无 FAIL 行"
  fi
  local n
  n=$(grep -c '^\[selftest\] a11y-click.*PASS' "$st")
  if [ "${n:-0}" -ge 5 ]; then
    ok "A4 a11y-click 自检用例 ${n} 条 PASS（≥5）"
  else
    bad "A4 a11y-click 自检用例 ${n:-0} 条（应 ≥5）"
  fi
  # 判据自证：把 a11y-click 的 rc 透传拆掉（`|| return "$prc"` → 什么都不做）⇒ 自检必须变红，
  # 否则「rc 5/7 不被吞成 0」这条判据没有判别力。
  # 变异副本放在 scripts/ 同目录（ROOT 才算得对；放 /tmp 会让 ROOT 下找不到 atspi-probe.sh ⇒ 一片假红）
  local mut=scripts/.gate44-mutant-device-ctl
  rm -f "$mut"
  sed 's/\[ "\$prc" = 0 \] || return "\$prc"/[ "$prc" = 0 ] || true/' scripts/device-ctl >"$mut"
  if [ "$(grep -c '\[ "\$prc" = 0 \] || true' "$mut")" = 1 ]; then
    if DEVICE_CTL_OUT=/tmp/gate44-mut-out bash "$mut" --selftest >/tmp/gate44-mut.log 2>&1; then
      bad "A5 变异副本（rc 透传被拆）仍全绿 ⇒ 自检无判别力"
    else
      ok "A5 阴性控制：rc 透传变异副本自检变红（$(grep -c 'FAIL' /tmp/gate44-mut.log) 条 FAIL）"
    fi
  else
    bad "A5 变异注入失败（scripts/device-ctl 里没有 rc 透传行）"
  fi
  rm -f "$mut"
  if [ -s "$REPORT_A" ]; then
    ok "A6 报告在盘 $REPORT_A"
    local pat
    for pat in 正控 负控 'rc='; do
      grep -q -- "$pat" "$REPORT_A" && ok "A6 报告含 '$pat'" || bad "A6 报告缺 '$pat'"
    done
  else
    bad "A6 缺报告 $REPORT_A"
  fi
  grep -q -- 'a11y-click' TASKS/next/T80.md && ok "A7 T80.md 记入 a11y-click" || bad "A7 T80.md 未记 a11y-click"
  grep -q -- 'a11y-click-r44-20261207.md' TASKS/next/T80.md \
    && ok "A7 T80.md 指向本轮报告" || bad "A7 T80.md 缺报告指针"
}

lane_b() {
  say "lane b: D10 r45"
  if [ -s "$REPORT_B" ]; then
    ok "B1 报告在盘 $REPORT_B"
    grep -q '2026-12-07T01:12:48Z' "$REPORT_B" && ok "B2 窗口起点在报告里" || bad "B2 报告缺窗口起点"
    grep -q 'rc=0' "$REPORT_B" && ok "B3 bot-review rc=0 在报告里" || bad "B3 报告缺 bot-review rc=0"
    grep -q '零外发' "$REPORT_B" && ok "B4 零外发自查行在报告里" || bad "B4 报告缺零外发自查行"
  else
    bad "B1 缺报告 $REPORT_B"
  fi
  grep -q 'd10-monitor-r45-20261207.md' TASKS/dim/D10.md \
    && ok "B5 D10.md 表行指向 r45" || bad "B5 D10.md 缺 r45 指针行"
  if python3 scripts/reports-orphan-check.py --check >/tmp/gate44-b-orphan.log 2>&1; then
    ok "B6 reports 孤儿 0"
  else
    bad "B6 reports 孤儿门 rc=1（见 /tmp/gate44-b-orphan.log）"
  fi
}

lane_c() {
  say "lane c: 本轮门禁拆分形态"
  # 单体与拆分后两种调用点都要能定位轮次目录：gate.sh 在轮次目录，gates/<lane>.sh 在下一层
  local self
  self=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)
  [ -f "$self/gate.monolith.sh" ] || self=$(cd "$self/.." && pwd)
  [ -f "$self/gate.monolith.sh" ] || bad "C1 缺 gate.monolith.sh（未拆分或原件丢了）"
  [ -d "$self/gates" ] && ok "C1 gates/ 在盘" || bad "C1 缺 gates/ 目录"
  if bash scripts/round-gate-split.sh --check "$self" >/tmp/gate44-c-check.log 2>&1; then
    ok "C2 round-gate-split --check rc=0（$(tail -1 /tmp/gate44-c-check.log)）"
  else
    bad "C2 round-gate-split --check 非 0"
    tail -5 /tmp/gate44-c-check.log | sed 's/^/       /'
  fi
  local list
  list=$(bash "$self/gate.sh" --list 2>/dev/null | tr '\n' ' ')
  if [ "$(echo "$list" | tr -s ' ')" = "a b c " ]; then
    ok "C3 薄调度器 --list = a b c"
  else
    bad "C3 薄调度器 --list 异常（'$list'）"
  fi
  local n
  n=$(find "$self/gates" -maxdepth 1 -type f -name '*.sh' ! -name '_common.sh' 2>/dev/null | wc -l | tr -d ' ')
  [ "$n" = 3 ] && ok "C4 gates/ 下 3 个 lane 入口" || bad "C4 gates/ 下 $n 个入口（应为 3）"
  grep -q 'gate.monolith.sh' "$self/LANE-C.md" 2>/dev/null \
    && ok "C5 LANE-C.md 记录了拆分账（sha 对/命令/阴性对照）" || bad "C5 缺 LANE-C.md"
  # 阴性对照：变异 gates/ 副本 ⇒ --check 必须 rc=1
  local tmp=/tmp/gate44-c-neg && rm -rf "$tmp" && mkdir -p "$tmp"
  cp -a "$self/gates" "$self/gate.sh" "$self/gate.monolith.sh" "$tmp/" 2>/dev/null
  printf '#!/bin/bash\necho mutated\n' >"$tmp/gates/a.sh"
  if bash scripts/round-gate-split.sh --check "$tmp" >/tmp/gate44-c-neg.log 2>&1; then
    bad "C6 阴性对照失效：变异 gates/a.sh 仍 --check rc=0"
  else
    ok "C6 阴性对照：变异 gates/a.sh ⇒ --check rc=1"
  fi
}

LANES="a b c"
SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: $0 --lane a|b|c" >&2; exit 2; }
    case " $LANES " in
      *" $2 "*) SEL=("$2") ;;
      *) echo "usage: $0 --lane a|b|c（可选：$LANES）" >&2; exit 2 ;;
    esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane a|b|c | --all | --list]"; exit 0 ;;
  *) echo "usage: $0 --lane a|b|c | --all | --list" >&2; exit 2 ;;
esac

for l in "${SEL[@]}"; do
  "lane_$l"
done

printf '\n== gate rc=%d\n' "$RC"
exit "$RC"
