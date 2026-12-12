#!/usr/bin/env bash
# gate.sh — 仓库重整批次 4（精简 / 归档 / 更正 / 待办盘点）验收门。判据见 PLAN.md §2。
# 用法：bash .pi/plans/2026-12-08-仓库重整批次4/gate.sh
# 退出码：0 = 全过；1 = 有 FAIL；2 = 用法/环境错
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$ROOT" || exit 2

FAIL=0
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; FAIL=$((FAIL+1)); }
skip(){ printf '  [skip] %s\n' "$*"; }

SINK=TASKS/sessions/2026-12-08-INDEX轮次日志下沉.md
BASE=$(sed -n 's/^- 基线.*`\([0-9a-f]\{10\}\)`.*/\1/p' .pi/plans/2026-12-08-仓库重整批次4/PLAN.md | head -1)
BASE=${BASE:-aa89c652a0}

echo "== A · 文档精简 =="
if [ -f INDEX.md ]; then
  n=$(wc -c < INDEX.md)
  [ "$n" -le 35000 ] && ok "INDEX.md $n B ≤ 35000" || bad "INDEX.md $n B > 35000（未瘦身）"
  grep -q '入口。' INDEX.md && ok "INDEX 首行入口句在" || bad "INDEX 缺首行入口句"
  grep -q '^## 0\. 现在一页' INDEX.md && ok "INDEX §0 标题在" || bad "INDEX §0 标题丢失"
  grep -q '2026-12-08-INDEX轮次日志下沉' INDEX.md && ok "INDEX 含 sink 指针" || bad "INDEX 缺 sink 指针"
else
  bad "INDEX.md 不存在"
fi
if [ -f "$SINK" ]; then
  ok "$SINK 存在（$(wc -c < "$SINK") B）"
  ALLOWED=.pi/plans/2026-12-08-仓库重整批次4/doc-sink-allowed.tsv
  sink_check() { # $1 = 相对路径；missing 行必须全部出现在 ALLOWED（逐行前缀匹配），否则 FAIL
    local f=$1 log=/tmp/g4-sink.$(basename "$f").log rc=0
    python3 scripts/doc-sink-verify.py --baseline-rev "$BASE:$f" --current "$f" --sink "$SINK" >"$log" 2>&1 || rc=$?
    local nm; nm=$(grep -c 'MISSING' "$log" || true)
    if [ "$rc" -eq 0 ]; then ok "doc-sink-verify $f missing=0"; return; fi
    local unexplained=0
    while IFS= read -r line; do
      local txt; txt=$(printf '%s' "$line" | sed -n "s/.*MISSING need=[0-9]* got=[0-9]*: '\\(.*\\)'/\\1/p")
      local key; key=$(printf '%s' "$txt" | cut -c1-16)
      grep -qF "$key" "$ALLOWED" || { bad "$f 有未申报的丢行：${key}…"; unexplained=$((unexplained+1)); }
    done < <(grep 'MISSING' "$log")
    [ "$unexplained" -eq 0 ] && ok "doc-sink-verify $f missing=$nm 全部在允许清单内（有意更正，非丢件）"                              || bad "doc-sink-verify $f 有 $unexplained 行未申报"
  }
  if [ -f scripts/doc-sink-verify.py ]; then
    [ -f "$ALLOWED" ] || bad "$ALLOWED 缺失（无从判「有意更正 vs 丢件」）"
    for f in INDEX.md TASKS/NEXT.md; do sink_check "$f"; done
  else
    bad "scripts/doc-sink-verify.py 缺失（判据缺夹具）"
  fi
else
  bad "$SINK 不存在（下沉件未落盘）"
fi

echo "== B1/B2 · 归档与回收 =="
check_slim() { # $1 tsv, $2 min rows
  local f=$1 min=$2
  [ -f "$f" ] || { bad "$f 不存在"; return; }
  local hdr rows
  hdr=$(head -1 "$f")
  [ "$(printf '%s\n' "$hdr" | awk -F'\t' '{print NF}')" -eq 7 ] && ok "$f 表头 7 列" || bad "$f 表头列数 ≠ 7（$hdr）"
  rows=$(( $(wc -l < "$f") - 1 ))
  [ "$rows" -ge "$min" ] && ok "$f 数据行 $rows ≥ $min" || bad "$f 数据行 $rows < $min"
  awk -F'\t' 'NR>1 && $5!~/^(archive|compress|remove|keep)$/ && $0!~/df -B1/ {print NR": "$5}' "$f" | head -3 | while read -r l; do bad "$f disposition 非法 $l"; done
  grep -q 'df -B1' "$f" && ok "$f 含 df avail 前后读数" || bad "$f 缺 df avail 前后读数"
}
check_slim reports/repo-slim4-b1-20261208.tsv 5
check_slim reports/repo-slim4-b2-20261208.tsv 5
if [ -f backup/official-rom-15.10.259/COMPRESS-MANIFEST.tsv ]; then
  nz=$(grep -c '\.zst\|zstd' backup/official-rom-15.10.259/COMPRESS-MANIFEST.tsv || true)
  pass=$(grep -ci 'pass\|一致\|ok' backup/official-rom-15.10.259/COMPRESS-MANIFEST.tsv || true)
  [ "$pass" -ge 1 ] && ok "ROM 压缩校验行 $pass（压缩件引用 $nz）" || bad "ROM 压缩台账无校验通过行"
else
  skip "ROM 压缩台账不存在（若 B2 判 keep 未压缩，须在 md 写原因）"
fi
nwt=$(git worktree list | wc -l)
[ "$nwt" -le 2 ] && ok "本仓 git worktree list = $nwt 行" || bad "本仓 worktree = $nwt 行（>2）"
if git -C /home/xuqianhui/elden-cache/src/geekidos-linux rev-parse --git-dir >/dev/null 2>&1; then
  nwt2=$(git -C /home/xuqianhui/elden-cache/src/geekidos-linux worktree list | grep -c '/home/xuqianhui/y700-elden/wt/')
  [ "$nwt2" -eq 0 ] && ok "geekidos-linux 主仓不再登记 wt/ 项" || bad "geekidos-linux 仍登记 $nwt2 个 wt/ worktree"
else
  skip "geekidos-linux 仓不可达"
fi

echo "== C / D · 审计与待办 tsv =="
check_tsv() { # $1 path, $2 min rows, $3 evidence 列号（默认 5）
  local f=$1 min=$2 ecol=${3:-5}
  [ -f "$f" ] || { bad "$f 不存在"; return; }
  local rows; rows=$(( $(wc -l < "$f") - 1 ))
  [ "$rows" -ge "$min" ] && ok "$f 数据行 $rows ≥ $min" || bad "$f 数据行 $rows < $min"
  awk -F'\t' -v c="$ecol" 'NR>1 && $c!~/grep|git |wc |ls |python3|du -s|df -|head -|sed -n|awk |cat |find |bash out\// {print NR": "substr($c,1,80)}' "$f" | head -3 | while read -r l; do bad "$f evidence(第5列)缺可复现命令 $l"; done
}
check_tsv reports/doc-drift4-20261208.tsv 15
check_tsv reports/backlog-inventory-20261208.tsv 10 6
for f in reports/doc-drift4-20261208.md reports/backlog-inventory-20261208.md reports/repo-slim4-b1-20261208.md reports/repo-slim4-b2-20261208.md reports/repo-slim4-b3-20261208.md; do
  if [ -f "$f" ]; then
    n=$(wc -c < "$f"); [ "$n" -ge 1500 ] && ok "$f $n B" || bad "$f $n B < 1500（疑似空壳）"
  else bad "$f 不存在"; fi
done

echo "== 全局门 =="
if ~/.pi/agent/bin/docs-health --brief >/tmp/g4-dh.log 2>&1; then
  ok "docs-health $(tail -1 /tmp/g4-dh.log)"
else
  bad "docs-health 非绿（$(tail -1 /tmp/g4-dh.log)）"
fi
if scripts/check-doctor.sh --fast >/tmp/g4-doctor.log 2>&1; then
  ok "check-doctor --fast FAIL=0"
else
  bad "check-doctor --fast 非绿（$(grep -c '\[FAIL\]' /tmp/g4-doctor.log) 条 FAIL，详见 /tmp/g4-doctor.log）"
fi
for py in reports-index.py reports-orphan-check.py; do
  if python3 "scripts/$py" --check >/tmp/g4-$py.log 2>&1; then ok "$py --check rc=0"; else bad "$py --check 非 0"; fi
done

echo "== 结果：FAIL=$FAIL =="
[ "$FAIL" -eq 0 ]
