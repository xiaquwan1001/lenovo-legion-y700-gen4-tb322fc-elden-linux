#!/usr/bin/env bash
# .pi/plans/2026-12-06-第三十七轮/gate.sh —— 本轮 lane 可执行 gate（L0 写，worker 不许改）
#
# 用法：bash gate.sh W1
# 退出码：0 = 全绿；1 = 有 FAIL；2 = 用法/环境错
set -uo pipefail

_selfdir=$(cd "$(dirname "$0")" && pwd)
REPO=$_selfdir
while [ "$REPO" != "/" ] && [ ! -f "$REPO/versions/send-log.tsv" ]; do REPO=$(dirname "$REPO"); done
[ -f "$REPO/versions/send-log.tsv" ] || { echo "gate: 找不到仓库根" >&2; exit 2; }
cd "$REPO" || exit 2

LANE=${1:-}
[ -n "$LANE" ] || { echo "gate: 用法 bash gate.sh W1" >&2; exit 2; }

FAILS=0
ok()   { echo "ok:   $*"; }
fail() { echo "FAIL: $*"; FAILS=$((FAILS + 1)); }

gate_w1() {
  local tool=scripts/bot-review-check.py
  [ -f "$tool" ] || { fail "$tool 不存在"; return; }

  # --- G1 语法 ---
  if python3 -m py_compile "$tool" 2>/tmp/gate-w1-pycompile.err; then
    ok "G1 py_compile"
  else
    fail "G1 py_compile 失败：$(head -3 /tmp/gate-w1-pycompile.err)"
  fi

  # --- G2 自检 ---
  local st out rc
  out=$(timeout -k 10 600 python3 "$tool" --selftest 2>&1); rc=$?
  if [ "$rc" -eq 0 ]; then
    ok "G2 --selftest rc=0（$(echo "$out" | tail -1)）"
  else
    fail "G2 --selftest rc=$rc：$(echo "$out" | grep -iE 'fail|FAIL' | head -3 | tr '\n' ' ')"
  fi

  # --- G3 离线全扫读数 ---
  local mids=/tmp/gate-w1-sent-mids.tsv
  cp versions/bot-review-sent-mids.tsv "$mids" 2>/dev/null || : >"$mids"
  out=$(timeout -k 10 900 python3 "$tool" --series-dir patches/upstream --offline \
        --sent-mids "$mids" 2>&1); rc=$?
  local n_unv n_und
  n_unv=$(echo "$out" | sed -n 's/.*未核 \([0-9]\+\)，.*/\1/p' | tail -1)
  n_und=$(echo "$out" | sed -n 's/.*未核 [0-9]\+，未投递 \([0-9]\+\)（.*/\1/p' | tail -1)
  [ -n "$n_unv" ] && [ -n "$n_und" ] || { fail "G3 摘要行解析不到（未核=$n_unv 未投递=$n_und）"; return; }

  # 基线（12-06 13:5xZ，L0 发 delta 之前）：未核 20 / 未投递 10。
  # 本轮目标 = 7 条自述未投递摘出（10+7=17）。第 8 条 elden-dts-v10-delta-20261205 已于 12-06T14:04Z 由 L0 真发
  # ⇒ 它**不许**记未投递（记了就是把已发件当没发）；离线跑取不到它今天的新线程 ⇒ 诚实计「未核」(+1 ⇒ 21)，
  # 故上限 = 未投递 17 / 未核 13（联网跑应为 12，gate 用离线以保证可复现）。
  [ "$n_und" -ge 17 ] && ok "G3a 未投递 $n_und ≥ 17" || fail "G3a 未投递 $n_und < 17"
  [ "$n_unv" -le 13 ] && ok "G3b 未核 $n_unv ≤ 13" || fail "G3b 未核 $n_unv > 13"

  # --- G4 逐系列成员判据（必须在「未投递」行出现且带证据指针） ---
  local s line
  for s in ath12k-bdf-20261201 charger-icl-20261125 iris-rc5-20261130 m6-b5-v2-20261102 \
           wayland-navigation-intent-20261129 wcn7861-bt-binding-20261204 wcn7861-bt-v3-20261205; do
    line=$(echo "$out" | grep -E "^未投递 patches/upstream/$s：" | head -1)
    if [ -z "$line" ]; then
      fail "G4 $s 未出现在「未投递」（仍计未核？）"
    elif ! echo "$line" | grep -Eq '[A-Za-z0-9_.-]+\.(md|txt|patch):[0-9]+'; then
      fail "G4 $s 出现在未投递但无 file:line 证据指针：$line"
    else
      ok "G4 $s → 未投递（证据 $(echo "$line" | grep -oE '[A-Za-z0-9_.-]+\.(md|txt|patch):[0-9]+' | head -1)）"
    fi
  done

  # --- G5 新旧口径对照：--no-sent-records 仍可跑，且未投递判据不依赖 out/ 反查 ---
  out=$(timeout -k 10 900 python3 "$tool" --series-dir patches/upstream --offline --no-sent-records \
        --sent-mids "$mids" 2>&1)
  n_und=$(echo "$out" | sed -n 's/.*未核 [0-9]\+，未投递 \([0-9]\+\)（.*/\1/p' | tail -1)
  [ -n "$n_und" ] && [ "$n_und" -ge 16 ] && ok "G5 --no-sent-records 下未投递仍 $n_und ≥16（判据纯本地，阈值留 1 条余量）" \
    || fail "G5 --no-sent-records 下未投递=$n_und（应为 ≥16）"

  # --- G6 不许把真发了的系列误判为未投递（正面件） ---
  if echo "$out" | grep -qE '^未投递 patches/upstream/(m4-camss-series-20261029-v3|board-dts-conformance-20261201|wl2868c-v12-20261117)：'; then
    fail "G6 已投系列被误判为未投递（正面件回归）"
  else
    ok "G6 正面件未被误判"
  fi
}

case "$LANE" in
  W1) gate_w1 ;;
  *)  echo "gate: 未知 lane $LANE" >&2; exit 2 ;;
esac

echo "== gate $LANE: FAIL=$FAILS =="
[ "$FAILS" -eq 0 ] || exit 1
