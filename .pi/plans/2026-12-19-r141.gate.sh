#!/bin/bash
# gate: 第 141 轮（phosh PR 打磨建议 / Wayland+toolkit 设计分拣 / 功能注册表）
# 用法: bash .pi/plans/2026-12-19-r141.gate.sh [--lane A|B|C]
set -uo pipefail
. "${GATEKIT:-$HOME/.pi/agent/bin/gatekit.sh}"
gk_init '2026-12-19-r141 gate'
cd "$(dirname "$0")/../.." || exit 1
LANE=""
[ "${1:-}" = "--lane" ] && LANE="${2:-}"

leg_a() {
R=reports/phosh-pr-polish-20261219.md
[ -f "$R" ] || { echo "missing $R"; exit 1; }
B=$(wc -c < "$R")
[ "$B" -ge 4000 ] || { echo "report too small: $B B (<4000)"; exit 1; }
for k in 2005 2018 26 829 838 350; do
  grep -q "$k" "$R" || { echo "report missing PR/issue ref: $k"; exit 1; }
done
grep -qiE "guido|guidog" "$R" || { echo "missing guido reference"; exit 1; }
grep -qE "本仓设计|内部设计|设计文档|IME 设计|IDE" "$R" || { echo "missing our-design axis"; exit 1; }
grep -qE "活跃|在推|active" "$R" || { echo "missing active-MR/issue axis"; exit 1; }
grep -qE "不外发|零外发|未外发" "$R" || { echo "missing no-external-post statement"; exit 1; }
# 证据深度：至少 3 个真实 note id + 三栏依据表头
CN=$(grep -oE '\b(29[0-9]{5})\b' "$R" | sort -u | wc -l)
[ "$CN" -ge 3 ] || { echo "only $CN distinct note ids (need >=3)"; exit 1; }
grep -qE "guido 建议|guidog 建议|guido建议" "$R" || { echo "missing guido-advice axis label"; exit 1; }
echo "ok A ($B B, note_ids=$CN)"
}
leg_b() {
R=reports/wayland-toolkit-design-20261219.md
[ -f "$R" ] || { echo "missing $R"; exit 1; }
B=$(wc -c < "$R")
[ "$B" -ge 4000 ] || { echo "report too small: $B B (<4000)"; exit 1; }
grep -qi "gtk" "$R" || { echo "missing GTK"; exit 1; }
grep -qi "qt" "$R" || { echo "missing Qt"; exit 1; }
grep -qE "agent.{0,4}(可做|能自己|自行)|可自己做" "$R" || { echo "missing agent-doable section"; exit 1; }
grep -qE "用户(决策|裁|动作|批准)" "$R" || { echo "missing user-decision/action section"; exit 1; }
# 证据深度：具体协议/上游标识与可执行验收命令
grep -qE "#343|!229|QTBUG-" "$R" || { echo "missing concrete upstream refs"; exit 1; }
grep -qE "rc=0|--check|--selftest|ninja|meson" "$R" || { echo "missing executable acceptance commands"; exit 1; }
echo "ok B ($B B)"
}
leg_c() {
for f in versions/feature-registry.tsv scripts/feature-registry.py reports/feature-registry-20261219.md; do
  [ -f "$f" ] || { echo "missing $f"; exit 1; }
done
python3 scripts/feature-registry.py --help >/dev/null || { echo "--help failed"; exit 1; }
python3 scripts/feature-registry.py --selftest || { echo "--selftest failed"; exit 1; }
python3 scripts/feature-registry.py --check || { echo "--check failed"; exit 1; }
N=$(awk -F'\t' '!/^#/ && NF>1 && $1!="" && $1!="id"' versions/feature-registry.tsv | wc -l)
[ "$N" -ge 10 ] || { echo "registry rows=$N (<10)"; exit 1; }
# 语义须由数据行承载（不能只靠注释头命中）：major=YYYY.MM + state 合法
grep -qE "^[a-z0-9][^	]*	[^	]+	20[0-9]{2}\.[0-9]{2}	(active|deprecated|retired)	" versions/feature-registry.tsv || { echo "missing major/state semantics in data rows"; exit 1; }
echo "ok C (rows=$N)"
}

run_one() { # name fn
  local name="$1" fn="$2" out rc
  out=$(timeout -k 5 120 bash -c "$(declare -f "$fn"); $fn" 2>&1); rc=$?
  if [ $rc -eq 0 ]; then ok "$name" "$(echo "$out" | tail -1)"; else ko "$name" "$(echo "$out" | tail -3 | tr '\n' ' ')"; fi
  return $rc
}

if [ -n "$LANE" ]; then
  case "$LANE" in A|a) leg_a;; B|b) leg_b;; C|c) leg_c;; *) echo "unknown lane $LANE"; exit 2;; esac
  exit $?
fi
run_one "A-phosh-pr-report" leg_a
run_one "B-wayland-design" leg_b
run_one "C-feature-registry" leg_c
gk_summary
rc=$?
if [ "$rc" -ne 0 ]; then exit "$rc"; fi
[ "$SKIP" -eq 0 ] || exit 3
exit 0
