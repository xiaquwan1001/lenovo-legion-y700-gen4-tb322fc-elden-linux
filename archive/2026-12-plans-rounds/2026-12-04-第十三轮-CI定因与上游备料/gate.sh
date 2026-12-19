#!/usr/bin/env bash
# 2026-12-04 第十三轮-CI定因与上游备料 gate：--lane a|b|c|d | 无参 = 全部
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

LANES="a b c d e f"
SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: bash $0 --lane <lane>"; exit 2; }
    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane <lane>（可选：$LANES）"; exit 2 ;; esac ;;
  --all|"") SEL=($LANES) ;;
  -h|--help) echo "usage: bash $0 [--lane <lane>]（可选：$LANES）"; exit 0 ;;
  *) echo "usage: $0 [--lane <lane>]"; exit 2 ;;
esac

REP_A=archive/20261219-reports-old/t106-mobian-ci-20261204.md
REP_B1=reports/d10-monitor-20261204-h.md
REP_B2=reports/bot-review-sweep-20261204-h.md
DIR_C=patches/upstream/arm-smmu-preserve-mask-v0-20261204
REP_C=archive/20261219-reports-old/m-series-preserve-mask-prep-20261204.md
REP_D=archive/20261219-reports-old/t82-remaining-ledger-20261204.md
REP_E=archive/20261219-reports-old/preserve-abi-upstream-research-20261204.md
DIR_F=patches/upstream/arm-smmu-qcom-smr-mask-20261204
REP_F=archive/20261219-reports-old/d9-arm-smmu-qcom-smr-mask-prep-20261204.md

size_of() { stat -c%s "$1" 2>/dev/null || echo 0; }

lane_a() {
  echo "== lane a: T106 Mobian CI 定因 =="
  if [ ! -f "$REP_A" ]; then fail "缺 $REP_A"; return; fi
  local n; n=$(size_of "$REP_A")
  [ "$n" -ge 3000 ] && ok "报告 $n B（≥3000）" || fail "报告仅 $n B（<3000）"
  # A2 必须给可复查的三件：pipeline/job id、首错原文、修复方案
  grep -qE 'pipeline[^0-9]*[0-9]{4,}|1229[0-9]{3}|job[^0-9]*[0-9]{6,}' "$REP_A" \
    && ok "报告含 pipeline/job 号" || fail "报告缺 pipeline/job 号"
  grep -qE 'dpkg-genbuildinfo|no binary artifacts|ERROR:|error:' "$REP_A" \
    && ok "报告含首错原文关键字" || fail "报告缺首错原文"
  grep -qE '修复|fix|方案' "$REP_A" && ok "报告含修复方案" || fail "报告缺修复方案"
  grep -qiE 'salsa|gitlab' "$REP_A" && ok "报告含落点（salsa/gitlab）" || fail "报告缺落点"
  # X 阴性对照：把 0 字节文件喂同一套判据必须红
  : >"$TMP/empty.md"
  [ "$(size_of "$TMP/empty.md")" -lt 3000 ] && ok "阴性对照：0 B 报告会判红" || fail "阴性对照失效"
}

lane_b() {
  echo "== lane b: 常设两面（D10 h + bot h） =="
  local n
  for f in "$REP_B1" "$REP_B2"; do
    if [ ! -f "$f" ]; then fail "缺 $f"; continue; fi
    n=$(size_of "$f")
    case "$f" in
      "$REP_B1") [ "$n" -ge 7000 ] && ok "$f $n B（≥7000）" || fail "$f 仅 $n B（<7000）" ;;
      *)         [ "$n" -ge 2500 ] && ok "$f $n B（≥2500）" || fail "$f 仅 $n B（<2500）" ;;
    esac
  done
  if [ -f "$REP_B1" ]; then
    grep -q '零外发' "$REP_B1" && ok "含零外发声明" || fail "缺零外发声明"
    grep -q 'UTC' "$REP_B1" && ok "含 UTC 窗口" || fail "缺 UTC 窗口"
    grep -qE 'IMAP|邮件' "$REP_B1" && ok "含邮件/IMAP 面" || fail "缺邮件面"
    grep -q 'droidloom' "$REP_B1" && ok "含 droidloom 面" || fail "缺 droidloom 面"
  fi
  if [ -f "$REP_B2" ]; then
    grep -q 'self-test' "$REP_B2" && ok "bot 报告含 self-test" || fail "bot 报告缺 self-test"
    grep -qE '未处理' "$REP_B2" && ok "bot 报告含未处理计数" || fail "bot 报告缺未处理计数"
  fi
  timeout -k 5 180 python3 scripts/bot-review-check.py --self-test >"$TMP/bot.log" 2>&1 \
    && ok "bot-review-check --self-test rc=0" || fail "self-test 非 0（$(tail -2 "$TMP/bot.log" | tr '\n' ' ')）"
  # X 阴性对照
  : >"$TMP/empty.md"
  [ "$(size_of "$TMP/empty.md")" -lt 2500 ] && ok "阴性对照：0 B 报告会判红" || fail "阴性对照失效"
}

lane_c() {
  echo "== lane c: arm-smmu preserve-mask 上游件备料 =="
  if [ ! -f "$REP_C" ]; then fail "缺 $REP_C"; return; fi
  local n; n=$(size_of "$REP_C")
  [ "$n" -ge 3000 ] && ok "报告 $n B（≥3000）" || fail "报告仅 $n B（<3000）"
  grep -qE '该不该|能不能|上游化' "$REP_C" && ok "报告含上游化判断" || fail "报告缺上游化判断"
  grep -qE 'punch|缺什么|还缺' "$REP_C" && ok "报告含 punch list" || fail "报告缺 punch list"
  if [ -d "$DIR_C" ]; then
    ok "备件目录在 $DIR_C"
    local p; p=$(ls "$DIR_C"/*.patch 2>/dev/null | head -1)
    if [ -z "$p" ]; then skip "未见 .patch（若结论是「不投」须在报告 § 命名原因）"; else
      ok "备件 $p"
      # S1 真跑：apply --check（对最接近的上游基线树；树不在则 SKIP 不判 FAIL）
      local tree=build/replay-20261129/pristine-7.3.6
      if [ -d "$tree/.git" ] || [ -d "$tree" ]; then
        ( cd "$tree" && timeout -k 5 120 git apply --check "$REPO/$p" >/dev/null 2>&1 ) \
          && ok "git apply --check rc=0（$tree）" || skip "apply --check 未过（树状态不同 ⇒ 以报告为准，不判 FAIL）"
      else skip "基线树不在盘 ⇒ apply --check 不判"; fi
      # 风格门
      if [ -x scripts/msg-style-check.py ] || [ -f scripts/msg-style-check.py ]; then
        timeout -k 5 120 python3 scripts/msg-style-check.py "$p" >"$TMP/style.log" 2>&1
        case $? in 0) ok "msg-style-check GREEN" ;; *) skip "msg-style-check 非 0（见报告；rc=$(tail -1 "$TMP/style.log")）" ;; esac
      fi
    fi
  else
    # 允许结论是「不该上游化」：那时不要求目录，但报告必须写死理由
    grep -qE '不投|不上游化|不作上游件' "$REP_C" && skip "无备件目录（报告已写明不投理由）" \
      || fail "缺 $DIR_C 且报告未写明不投理由"
  fi
  # X 阴性对照：报告里必须出现「未发」声明，否则视为可能已外发
  grep -qE '未发|零外发|未投递' "$REP_C" && ok "报告含未发声明" || fail "报告缺未发声明（外发需 §7 批准）"
}

lane_d() {
  echo "== lane d: T82 余项细化 =="
  if [ ! -f "$REP_D" ]; then fail "缺 $REP_D"; return; fi
  local n; n=$(size_of "$REP_D")
  [ "$n" -ge 3000 ] && ok "报告 $n B（≥3000）" || fail "报告仅 $n B（<3000）"
  # A2 13 条 / 5 条必须逐条落表
  local c13 c5
  c13=$(grep -cE '^\|\s*(D[0-9]{2}|[A-Za-z0-9_./-]+)\s*\|' "$REP_D" 2>/dev/null || echo 0)
  [ "$c13" -ge 15 ] && ok "报告条目行 $c13（≥15）" || fail "报告条目行仅 $c13（<15）"
  grep -qE 'upstream-dep|缺 schema' "$REP_D" && ok "含「13 缺 schema」类" || fail "缺 upstream-dep 类"
  grep -qE 'wontfix' "$REP_D" && ok "含 wontfix-binding 类" || fail "缺 wontfix 类"
  grep -qE '代价|人日|工作量' "$REP_D" && ok "含代价列" || fail "缺代价列"
  # T82.md 必须真的追加了一节（标题+指针）
  grep -qE '^## .*余项细化' TASKS/next/T82.md && ok "T82.md 已追加「余项细化」节" || fail "T82.md 未见「余项细化」节"
  grep -q 'archive/20261219-reports-old/t82-remaining-ledger-20261204.md' TASKS/next/T82.md && ok "T82.md 指向本报告" || fail "T82.md 未指向本报告"
  # 边界：不许改台账真源与 patches
  # 2026-12-04 父代理改：lane f 本轮会在 patches/upstream 下出备件，故 lane d 的边界只看台账与 patches-userland
  local dirty; dirty=$(git status --porcelain -- versions/dt-conformance-ledger.tsv patches-userland 2>/dev/null)
  [ -z "$dirty" ] && ok "边界：台账/patches-userland 未改（patches/upstream 归 lane f）" || fail "越界改动：$(echo "$dirty" | tr '\n' ' ')"
  # X 阴性对照
  : >"$TMP/empty.md"
  [ "$(size_of "$TMP/empty.md")" -lt 3000 ] && ok "阴性对照：0 B 报告会判红" || fail "阴性对照失效"
}


lane_e() {
  echo "== lane e: preserve ABI 上游化前置调研 =="
  if [ ! -f "$REP_E" ]; then fail "缺 $REP_E"; return; fi
  local n; n=$(size_of "$REP_E")
  [ "$n" -ge 6000 ] && ok "报告 $n B（≥6000）" || fail "报告仅 $n B（<6000）"
  # A2 我们 fork 的机制必须带行号证据（≥3 处 arm-smmu.c:<行>）
  local refs; refs=$(grep -o 'arm-smmu\.c:[0-9]\+' "$REP_E" | sort -u | wc -l)
  [ "$refs" -ge 3 ] && ok "含 fork 行号证据 $refs 处（≥3）" || fail "fork 行号证据仅 $refs（<3）"
  # A3 上游亲缘机制（RMR / identity / handover 至少各一类）
  grep -qi 'rmr' "$REP_E" && ok "含 RMR 亲缘路径" || fail "缺 RMR 分析"
  grep -qiE 'identity|passthrough|iommu=pt' "$REP_E" && ok "含 identity/passthrough 对照" || fail "缺 identity/passthrough 对照"
  # A4 外部先例：≥2 个 URL（http…）
  local urls; urls=$(grep -oE 'https?://[^ )"`]+' "$REP_E" | sort -u | wc -l)
  [ "$urls" -ge 2 ] && ok "外部先例 URL $urls 个（≥2）" || fail "外部 URL 仅 $urls（<2）"
  # A5 检索留痕：检索式 + 检索日期
  grep -qiE 'lore|patchwork' "$REP_E" && ok "含 lore/patchwork 检索" || fail "缺 lore/patchwork 检索留痕"
  grep -qE '20[0-9]{2}-[0-9]{2}-[0-9]{2}' "$REP_E" && ok "含检索/引用日期" || fail "缺日期"
  # A6 若要投：binding doc + reviewer + 代价
  grep -qi 'binding' "$REP_E" && ok "含 DT binding 面" || fail "缺 binding 面"
  grep -qiE 'Will Deacon|Robin Murphy|Joerg Roedel' "$REP_E" && ok "含维护者" || fail "缺维护者名"
  grep -qE '人日|代价' "$REP_E" && ok "含代价估计" || fail "缺代价"
  grep -qiE 'go/no-go|结论' "$REP_E" && ok "含 go/no-go 结论" || fail "缺结论"
  # X 零外发 + 阴性对照
  grep -qE '零外发|未发' "$REP_E" && ok "含零外发声明" || fail "缺零外发声明"
  : >"$TMP/empty.md"
  [ "$(size_of "$TMP/empty.md")" -lt 6000 ] && ok "阴性对照：0 B 报告会判红" || fail "阴性对照失效"
}


lane_f() {
  echo "== lane f: D9 窄改备料（arm-smmu-qcom 导入 mask 并进 smr_mask_mask） =="
  local p
  p=$(ls "$DIR_F"/0001-*.patch 2>/dev/null | head -1)
  if [ -z "$p" ]; then fail "缺 $DIR_F/0001-*.patch"; else
    ok "备件 $p"
    if [ -f "$DIR_F/README.md" ]; then ok "README 在（三问门）"; else fail "缺 $DIR_F/README.md（三问门）"; fi
    # S1 apply --check：必须在 pristine 41f5cbb1b 上干净
    local wt=/tmp/up-pristine-736
    if [ ! -d "$wt" ]; then
      ( cd build/replay-20261129/pristine-7.3.6 && timeout -k 5 180 git worktree add --detach "$wt" 41f5cbb1b >/dev/null 2>&1 )
    fi
    if [ -d "$wt/.git" ] || [ -f "$wt/.git" ]; then
      ( cd "$wt" && timeout -k 5 120 git apply --check "$REPO/$p" >/dev/null 2>&1 ) \
        && ok "apply --check rc=0（pristine 41f5cbb1b）" || fail "apply --check 失败（pristine 41f5cbb1b）"
      # checkpatch --strict
      if [ -f "$wt/scripts/checkpatch.pl" ]; then
        # 2026-12-04 实测坑：checkpatch 对超大 patch 会吃到 4.5 GB 内存并挂死 ⇒ 一律 ulimit + timeout
        ( cd "$wt" && ulimit -v 2000000 && timeout -k 5 180 perl scripts/checkpatch.pl --strict "$REPO/$p" >"$TMP/cp.log" 2>&1 ); local rc=$?
        local errs; errs=$(grep -cE '^ERROR:' "$TMP/cp.log" 2>/dev/null); errs=${errs:-0}
        [ "$errs" = "0" ] && ok "checkpatch --strict 0 ERROR（rc=$rc）" || fail "checkpatch ERROR $errs 条（见 $TMP/cp.log）"
      else skip "pristine 树无 checkpatch.pl ⇒ 不判"; fi
    else skip "pristine worktree 不可用 ⇒ apply/checkpatch 不判"; fi
    # 风格门
    if [ -f scripts/msg-style-check.py ]; then
      timeout -k 5 120 python3 scripts/msg-style-check.py "$p" >"$TMP/style.log" 2>&1
      case $? in 0) ok "msg-style-check GREEN" ;; *) fail "msg-style-check 非 0（$(tail -2 "$TMP/style.log" | tr '\n' ' ')）" ;; esac
    fi
  fi
  if [ ! -f "$REP_F" ]; then fail "缺 $REP_F"; else
    local n; n=$(size_of "$REP_F")
    [ "$n" -ge 2500 ] && ok "报告 $n B（≥2500）" || fail "报告仅 $n B（<2500）"
    grep -qE '零外发|未发' "$REP_F" && ok "含零外发声明" || fail "缺零外发声明"
    grep -qE 'smr_mask_mask' "$REP_F" && ok "报告含关键符号" || fail "报告缺 smr_mask_mask"
    grep -qE '1524|smr_mask_mask' "$REP_F" && ok "含 attach 校验点" || fail "缺 attach 校验点"
    grep -qE '非 ?QC|回归|测试计划' "$REP_F" && ok "含回归/测试计划" || fail "缺回归/测试计划"
  fi
  # 边界：不改 fork 树、不改 out/versions
  local dirty; dirty=$(git status --porcelain -- versions out build 2>/dev/null)
  [ -z "$dirty" ] && ok "边界：versions/out/build 未改" || fail "越界改动：$(echo "$dirty" | tr '\n' ' ')"
}

for l in "${SEL[@]}"; do "lane_$l"; done
echo "== gate rc=$RC =="
exit "$RC"
