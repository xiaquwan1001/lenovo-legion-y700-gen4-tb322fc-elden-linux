#!/bin/bash
# 第四十三轮 lane gate（2026-12-07）：a = 文档下沉第 8 刀（D10 早期读数行）；b = D10 r44。
# 用法：gate.sh --lane a|b | --all
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
SINK=TASKS/sessions/2026-12-07-D10轮次读数下沉-b.md
BASE=.pi/plans/2026-12-07-第四十三轮/baseline/D10.md
CHECKS=.pi/plans/2026-12-07-第四十三轮/checks
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }

lane_a() {
  say "lane a: 文档下沉第 8 刀"
  [ -s "$SINK" ] && ok "归档件在盘 $SINK" || bad "缺归档件 $SINK"
  b0=$(stat -c %s "$BASE"); b1=$(stat -c %s TASKS/dim/D10.md)
  if [ "$b1" -le $(( b0 * 80 / 100 )) ]; then
    ok "D10.md 降幅 $b0 -> $b1 B（$(( (b0-b1)*100/b0 ))%）"
  else
    bad "D10.md 降幅不足：$b0 -> $b1 B"
  fi
  grep -q '⟪已下沉（第 8 刀）' TASKS/dim/D10.md && ok "指针行在盘" || bad "缺指针行"
  n=$(grep -c '^| 2026-12-0[456]T' "$SINK")
  [ "${n:-0}" -eq 5 ] && ok "归档件含 5 行表行逐字" || bad "归档件表行数 = ${n:-?}（应 5）"
  # 多重集回找
  if python3 "$CHECKS/lines_kept.py" "$BASE" TASKS/dim/D10.md "$SINK" >/tmp/gate43-kept.log 2>&1 \
     && grep -q 'missing=0' /tmp/gate43-kept.log; then
    ok "多重集回找 missing=0"
  else
    bad "多重集回找失败（见 /tmp/gate43-kept.log）"
  fi
  # 阴性对照：删归档件一行表行 ⇒ 必须 missing≥1 且 rc=1
  grep -v '^| 2026-12-05T12:25Z' "$SINK" > /tmp/gate43-sink-neg.md
  if python3 "$CHECKS/lines_kept.py" "$BASE" TASKS/dim/D10.md /tmp/gate43-sink-neg.md >/tmp/gate43-neg.log 2>&1; then
    bad "阴性对照失效：删一行仍 missing=0"
  else
    ok "阴性对照：删归档件一行 ⇒ rc=1"
  fi
}

lane_b() {
  say "lane b: D10 r44"
  f=reports/d10-monitor-r44-20261207.md
  if [ -s "$f" ]; then
    ok "报告在盘 $f"
    grep -q '2026-12-07T00:39:12Z' "$f" && ok "窗口起点在报告里" || bad "报告缺窗口起点"
    grep -q 'rc=0' "$f" && ok "bot-review rc=0 在报告里" || bad "报告缺 bot-review rc=0"
    if grep -q '零外发' "$f"; then
      ok "零外发自查行在报告里"
    else
      bad "报告缺零外发自查行"
    fi
  else
    bad "缺报告 $f"
  fi
  grep -q 'd10-monitor-r44-20261207.md' TASKS/dim/D10.md \
    && ok "D10.md 表行指向 r44" || bad "D10.md 缺 r44 指针行"
  python3 scripts/reports-orphan-check.py --check >/tmp/gate43-orphan.log 2>&1 \
    && ok "reports 孤儿 0" || bad "reports 孤儿门 rc=1（见 /tmp/gate43-orphan.log）"
}

case "${1:-}" in
  --lane) case "${2:-}" in a) lane_a;; b) lane_b;; *) echo "usage: $0 --lane a|b | --all" >&2; exit 2;; esac;;
  --all) lane_a; lane_b;;
  *) echo "usage: $0 --lane a|b | --all" >&2; exit 2;;
esac

printf '\n== gate rc=%d\n' "$rc"
exit "$rc"
