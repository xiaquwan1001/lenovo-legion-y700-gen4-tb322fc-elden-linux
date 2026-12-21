#!/usr/bin/env bash
# 2026-12-07 第三十九轮-T111收口-上机回归-门禁拆分 gate（单体形态；由 scripts/round-gate-split.sh --write 拆成 gates/）
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "$0")/../../../.." && pwd)   # 单体门在 .pi/plans/<slug>/ ⇒ 仓根 = 上三级
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c"

SERIES=v4l2-compliance-iris-20261127

lane_a() {
  echo "== lane a: T111 收口（bot-review 全树 rc=2 → 0）=="
  local rep=reports/t111-close-r39-20261207.md out rc tmp rc2
  # A1 静态不变量①：报告在盘且写明三条验收读数（未核 0 / rc=0 / 自述未投递 24）
  if [ -f "$rep" ] && grep -q '未核 0' "$rep" && grep -q '未投递 24' "$rep"; then
    ok "A1 报告 $rep 含「未核 0」「未投递 24」读数"
  else
    fail "A1 缺报告或读数（$rep：需含「未核 0」「未投递 24」）"
  fi
  # A1 静态不变量②：该系列 patch_mids() 不再产出含省略号的假 MID（每个候选都得是真 MID 形态）
  out=$(python3 - "patches/upstream/$SERIES" <<'PY'
import importlib.util, sys, re
spec = importlib.util.spec_from_file_location('brc', 'scripts/bot-review-check.py')
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
mids = [mid for _, mid in m.patch_mids(sys.argv[1])]
bad = [x for x in mids if not re.match(r'^[0-9]{8,}\.[0-9]+-[0-9]+-', x)]
print("total=%d bad=%d %s" % (len(mids), len(bad), bad[:3]))
sys.exit(1 if (bad or len(mids) < 5) else 0)
PY
) || true
  if printf '%s' "$out" | grep -q ' bad=0 ' && [ "$(printf '%s' "$out" | sed -n 's/.*total=\([0-9]*\).*/\1/p')" -ge 5 ]; then
    ok "A1 $SERIES 候选 MID 全部为真形态（$out）"
  else
    fail "A1 $SERIES 仍有假 MID 候选或候选过少（$out）"
  fi
  # S1 真跑：全树 --offline 扫描必须 未核 0 且 rc=0（有未核时工具永不返回 0）
  timeout -k 10 300 python3 scripts/bot-review-check.py --series-dir patches/upstream --offline \
    > /tmp/gate39-lane-a-offline.$$.txt 2>&1; rc=$?
  if [ "$rc" = 0 ] && grep -q '未核 0' /tmp/gate39-lane-a-offline.$$.txt; then
    ok "S1 全树 --offline：$(grep '^小结' /tmp/gate39-lane-a-offline.$$.txt)"
  else
    fail "S1 全树 --offline rc=$rc（期望 0 且小结含「未核 0」）→ /tmp/gate39-lane-a-offline.$$.txt"
  fi
  # X 阴性对照：临时副本里把「像 MID 的占位串」写回 ⇒ 必须重新记未核（rc≠0）；证判据有判别力
  tmp=$(mktemp -d)
  cp -a "patches/upstream/$SERIES" "$tmp/s" 2>/dev/null
  printf '\n占位 MID 形态 `<2026…-xiaqinghuan@mail.ustc.edu.cn>`\n' >> "$tmp/s/V3-SEND.md"
  timeout -k 10 300 python3 scripts/bot-review-check.py --series "$tmp/s" --offline --no-sent-records \
    > /tmp/gate39-lane-a-neg.$$.txt 2>&1; rc2=$?
  if [ "$rc2" != 0 ] && grep -q '^未核 ' /tmp/gate39-lane-a-neg.$$.txt; then
    ok "X 阴性对照：写回占位串 ⇒ rc=$rc2 且有「未核」（判据有判别力）"
  else
    fail "X 阴性对照没转红（rc=$rc2）→ /tmp/gate39-lane-a-neg.$$.txt（门失去判别力）"
  fi
  rm -rf "$tmp"
}

lane_b() {
  echo "== lane b: 上机回归（device-regression + G1-39 持久化读数）=="
  local rep=reports/device-regression-r39-20261207.md shot
  # A1 静态不变量：脚本语法过 + 旧的「重定向错误泄漏」形态已消失
  if bash -n scripts/device-regression.sh; then ok "A1 scripts/device-regression.sh 语法过（bash -n）"; else fail "A1 语法错"; fi
  if grep -qF 'wc -c <"$shot" 2>/dev/null || echo 0' scripts/device-regression.sh; then
    fail "A1 c_screenshot() 仍用旧形态（重定向错误会打穿 stderr）"
  else
    ok "A1 旧形态已消失（先判存在再量字节）"
  fi
  # S1 分层自测：报告必须含本轮真跑读数（PASS/FAIL/SKIP、G1-39 四项、droidloom 现态）
  if [ -f "$rep" ]; then
    local miss=0
    for pat in '9 PASS / 0 FAIL / 1 SKIP' 'tcp_mtu_probing=1' 'mtu 1400' 'problems=0' 'Android is ready'; do
      grep -qF "$pat" "$rep" || { fail "S1 报告缺读数：$pat"; miss=1; }
    done
    [ "$miss" = 0 ] && ok "S1 报告 $rep 含全部真跑读数（5/5 模式命中）"
  else
    fail "S1 缺报告 $rep"
  fi
  # S2 判据自证：脚本自带 --selftest（桩替 device-ctl + 行探针，离线跑）
  timeout -k 10 300 bash scripts/device-regression.sh --selftest > /tmp/gate39-lane-b-selftest.$$.log 2>&1
  if [ $? = 0 ]; then ok "S2 --selftest rc=0（FAIL/SKIP 两条分支可判别）"; else fail "S2 --selftest rc≠0 → /tmp/gate39-lane-b-selftest.$$.log"; fi
  # X 反作弊：本轮必须真有一条 >20000 B 的截图落地（没上机就不可能存在）
  shot=$(ls -S out/device-regression/20261207-*/grab.png 2>/dev/null | head -1)
  if [ -n "$shot" ] && [ "$(wc -c <"$shot")" -gt 20000 ]; then
    ok "X 上机证据：$shot（$(wc -c <"$shot") B > 20000）"
  else
    fail "X 找不到本轮 >20000 B 的 grab.png（无法证明真上机）"
  fi
}

lane_c() {
  echo "== lane c: 门禁拆分与自证 =="
  local dir=$REPO/.pi/plans/2026-12-07-第三十九轮-T111收口-上机回归-门禁拆分 out rc
  # A1 拆分形态：round-gate-split --check 必须绿（gates/_common.sh + 逐 lane 入口，无 drift）
  timeout -k 10 120 bash scripts/round-gate-split.sh --check "$dir" > /tmp/gate39-lane-c-check.$$.log 2>&1
  if [ $? = 0 ]; then ok "A1 round-gate-split --check rc=0"; else fail "A1 拆分形态不合规 → /tmp/gate39-lane-c-check.$$.log"; fi
  # A2 逐 lane 入口齐且可执行；调度器 --list 必须是 a b c
  local bad=0 l
  for l in a b c; do
    [ -x "$dir/gates/$l.sh" ] && [ -s "$dir/gates/$l.sh" ] || { fail "A2 gates/$l.sh 缺失或不可执行"; bad=1; }
  done
  out=$(bash "$dir/gate.sh" --list 2>/dev/null | tr '\n' ' ' | sed 's/ *$//')
  [ "$out" = "a b c" ] || { fail "A2 gate.sh --list = 「$out」（期望「a b c」）"; bad=1; }
  [ "$bad" = 0 ] && ok "A2 入口齐 + --list = a b c"
  # S1 退出码契约：非法 lane ⇒ 2；--help ⇒ 0（薄调度器不许把用法错误吞成 1/0）
  bash "$dir/gate.sh" --lane zz > /dev/null 2>&1; rc=$?
  if [ "$rc" = 2 ]; then ok "S1 非法 lane ⇒ rc=2"; else fail "S1 非法 lane ⇒ rc=$rc（期望 2）"; fi
  bash "$dir/gate.sh" --help > /dev/null 2>&1; rc=$?
  if [ "$rc" = 0 ]; then ok "S1 --help ⇒ rc=0"; else fail "S1 --help ⇒ rc=$rc（期望 0）"; fi
  # X 阴性对照：临时副本删掉一个 lane 入口 ⇒ --check 必须红（门有判别力）
  local tmp
  tmp=$(mktemp -d)
  cp -a "$dir" "$tmp/r" 2>/dev/null
  rm -f "$tmp/r/gates/b.sh"
  timeout -k 10 120 bash scripts/round-gate-split.sh --check "$tmp/r" > /tmp/gate39-lane-c-neg.$$.log 2>&1; rc=$?
  if [ "$rc" != 0 ]; then ok "X 阴性对照：删 gates/b.sh ⇒ --check rc=$rc（有判别力）"; else fail "X 阴性对照没转红（--check rc=0）→ /tmp/gate39-lane-c-neg.$$.log"; fi
  rm -rf "$tmp"
}


# ---- 选 lane / 派发尾（拆分器按这两段切）----
SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: bash $0 --lane <lane>"; exit 2; }
    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane <lane>（可选：$LANES）"; exit 2 ;; esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane <lane>|--list]（可选：$LANES）"; exit 0 ;;
  *) echo "usage: $0 [--lane <lane>]"; exit 2 ;;
esac
RC=0
for l in "${SEL[@]}"; do
  "lane_$l" || RC=1
done
echo "== gate rc=$RC =="
exit "$RC"
