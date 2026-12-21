#!/usr/bin/env bash
# gate.sh — 仓库重整批次 1（只读盘点）验收门。判据见 PLAN.md §2。
# 用法：bash .pi/plans/2026-12-08-仓库重整/gate.sh
# 退出码：0 = 全过；1 = 有 FAIL；2 = 用法/环境错
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$ROOT" || exit 2

FAIL=0
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; FAIL=$((FAIL+1)); }

# 期望：文件 → 必需列（逗号分隔） → 最少行数
check_tsv() {
  local f=$1 cols=$2 minrows=$3
  [ -f "$f" ] || { bad "$f 不存在"; return; }
  local header rows
  header=$(head -1 "$f")
  rows=$(( $(wc -l < "$f") - 1 ))
  [ "$(printf '%s\n' "$header" | awk -F'\t' '{print NF}')" -eq "$(printf '%s' "$cols" | awk -F',' '{print NF}')" ] \
    && ok "$f 表头列数 = $(printf '%s' "$cols" | awk -F',' '{print NF}')" \
    || bad "$f 表头列数不符（期望 $cols）"
  [ "$rows" -ge "$minrows" ] && ok "$f 数据行 $rows ≥ $minrows" || bad "$f 数据行 $rows < $minrows"
  # 每行证据列不得为空：简单判据 = 没有连续两个 tab 的尾列为空的行
  awk -F'\t' 'NF && $NF=="" {print NR": 末列为空"}' "$f" | head -3 | while read -r l; do printf '  [FAIL] %s %s\n' "$f" "$l"; done
}

check_md() {
  local f=$1
  [ -f "$f" ] || { bad "$f 不存在"; return; }
  local n; n=$(wc -c < "$f")
  [ "$n" -ge 1500 ] && ok "$f 体积 $n B" || bad "$f 体积 $n B < 1500（疑似未落盘正文）"
  grep -qE 'mv |git rm|接门|退役|archive/' "$f" \
    && ok "$f 含可执行动作词" || bad "$f 缺可执行动作（mv/git rm/接门/退役/archive）"
}

echo "== 仓库重整批次 1 验收 =="
check_tsv reports/reorg-mgmt-20261208.tsv     "mechanism,path,native,usage30d,verdict,action,risk" 8
check_tsv reports/reorg-gates-20261208.tsv    "gate,path,kind,verdict,target,evidence" 50
check_tsv reports/reorg-obsolete-20261208.tsv "path,kind,refs,evidence,disposition,risk" 20
check_md  reports/reorg-mgmt-20261208.md
check_md  reports/reorg-gates-20261208.md
check_md  reports/reorg-obsolete-20261208.md

echo "== doctor fast =="
if scripts/check-doctor.sh --fast >/tmp/reorg-gate-doctor.log 2>&1; then
  ok "check-doctor --fast FAIL=0"
else
  bad "check-doctor --fast 非绿（tail: $(grep -c 'FAIL' /tmp/reorg-gate-doctor.log) 行含 FAIL，详见 /tmp/reorg-gate-doctor.log）"
fi

echo "== 结果：FAIL=$FAIL =="
[ "$FAIL" -eq 0 ]
