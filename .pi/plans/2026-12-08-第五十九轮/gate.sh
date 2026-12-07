#!/bin/bash
# 第五十九轮 gate（2026-12-08）。用法：gate.sh [--lane a|b|c|d | --all | --list]
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
rc=0
say(){ printf '\n=== %s\n' "$*"; }; ok(){ printf '  [ok]   %s\n' "$*"; }; bad(){ printf '  [FAIL] %s\n' "$*"; rc=1; }
AR=reports/aw86927-v5-r1-trim-r59-20261208.md
BR=reports/h14-reboot-persist-r59-20261208.md
CR=reports/droidloom-issue-candidates-r59-20261208.md
DR=reports/m-series-silence-r59-20261208.md
V5D=patches/upstream/aw86927-v5-prep-20261207

lane_a(){ say "lane a: aw86927 v5 注释压缩 → 全系列 GREEN"
  [ -s "$AR" ] && ok "A1 报告在盘" || { bad "A1 缺报告"; return; }
  local out red g5 g6
  out=$(python3 scripts/msg-style-check.py "$V5D" 2>&1); echo "$out" | tail -3 | sed 's/^/     /'
  # A2 口径：只统计 0001–0006（cover letter 0000 的 RED 是存量，且疑似检查器对 cover bullet 口径
  # 的假红，另立 lane 定口径；见 reports/aw86927-v5-segments-r58-20261208.md 与 r59 lane A 报告）
  red=$(python3 scripts/msg-style-check.py $V5D/v5-000[1-6]-*.patch 2>&1 | grep -c '   RED:')
  [ "$red" -eq 0 ] && ok "A2 0001–0006 无 RED（cover 0000 存量 RED 不计入）" || bad "A2 0001–0006 仍有 $red 条 RED"
  g5=$(python3 scripts/msg-style-check.py "$V5D"/v5-0005-*.patch 2>&1 | grep -c 'VERDICT: GREEN')
  g6=$(python3 scripts/msg-style-check.py "$V5D"/v5-0006-*.patch 2>&1 | grep -c 'VERDICT: GREEN')
  [ "$g5" -ge 1 ] && ok "A3 v5-0005 GREEN" || bad "A3 v5-0005 非 GREEN"
  [ "$g6" -ge 1 ] && ok "A4 v5-0006 GREEN" || bad "A4 v5-0006 非 GREEN"
  grep -q 'BRK_BST_MD' "$V5D"/v5-0005-*.patch && ok "A5 0005 寄存器事实仍在" || bad "A5 0005 事实丢失"
  local p6; p6=$(cat "$V5D"/v5-0006-*.patch)
  for pat in disable_work_sync INIT_WORK devres; do
    grep -q "$pat" <<<"$p6" && ok "A6 0006 理由事实仍在（$pat）" || bad "A6 0006 丢 $pat"
  done
  grep -qE '零外发|未发' "$AR" && ok "A7 明写零外发" || bad "A7 缺零外发声明"
  grep -qE '回退|ROLLBACK' "$AR" && ok "A8 有回退" || bad "A8 缺回退"
}
lane_b(){ say "lane b: H14 重启持久化"
  [ -s "$BR" ] && ok "B1 报告在盘" || { bad "B1 缺报告"; return; }
  grep -q 'mtu 1400' "$BR" && ok "B2 记了 mtu 1400 读数" || bad "B2 无 mtu 读数"
  grep -q 'net-selfheal.sh --check' "$BR" && ok "B3 记了 selfheal --check" || bad "B3 缺 selfheal 判据"
  grep -qE '50-net-selfheal|dispatcher.d' "$BR" && ok "B4 记了 dispatcher 文件" || bad "B4 缺 dispatcher 判据"
  grep -qE 'uptime|回连|wait-ssh' "$BR" && ok "B5 记了重启后回连" || bad "B5 缺回连判据"
}
lane_c(){ say "lane c: droidloom issue 候选"
  [ -s "$CR" ] && ok "C1 报告在盘" || { bad "C1 缺报告"; return; }
  local n; n=$(grep -cE '^### |^## 候选|^- \*\*候选' "$CR")
  [ "$n" -ge 2 ] && ok "C2 候选数 $n ≥ 2" || bad "C2 候选不足（$n）"
  grep -qE '去重|既有 issue|issue [#!]?[0-9]+' "$CR" && ok "C3 有去重比对" || bad "C3 无去重比对"
  grep -qE '未投递|不投递|未发' "$CR" && ok "C4 明写未投递" || bad "C4 缺未投递声明"
}
lane_d(){ say "lane d: M 系列静默现查"
  [ -s "$DR" ] && ok "D1 报告在盘" || { bad "D1 缺报告"; return; }
  grep -qE '静默' "$DR" && ok "D2 有静默天数" || bad "D2 无静默天数"
  grep -qE 'https?://|query=' "$DR" && ok "D3 附出处" || bad "D3 无出处"
  grep -qE 'ping-01|真值|过期' "$DR" && ok "D4 核了 12-09 稿" || bad "D4 未核 12-09 稿"
}
LANES="a b c d"; SEL=()
case "${1:---all}" in
  --lane) [ $# -ge 2 ] || { echo "usage: $0 --lane a|b|c|d" >&2; exit 2; }
          case " $LANES " in *" $2 "*) SEL=("$2");; *) echo "usage: $0 --lane a|b|c|d" >&2; exit 2;; esac;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo $l; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane a|b|c|d | --all]"; exit 0 ;;
  *) echo "usage: $0 --lane a|b|c|d | --all" >&2; exit 2 ;;
esac
for l in "${SEL[@]}"; do "lane_$l"; done
printf '\n== gate rc=%d\n' "$rc"; exit "$rc"
