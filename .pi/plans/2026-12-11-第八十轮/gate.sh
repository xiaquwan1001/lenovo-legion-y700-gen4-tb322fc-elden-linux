#!/usr/bin/env bash
# 第八十轮 gate（三态：0 全绿 / 1 有 FAIL / 2 用法）。诚实 SKIP：交付未到 = SKIP，不冒充 PASS。
# 用法：gate.sh [--all|--lane a|--lane b|--lane c|--lane d]
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 2
PASS=0; FAIL=0; SKIP=0
ok()  { echo "  PASS  $*"; PASS=$((PASS+1)); }
bad() { echo "  FAIL  $*"; FAIL=$((FAIL+1)); }
sk()  { echo "  SKIP  $*"; SKIP=$((SKIP+1)); }

WANT=${1:---all}; LANE=${2:-}
run_lane() {
  case "$WANT" in
    --all) return 0 ;;
    --lane) [ "$LANE" = "$1" ] && return 0 || return 1 ;;
    *) echo "用法: gate.sh [--all|--lane a|--lane b|--lane c|--lane d]" >&2; exit 2 ;;
  esac
}
rows() { grep -vc '^[[:space:]]*#' "$1" 2>/dev/null || echo 0; }

echo "=== r80 gate（$(date -Is)）==="

# ---------- 公共：零外发 / SSOT 不动 ----------
echo "== 公共: 零外发 + SSOT 边界 =="
n_out=$(git -c core.quotePath=false status --porcelain -- out/mail-* versions/send-log.tsv versions/send-approvals.tsv versions/send-calibration.tsv 2>/dev/null | wc -l)
[ "$n_out" -eq 0 ] && ok "外发台账零新增（out/mail-* / send-log / send-approvals）" || bad "外发台账有改动 $n_out 行"
n_ssot=$(git -c core.quotePath=false status --porcelain -- TASKS INDEX.md AGENTS.md DEVICE RESOURCES PITFALLS 2>/dev/null | awk '{print $2}' | grep -vxF -f .pi/plans/2026-12-11-第八十轮/ssot-allow.txt | wc -l)
[ "$n_ssot" -eq 0 ] && ok "SSOT 未越界（只许 L0 已声明的路径；其余 lane 零改动）" || bad "SSOT 有 $n_ssot 处未声明改动（只许 L0）"

# ---------- lane A：内核私有改动收束 ----------
if run_lane a; then
echo "== lane A: 内核私有改动收束 =="
R_A=reports/kernel-priv-converge-r80-20261211.md
D_A=out/kernel-converge-r80
T_A=$D_A/upstream-candidates.tsv
if timeout -k 10 300 python3 scripts/kernel-local-ledger.py --check >/tmp/r80-ledger.log 2>&1; then
  ok "kernel-local-ledger --check rc=0"
else
  bad "kernel-local-ledger --check 非 0（$(tail -1 /tmp/r80-ledger.log)）"
fi
if [ -s "$T_A" ]; then
  r=$(rows "$T_A")
  [ "$r" -ge 10 ] && ok "候选 TSV 行数 $r ≥10" || bad "候选 TSV 只有 $r 行（<10）"
  badcols=$(awk -F'\t' '!/^[[:space:]]*#/ && NF<6 {c++} END{print c+0}' "$T_A")
  [ "$badcols" -eq 0 ] && ok "候选 TSV 全行 ≥6 列" || bad "候选 TSV 有 $badcols 行列数 <6"
else sk "候选 TSV 未交 $T_A"; fi
if [ -s "$R_A" ]; then
  grep -q '三问门' "$R_A" && ok "报告含三问门判定" || bad "报告缺三问门"
  grep -q '退役条件' "$R_A" && ok "报告含退役条件" || bad "报告缺退役条件"
  grep -q '未上机' "$R_A" && ok "报告显式标「未上机」" || sk "报告未出现「未上机」字样（若无上机依赖可忽略）"
else sk "A 报告未交"; fi
series=$(ls -d patches/upstream/r80-* 2>/dev/null | wc -l)
if [ "$series" -ge 1 ]; then
  ok "新备料 series 目录数 $series"
  leak=0
  for d in patches/upstream/r80-*; do
    [ -f "$d/SENT.md" ] && leak=$((leak+1))
    ls "$d"/*.patch >/dev/null 2>&1 || { bad "$d 内无 *.patch"; }
  done
  [ "$leak" -eq 0 ] && ok "新 series 无 SENT.md（未外发）" || bad "新 series 出现 SENT.md ×$leak"
  if ls patches/upstream/r80-*/README.md >/dev/null 2>&1; then ok "新 series 带 README"; else sk "新 series 缺 README"; fi
else sk "未出上游备料 series（若本轮只判不备，按 SKIP 记）"; fi
fi

# ---------- lane B：phosh 外接键盘语义 ----------
if run_lane b; then
echo "== lane B: 外接键盘语义 + issue/MR 草案 =="
R_B=reports/phosh-extkbd-semantics-r80-20261211.md
D_B=out/phosh-extkbd-r80
if [ -s "$R_B" ]; then
  refs=$(grep -oE '[A-Za-z0-9_./-]+\.(c|h|xml|ui|rs|py):[0-9]+' "$R_B" | wc -l)
  [ "$refs" -ge 10 ] && ok "报告含 $refs 处 file:line 证据（≥10）" || bad "报告 file:line 证据只有 $refs 处（<10）"
  designs=$(grep -oE '\|[[:space:]]*\|?[[:space:]]*\*{0,2}[ABC][（(]' "$R_B" | wc -l)
  [ "$designs" -ge 3 ] && ok "报告含 $designs 处方案标记（≥3）" || bad "方案标记只有 $designs 处（<3）"
  grep -q '推荐' "$R_B" && ok "报告含推荐结论" || bad "报告缺推荐"
  grep -q '推翻条件' "$R_B" && ok "报告含推翻条件" || sk "报告缺推翻条件"
else sk "B 报告未交"; fi
if ls "$D_B"/ISSUE-*.md >/dev/null 2>&1; then ok "issue 草案在（$(ls "$D_B"/ISSUE-*.md | wc -l) 件）"; else sk "$D_B/ISSUE-*.md 未交"; fi
[ -s "$D_B/MR-PLAN.md" ] && ok "MR-PLAN.md 在" || sk "MR-PLAN.md 未交"
if [ -s "$D_B/DEDUPE.tsv" ]; then
  r=$(rows "$D_B/DEDUPE.tsv"); [ "$r" -ge 3 ] && ok "查重台账 $r 行（≥3）" || bad "查重台账只有 $r 行"
else sk "查重台账未交"; fi
n_pu=$(git -c core.quotePath=false status --porcelain -- patches-userland | wc -l)
[ "$n_pu" -eq 0 ] && ok "patches-userland 零改动（只出上游草案）" || bad "patches-userland 被改 $n_pu 行"
fi

# ---------- lane C：用户态 divert/hold 收束 ----------
if run_lane c; then
echo "== lane C: 用户态 divert/hold 收束 =="
R_C=reports/userland-divert-r80-20261211.md
T_C=out/userland-divert-r80/divert-decisions.tsv
if [ -s "$T_C" ]; then
  r=$(rows "$T_C")
  [ "$r" -ge 12 ] && ok "决策 TSV 行数 $r ≥12" || bad "决策 TSV 只有 $r 行（<12）"
  badcols=$(awk -F'\t' '!/^[[:space:]]*#/ && NF<7 {c++} END{print c+0}' "$T_C")
  [ "$badcols" -eq 0 ] && ok "决策 TSV 全行 ≥7 列" || bad "决策 TSV 有 $badcols 行列数 <7"
  v_ok=$(grep -cE '上游可投|等上游版本|永久本地' "$T_C")
  [ "$v_ok" -ge "$r" ] && ok "判定词封闭集覆盖 $v_ok/$r 行" || bad "判定词覆盖 $v_ok/$r 行"
  ev=$(grep -cE 'https?://|[0-9a-f]{12,}' "$T_C")
  [ "$ev" -ge 8 ] && ok "带 URL/sha 证据的行 $ev（≥8）" || bad "带 URL/sha 的行只有 $ev（<8）"
else sk "决策 TSV 未交 $T_C"; fi
if [ -s "$R_C" ]; then
  for k in phoc phosh stevia iio-sensor-proxy hexagonrpcd libssc; do
    grep -qi "$k" "$R_C" && ok "报告覆盖 $k" || bad "报告缺 $k"
  done
  grep -q '设备不可用' "$R_C" && ok "报告标注设备不可用（未现查口径）" || sk "报告未标设备不可用"
else sk "C 报告未交"; fi
fi

# ---------- lane D：多项目进度跟踪 ----------
if run_lane d; then
echo "== lane D: 多项目进度跟踪 =="
R_D=reports/project-track-r80-20261211.md
T_D=out/projects-r80/status.tsv
if [ -s "$T_D" ]; then
  r=$(rows "$T_D")
  [ "$r" -ge 8 ] && ok "status.tsv 行数 $r ≥8" || bad "status.tsv 只有 $r 行（<8）"
  d_ok=$(grep -cE '2026-[0-9]{2}-[0-9]{2}' "$T_D")
  [ "$d_ok" -ge "$r" ] && ok "每行带现查日期 $d_ok/$r" || bad "带日期的行 $d_ok/$r"
  u_ok=$(grep -cE 'https?://' "$T_D")
  [ "$u_ok" -ge "$r" ] && ok "每行带 URL $u_ok/$r" || bad "带 URL 的行 $u_ok/$r"
else sk "status.tsv 未交 $T_D"; fi
if [ -s "$R_D" ]; then
  for k in droidloom ATL limbus phosh wayland-protocols Mobian; do
    grep -qi "$k" "$R_D" && ok "报告覆盖 $k" || bad "报告缺 $k"
  done
  grep -q '静默' "$R_D" && ok "报告含静默天数口径" || sk "报告缺静默天数"
  grep -q '下一动作' "$R_D" && ok "报告含下一动作" || sk "报告缺下一动作"
else sk "D 报告未交"; fi
fi

echo "=== r80 结果: PASS=$PASS FAIL=$FAIL SKIP=$SKIP ==="
[ "$FAIL" -eq 0 ] || exit 1
exit 0
