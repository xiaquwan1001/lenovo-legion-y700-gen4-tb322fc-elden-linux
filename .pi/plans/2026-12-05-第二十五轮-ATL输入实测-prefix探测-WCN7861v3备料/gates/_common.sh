#!/usr/bin/env bash
# 2026-12-05 第二十五轮-ATL输入实测-prefix探测-WCN7861v3备料 门共享库 gates/_common.sh（由 scripts/round-new.sh 生成）
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
# ★ 骨架占位：每条 lane 只有「未填写判据」的 fail() ⇒ 未填即红，空门不许绿。
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)   # gates/ 在 .pi/plans/<slug>/gates ⇒ 仓根 = 上四级
cd "$REPO" || exit 2
RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b"

lane_a() {
  echo "== lane a =="
  local rep="reports/atl-input-r25-20261205.md"
  local verdict="out/atl-input-r25-20261205/probe-audible-verdict.tsv"
  local neg="out/atl-input-r25-20261205/probe-silent-verdict.tsv"

  # A1 静态不变量：报告/补丁/卡都在，且报告不再声称「需要改 ABI」
  [ -s "$rep" ] && ok "A1 报告存在（$rep）" || fail "A1 缺报告 $rep"
  grep -q '不修 ABI\|不需要改' "$rep" && ok "A1 报告结论=不改 ABI" || fail "A1 报告缺「不改 ABI」结论"
  [ -s patches-userland/atl-r25-20261205/libandroid-input-trace-r25.patch ] \
    && ok "A1 诊断补丁已落盘" || fail "A1 缺诊断补丁"
  grep -q '不是 ABI 缺陷' TASKS/next/T108.md && ok "A1 T108 卡已改写" || fail "A1 T108 卡仍是旧前提"

  # S1 读数判据：audible 原件（不是现跑；现跑由 §S2 阴性对照另判）
  if [ -s "$verdict" ]; then
    grep -qF 'verdict\taudible' "$verdict" && ok "S1 真跑 verdict=audible" || fail "S1 verdict 不是 audible"
    awk -F'\\t' '$1=="rms"{exit !($2+0>=200)}' "$verdict" && ok "S1 RMS≥200" || fail "S1 RMS<200"
  else
    fail "S1 缺 $verdict"
  fi

  # S2 阴性对照：不带 --tap 必须 silent（证明判据有判别力）
  if [ -s "$neg" ]; then
    grep -qF 'verdict\tsilent' "$neg" && ok "S2 NEG 无点击=silent" || fail "S2 NEG 不是 silent"
  else
    fail "S2 缺 $neg（阴性对照没跑）"
  fi

  # S3 工具件：probe --help 有 --tap；prefix 探测默认 wrap；shim 自检仍 PASS=14
  bash scripts/atl-audio-probe.sh --help 2>&1 | grep -q -- '--tap' && ok "S3 probe --help 含 --tap" || fail "S3 probe 无 --tap"
  local dry
  dry=$(bash scripts/atl-sandbox.sh --dry-run out/atl-20261204/src/atl_test_apks/demo_app.apk 2>/dev/null)
  printf '%s' "$dry" | grep -qF "$HOME/.local/atl-wrap-20261205" \
    && ok "S3 默认前缀=wrap-20261205" || fail "S3 默认前缀未探测到 wrap"
  timeout -k 10 120 bash scripts/atl-opensles-shim.sh --self-test 2>&1 | grep -q 'PASS=14 FAIL=0' \
    && ok "S3 shim self-test PASS=14" || fail "S3 shim self-test 不是 14/0"

  # X 反作弊：报告数字必须与原件一致（RMS 4632.4）
  grep -q '4632.4' "$rep" && grep -q '4632.4' "$verdict" \
    && ok "X 报告与 verdict.tsv 的 RMS 同源" || fail "X 报告数字与原件不一致"
}

lane_b() {
  echo "== lane b =="
  local d=patches/upstream/wcn7861-bt-v3-20261205

  # A1 备料完整 + 与 v2 的 diff 逐字节同
  [ -s "$d/0000-cover-letter.patch" ] && [ -s "$d/0001-dt-bindings-bluetooth-qcom-wcn7861-bt-add-binding.patch" ] \
    && [ -s "$d/0002-Bluetooth-hci_qca-add-WCN7861.patch" ] && ok "A1 三件都在" || fail "A1 备料不全"
  local f
  for f in 0001-dt-bindings-bluetooth-qcom-wcn7861-bt-add-binding.patch 0002-Bluetooth-hci_qca-add-WCN7861.patch; do
    diff -q <(sed '1,/^Subject:/d' "$d/../wcn7861-bt-v2-20261205/$f") <(sed '1,/^Subject:/d' "$d/$f") >/dev/null \
      && ok "A1 $f 正文与 v2 逐字节同" || fail "A1 $f 正文变了"
  done
  grep -q '^Subject: \[PATCH v3 1/2\] Bluetooth: dt-bindings:' "$d/0001-dt-bindings-bluetooth-qcom-wcn7861-bt-add-binding.patch" \
    && ok "A1 1/2 subject 带 Bluetooth: 前缀" || fail "A1 1/2 subject 前缀不对"

  # S1 风格门 GREEN
  python3 scripts/msg-style-check.py "$d/" >/tmp/r25-lane-b-style.txt 2>&1
  grep -q 'VERDICT: GREEN' /tmp/r25-lane-b-style.txt && ok "S1 msg-style GREEN" || fail "S1 msg-style 非 GREEN"

  # S2 发送门 dry-run 通过、3 封（不发信）
  ( cd "$d" && timeout -k 5 90 bash SEND.sh --dry-run >/tmp/r25-lane-b-send.txt 2>&1 )
  rc=$?
  [ "$rc" = 0 ] && grep -q 'dry-run 通过（3 封）' /tmp/r25-lane-b-send.txt \
    && ok "S2 SEND.sh --dry-run 通过（3 封）" || fail "S2 dry-run rc=$rc 或不是 3 封"

  # X 反作弊：dry-run 输出里不得出现真正的投递结果
  grep -q 'Result:250' /tmp/r25-lane-b-send.txt && fail "X dry-run 里出现 Result:250（疑似真发）" \
    || ok "X dry-run 无真发痕迹"
}
