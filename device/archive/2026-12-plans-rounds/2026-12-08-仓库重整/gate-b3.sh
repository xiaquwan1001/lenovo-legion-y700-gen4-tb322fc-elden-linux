#!/usr/bin/env bash
# gate-b3.sh — 仓库重整批次 3（C2 抽取 + C4 已封账下沉）验收门。判据见 PLAN.md §5。
# 用法：bash .pi/plans/2026-12-08-仓库重整/gate-b3.sh [--no-c4]
# 退出码：0 = 全过；1 = 有 FAIL；2 = 用法/环境错
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$ROOT" || exit 2

SKIP_C4=0
case "${1:-}" in
  --no-c4) SKIP_C4=1 ;;
  "") ;;
  *) echo "用法：$0 [--no-c4]" >&2; exit 2 ;;
esac

FAIL=0
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; FAIL=$((FAIL+1)); }
skip(){ printf '  [skip] %s\n' "$*"; }

run_selftest() { # $1 = 路径, $2 = 解释器
  local f=$1 i=$2
  [ -f "$f" ] || { bad "$f 不存在"; return; }
  if timeout -k 5 120 "$i" "$f" --selftest >/tmp/gateb3-st.out 2>&1; then
    ok "$f --selftest rc=0"
  else
    bad "$f --selftest 非 0（tail: $(tail -2 /tmp/gateb3-st.out | tr '\n' ' ')）"
  fi
}

echo "== C2 · P1 报告契约库 =="
run_selftest scripts/lib-gate-report.sh bash
n_def=$(grep -r 'a_check_report() {' --include='*.sh' .pi/plans 2>/dev/null | grep -v 'gate-b3.sh' | grep -c 'a_check_report() {')
[ "$n_def" -eq 0 ] && ok "5 处 a_check_report 定义点已改调用（现存定义 = 0）" \
  || bad "仍有 $n_def 处 a_check_report() 定义（应全部改调 scripts/lib-gate-report.sh）"
n_call=$(grep -rl 'lib-gate-report\.sh' --include='*.sh' .pi/plans 2>/dev/null | grep -v 'gate-b3.sh' | wc -l)
[ "$n_call" -ge 5 ] && ok "$n_call 处计划门 source lib-gate-report.sh（≥5）" \
  || bad "source 本库的计划门只有 $n_call 处（期望 ≥5）"

echo "== C2 · P2 文档下沉多重集 =="
run_selftest scripts/doc-sink-verify.py python3
[ -f scripts/doctor/58-doc-sink.sh ] && ok "58-doc-sink.sh 在位" || bad "58-doc-sink.sh 缺失"
n_md5=$(md5sum .pi/plans/*/checks/lines_kept.py 2>/dev/null | awk '{print $1}' | sort -u | wc -l)
n_files=$(ls .pi/plans/*/checks/lines_kept.py 2>/dev/null | wc -l)
if [ "$n_files" -eq 0 ]; then
  ok "lines_kept.py 副本已全部退役（0 份）"
elif [ "$n_md5" -eq 1 ]; then
  ok "lines_kept.py $n_files 份 md5 唯一"
else
  bad "lines_kept.py $n_files 份有 $n_md5 个 md5（应唯一或 0）"
fi

echo "== C2 · P3 台账/外发判据 =="
run_selftest scripts/mail-ledger-check.py python3
run_selftest scripts/no-send-claim-check.py python3
if [ -f versions/mail-ledger-thresholds.tsv ]; then
  hdr=$(grep -v '^#' versions/mail-ledger-thresholds.tsv | grep -v '^[[:space:]]*$' | head -1)
  case "$hdr" in
    scope*metric*op*limit*evidence*) ok "mail-ledger-thresholds.tsv 表头合规" ;;
    *) bad "mail-ledger-thresholds.tsv 表头不符（$hdr）" ;;
  esac
  rows=$(( $(grep -v '^#' versions/mail-ledger-thresholds.tsv | grep -vc '^[[:space:]]*$') - 1 ))
  [ "$rows" -ge 3 ] && ok "阈值表数据行 $rows ≥ 3" || bad "阈值表数据行 $rows < 3"
else
  bad "versions/mail-ledger-thresholds.tsv 缺失"
fi
for g in 58-doc-sink.sh 59-mail-ledger.sh 60-no-send-claim.sh; do
  f="scripts/doctor/$g"
  if [ -f "$f" ]; then
    if timeout -k 5 120 bash "$f" >/tmp/gateb3-$g.out 2>&1 && ! grep -q '\[FAIL\]' /tmp/gateb3-$g.out; then
      ok "$g 单独手跑无 FAIL"
    else
      bad "$g 单独手跑有 FAIL（$(grep -c '\[FAIL\]' /tmp/gateb3-$g.out) 行）"
    fi
  else
    bad "$f 缺失"
  fi
done
if grep -q '58-doc-sink.sh' scripts/check-doctor.sh && grep -q '59-mail-ledger.sh' scripts/check-doctor.sh \
   && grep -q '60-no-send-claim.sh' scripts/check-doctor.sh; then
  ok "doctor 已登记 58/59/60"
else
  bad "doctor 未登记 58/59/60（check-doctor.sh ALL/FAST）"
fi

if [ "$SKIP_C4" -eq 1 ]; then
  skip "C4 已封账下沉（--no-c4）"
else
  echo "== C4 · 已封账 T##/D## 正文下沉 =="
  MANIFEST=.pi/plans/2026-12-08-仓库重整/c4-manifest.tsv
  if [ ! -f "$MANIFEST" ]; then
    bad "$MANIFEST 缺失"
  else
    rows=$(( $(grep -c '' "$MANIFEST") - 1 ))
    [ "$rows" -eq 40 ] && ok "c4-manifest.tsv 40 行" || bad "c4-manifest.tsv $rows 行（期望 40）"
    miss=0; scanned=0
    while IFS=$'\t' read -r path sink rev orig_lines; do
      case "$path" in path|''|'#'*) continue ;; esac
      scanned=$((scanned+1))
      if ! timeout -k 5 60 python3 scripts/doc-sink-verify.py \
            --baseline-rev "$rev:$path" --current "$path" --sink "$sink" >/tmp/gateb3-c4.out 2>&1; then
        bad "多重集缺行：$path → $sink（$(tail -1 /tmp/gateb3-c4.out)）"
        miss=$((miss+1))
      fi
      lines=$(grep -c '' "$path")
      if [ "$lines" -gt 8 ]; then
        bad "$path 仍有 $lines 行（应 ≤8：标题 + 封账行 + 指针）"
        miss=$((miss+1))
      fi
      if ! grep -q "$(basename "$sink")" "$path"; then
        bad "$path 缺指向 $sink 的指针"
        miss=$((miss+1))
      fi
    done < "$MANIFEST"
    [ "$miss" -eq 0 ] && ok "40 件多重集 0 缺、体积/指针合规（扫描 $scanned）"
  fi
  if timeout -k 5 120 python3 scripts/doctor/30-tasks-routing.py >/tmp/gateb3-30.out 2>&1; then
    ok "30-tasks-routing.py rc=0"
  else
    bad "30-tasks-routing.py rc≠0（$(tail -1 /tmp/gateb3-30.out)）"
  fi
  if timeout -k 5 180 scripts/check-doc-assets.sh >/tmp/gateb3-assets.out 2>&1; then
    ok "check-doc-assets.sh rc=0"
  else
    bad "check-doc-assets.sh rc≠0（$(tail -1 /tmp/gateb3-assets.out)）"
  fi
fi

echo "== 结果：FAIL=$FAIL =="
[ "$FAIL" -eq 0 ]
