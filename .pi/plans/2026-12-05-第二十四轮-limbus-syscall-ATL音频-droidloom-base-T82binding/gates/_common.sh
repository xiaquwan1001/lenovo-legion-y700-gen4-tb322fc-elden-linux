#!/usr/bin/env bash
# 2026-12-05 第二十四轮 门共享库 gates/_common.sh
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
# ★ 空门不许绿：每条 lane 的 A1/S1/X 都是真断言；产物缺失或只有空壳报告 ⇒ 红。
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)   # gates/ 在 .pi/plans/<slug>/gates ⇒ 仓根 = 上四级
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c d e f"

# 帮助：报告必须存在的通用形状
need_file() { # need_file <path> <说明>
  [ -s "$1" ] && ok "$2 存在且非空（$(wc -c <"$1") B）" || fail "$2 缺失或为空：$1"
}

lane_a() {
  echo "== lane a =="
  local R=reports/limbus-syscall-r24-20261205.md O=out/limbus-syscall-r24-20261205
  # A1 静态不变量
  need_file "$R" "报告"
  if [ -s "$R" ]; then
    grep -qE '^(## .*判据|### 判据)' "$R" && ok "报告含判据段" || fail "报告缺「判据」段"
    grep -qE '未观测通道命中|只有属性通道|不可判定|方法无效' "$R" && ok "报告落到四态之一" || fail "报告未落四态（未观测通道命中/只有属性通道/不可判定/方法无效）"
    grep -qE 'TRACE_CLEANED' "$R" && ok "报告含 TRACE_CLEANED" || fail "报告缺 TRACE_CLEANED（trace 未证清场）"
    n=$(grep -cE '^\| *[a-z_0-9]+ *\|' "$R" 2>/dev/null || echo 0)
    [ "${n:-0}" -ge 10 ] && ok "syscall 表行数 $n ≥ 10" || fail "syscall 表行数 $n < 10"
    grep -qE '阴性对照' "$R" && ok "报告含阴性对照" || fail "报告缺阴性对照"
  fi
  # S1 分层自测：原始 trace 件真的存在且有内容
  local tf
  tf=$(ls "$O"/*.trace "$O"/*/syscall*.txt 2>/dev/null | head -1)
  if [ -n "${tf:-}" ] && [ -s "$tf" ]; then
    ok "原始 trace 件 $tf（$(wc -l <"$tf") 行）"
  else
    fail "缺原始 trace 件（$O/*.trace 或 syscall*.txt）"
  fi
  if ls "$O"/*.trace "$O"/*/syscall*.txt 2>/dev/null | xargs -r grep -lqE 'sys_enter|syscall' ; then
    ok "trace 件含 syscall 记录"
  else
    fail "trace 件内无 syscall 记录"
  fi
  # X 阴性对照必须有读数（无关进程 comm + 0 行）
  if [ -s "$R" ] && grep -qE 'phoc|无关进程' "$R" && grep -qE '\b0 行|0 条|空' "$R"; then
    ok "阴性对照有读数"
  else
    fail "阴性对照读数缺失（须含无关进程名 + 0 行读数）"
  fi
}

lane_b() {
  echo "== lane b =="
  local R=reports/atl-audio-r24-20261205.md P=patches-userland/atl-opensles-audio-20261205
  need_file "$R" "报告"
  [ -d "$P" ] && [ -n "$(ls -A "$P" 2>/dev/null)" ] && ok "补丁目录 $P 非空" || fail "补丁目录缺失/空：$P"
  # S1 shim 自检必须真跑且全绿（脚本 rc 语义已实测正确：FAIL>0 ⇒ exit 1；但只看 rc 不够，须同时解析 PASS/FAIL 计数）
  local st rc=0
  st=$(timeout -k 5 300 bash scripts/atl-opensles-shim.sh --self-test 2>&1) || rc=$?
  echo "$st" | tail -3
  echo "$st" | grep -qE 'FAIL=0' && ok "shim --self-test FAIL=0" || fail "shim --self-test 仍有 FAIL（$(echo "$st" | grep -oE 'PASS=[0-9]+ FAIL=[0-9]+' | tail -1)；基线=11/2，S4 slCreateEngine rc=12 + S6 null-sink 就是本 lane 要修的目标）"
  [ "$rc" = 0 ] && ok "shim --self-test rc=0" || fail "shim --self-test rc=$rc（FAIL>0 时 rc=1 是预期；本 lane 要把 FAIL 修到 0）"
  echo "$st" | grep -qE 'PASS=1[3-9]|PASS=[2-9][0-9]' && ok "self-test PASS 计数未缩水" || fail "self-test PASS 计数缩水（$(echo "$st" | grep -oE 'PASS=[0-9]+ FAIL=[0-9]+' | tail -1)）"
  # S1 机判三态 = audible 且 RMS 数字在报告里
  if [ -s "$R" ]; then
    grep -qE 'audible' "$R" && ok "报告三态含 audible" || fail "报告三态不含 audible"
    grep -qE 'RMS[^0-9]*[0-9]{3,}' "$R" && ok "报告含 RMS 数值" || fail "报告缺 RMS 数值（≥3 位）"
    grep -qE 'silent|native_symbol' "$R" && ok "报告含无 shim 对照" || fail "报告缺无 shim 对照（silent/native_symbol）"
  fi
  # X 阴性对照：无 shim 时必须非 audible（报告写明读数）
  if [ -s "$R" ] && grep -qE '无 shim' "$R"; then ok "阴性对照段存在"; else fail "缺「无 shim」对照段"; fi
}

lane_c() {
  echo "== lane c =="
  local R=reports/droidloom-61-base-diff-20261205.md O=out/droidloom-61-base-diff-20261205
  need_file "$R" "报告"
  [ -d "$O" ] && ok "out 目录存在" || fail "out 目录缺失：$O"
  if [ -s "$R" ]; then
    grep -qE '差异面定位|无包内差异|不可判定|已被上游修' "$R" && ok "报告落到四态之一" || fail "报告未落四态"
    n=$(grep -cE '^#{2,3} ' "$R" 2>/dev/null || echo 0)
    [ "${n:-0}" -ge 4 ] && ok "报告小节数 $n ≥ 4" || fail "报告小节数 $n < 4（三路比对 + 结论）"
    grep -qE '[0-9a-f]{64}' "$R" && ok "报告含 sha256 读数" || fail "报告缺 sha256 读数"
  fi
  # S1 包内清单件行数
  local f
  f=$(ls "$O"/*.txt "$O"/*.tsv "$O"/*.sha256 2>/dev/null | head -1)
  if [ -n "${f:-}" ] && [ "$(wc -l <"$f")" -ge 50 ]; then
    ok "包内清单件 $f（$(wc -l <"$f") 行 ≥ 50）"
  else
    fail "缺清单件或行数 < 50（$O）"
  fi
  # X 不可判定分支必须写缺什么
  if grep -qE '不可判定|无包内差异' "$R" 2>/dev/null; then
    grep -qE '缺|SKIP' "$R" && ok "不可判定分支写明缺什么" || fail "不可判定分支未写缺什么"
  else
    ok "结论非不可判定分支"
  fi
}

lane_d() {
  echo "== lane d =="
  # 父代理 2026-12-05 20:5x 裁决（A+三条收窄）：这批是我方 local hygiene，不是上游件 ⇒ 路径在 patches/local/
  local R=reports/t82-binding-batch-r24-20261205.md P=patches/local/binding-desc-r24-20261205
  need_file "$R" "报告"
  if [ -d patches/upstream/binding-fixes-r24-20261205 ]; then
    fail "产物放进了 patches/upstream/（裁决要求 local hygiene ⇒ patches/local/binding-desc-r24-20261205）"
  fi
  [ -d "$P" ] || { fail "补丁目录缺失：$P"; return; }
  local n; n=$(ls "$P"/*.patch 2>/dev/null | wc -l)
  [ "$n" -ge 1 ] && ok "补丁枚数 $n ≥ 1（裁决：不硬凑 5 枚）" || fail "补丁枚数 $n = 0"
  [ -s "$P/BASELINE.tsv" ] && ok "BASELINE.tsv 存在" || fail "BASELINE.tsv 缺失"
  if [ -s "$R" ]; then
    grep -qE '0 ERROR|0 error|0E' "$R" && ok "报告含 checkpatch 0 error 读数" || fail "报告缺 checkpatch 0 error 读数"
    grep -qE '新增诊断 *[:：]? *0|delta *= *0|三面.*0' "$R" && ok "报告含三面 delta=0 读数" || fail "报告缺「三面 delta=0」读数"
    grep -qE '阳性对照' "$R" && grep -qE '阴性对照' "$R" && ok "含阳性+阴性双对照" || fail "缺阳性/阴性双对照（裁决第 1 条）"
    grep -qE '不进上游|local hygiene|只证不回归' "$R" && ok "已声明不进上游/local hygiene" || fail "未声明「不进上游/local hygiene」"
    grep -qE '不消 run C 诊断|不消 run C' "$R" && ok "已如实写「不消 run C 诊断」" || fail "缺原话「这批不消 run C 诊断」（不许伪装成修好）"
    grep -qE '判据边界|dt-doc-validate.*非强制|不强制' "$R" && ok "含判据边界说明" || fail "缺判据边界说明（dt-doc-validate rc=0 ≠ 文档齐全）"
  fi
  # 主产物：台账可修性重分档表（机读 tsv）
  local T=out/t82-binding-r24-20261205/ledger-triage.tsv
  if [ -s "$T" ] && [ "$(wc -l <"$T")" -ge 40 ]; then
    ok "台账重分档表 $T（$(wc -l <"$T") 行 ≥ 40）"
  else
    fail "台账重分档表缺失/行数 < 40：$T（裁决第 3 条主产物）"
  fi
  grep -qE '可修性|重分档|承载' "$R" 2>/dev/null && ok "报告含重分档说明" || fail "报告缺重分档说明"
  # S1 每枚 patch 都要能被 git apply --check 认（只读，不落盘）
  local bad=0 f
  for f in "$P"/*.patch; do
    git apply --check "$f" 2>/dev/null || bad=$((bad+1))
  done
  [ "$bad" -eq 0 ] && ok "全部 patch git apply --check 通过（$n 枚）" || fail "$bad 枚 patch 无法 apply --check"
  # X 报告必须记录「补丁前 lint 命中 + 应用后 0」
  grep -qE '补丁前' "$R" 2>/dev/null && ok "记录了补丁前命中" || fail "缺「补丁前」命中记录"
}

lane_e() {
  echo "== lane e =="
  local R1=reports/d10-monitor-20261205-e.md R2=reports/bot-review-sweep-20261205-r24-c.md
  need_file "$R1" "D10 报告"
  need_file "$R2" "bot 全扫报告"
  if [ -s "$R1" ]; then
    grep -qE 'INBOX' "$R1" && grep -qE 'Junk' "$R1" && grep -qE 'Sent' "$R1" && ok "三箱读数齐" || fail "三箱读数不全（INBOX/Junk/Sent）"
    grep -qE '窗|window|h [0-9]' "$R1" && ok "含窗口时长" || fail "缺窗口时长"
    grep -qE 'SKIP' "$R1" && ok "含 keyring 锁 SKIP 记录" || fail "缺 keyring 锁 SKIP 记录（无图形会话时必须写 SKIP）"
  fi
  if [ -s "$R2" ]; then
    grep -qE 'self-test|自检' "$R2" && ok "含 self-test 读数" || fail "缺 self-test 读数"
    grep -qE '未处理' "$R2" && ok "含「未处理」计数" || fail "缺「未处理」计数"
    grep -qE '目标|target' "$R2" && ok "含目标数" || fail "缺目标数"
  fi
  # X 只读：报告必须声明零外发
  grep -qE '零外发|未回复|未发送' "$R1" "$R2" 2>/dev/null && ok "声明零外发" || fail "未声明零外发"
}

lane_f() {
  echo "== lane f =="
  local R=reports/mailctl-search-fix-20261205.md
  need_file "$R" "报告"
  # A1 语法 / 帮助 / 自检（selftest 用 FakeIMAP，离线）
  python3 -c 'import ast;ast.parse(open("scripts/mailctl.py").read())' 2>/dev/null && ok "mailctl.py 语法通过" || fail "mailctl.py 语法错"
  timeout -k 5 120 python3 scripts/mailctl.py --help >/dev/null 2>&1 && ok "--help rc=0" || fail "--help 非 0"
  local st rc=0
  st=$(timeout -k 5 300 python3 scripts/mailctl.py selftest 2>&1) || rc=$?
  echo "$st" | tail -3
  [ "$rc" = 0 ] && ok "selftest rc=0" || fail "selftest rc=$rc"
  echo "$st" | grep -qiE 'search|OR' && ok "selftest 覆盖 search 语法" || fail "selftest 未覆盖 search 语法（须新增断言）"
  # S1 真跑（只读 IMAP）：单关键词 / 多关键词 / 不存在词
  local out
  if out=$(timeout -k 5 180 python3 scripts/mailctl.py search bluetooth --days 4 2>&1); then
    n=$(printf '%s\n' "$out" | grep -cE '^[0-9]+\|' )
    [ "${n:-0}" -ge 1 ] && ok "search bluetooth 命中 $n 行" || fail "search bluetooth 0 行（应命中 v2 CI 回执）"
  else
    fail "search bluetooth 非 0（$(printf '%s' "$out" | tail -1)）"
  fi
  if out=$(timeout -k 5 180 python3 scripts/mailctl.py search wcn7861 --days 6 2>&1); then
    n=$(printf '%s\n' "$out" | grep -cE '^[0-9]+\|')
    [ "${n:-0}" -ge 2 ] && ok "search wcn7861 命中 $n 行 ≥ 2" || fail "search wcn7861 命中 $n < 2"
  else
    fail "search wcn7861 非 0"
  fi
  timeout -k 5 180 python3 scripts/mailctl.py search qca wcn7861 --days 6 >/tmp/r24f-multi.out 2>&1 && ok "多关键词 search rc=0（OR 语法合法）" || fail "多关键词 search 非 0（$(tail -1 /tmp/r24f-multi.out)）"
  # X 阴性对照：不存在的词必须「0 行 rc=0」，不是 BAD/异常（这是判别「无结果」与「语法错」的分界）
  if out=$(timeout -k 5 180 python3 scripts/mailctl.py search zzznosuchwordqq --days 2 2>&1); then
    n=$(printf '%s\n' "$out" | grep -cE '^[0-9]+\|')
    [ "${n:-0}" -eq 0 ] && ok "阴性对照：不存在词 0 行且 rc=0" || fail "阴性对照命中 $n 行（应 0）"
  else
    fail "阴性对照非 0（语法错未修好？）"
  fi
  # 回归：inbox 仍可用
  timeout -k 5 180 python3 scripts/mailctl.py inbox --days 1 --limit 3 >/dev/null 2>&1 && ok "inbox 回归 rc=0" || fail "inbox 回归非 0"
  # 报告必须写根因与命令读数
  grep -qE 'Parse command error|BAD' "$R" && ok "报告记录了原始报错" || fail "报告缺原始报错（Parse command error）"
  grep -qE '根因|root cause' "$R" && ok "报告含根因" || fail "报告缺根因"
}
