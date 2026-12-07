#!/bin/bash
# 第四十七轮 lane gate（2026-12-07）：a = P0 前缀端到端（step5 装库后真跑 APK）。
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
cd "$REPO" || exit 2
REPORT=reports/atl-p0-e2e-r47-20261207.md
rc=0
say() { printf '\n=== %s\n' "$*"; }
ok()  { printf '  [ok]   %s\n' "$*"; }
bad() { printf '  [FAIL] %s\n' "$*"; rc=1; }

lane_a() {
  say "lane a: P0 前缀端到端（ndk_sample_endless_tunnel → 5-window）"
  if [ -s "$REPORT" ]; then
    ok "A1 报告在盘 $REPORT"
    local pat
    for pat in '5-window' 'ran_ok' 'window_hit' 'LD_PRELOAD' '阴性对照'; do
      grep -q -- "$pat" "$REPORT" && ok "A1 报告含 '$pat'" || bad "A1 报告缺 '$pat'"
    done
  else
    bad "A1 缺报告 $REPORT"
  fi
  # 真产物：out/ 下必须有本轮 atl-run 的输出（stages.tsv + verdict.txt）
  local root=${ATL_R47_OUT:-out/atl-p1-r47-20261207}
  if [ -d "$root" ]; then
    ok "A2 产物目录在盘 $root"
    if grep -rq '5-window' "$root" 2>/dev/null && grep -rq 'ran_ok' "$root" 2>/dev/null; then
      ok "A2 产物里 stage=5-window + ran_ok"
    else
      bad "A2 产物里没有 5-window/ran_ok"
    fi
  else
    bad "A2 缺产物目录 $root"
  fi
  grep -q -- 'atl-p0-e2e-r47-20261207.md' TASKS/next/T105.md \
    && ok "A3 T105.md 指向本轮报告" || bad "A3 T105.md 缺报告指针"
}

LANES="a"
SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: $0 --lane a" >&2; exit 2; }
    case " $LANES " in
      *" $2 "*) SEL=("$2") ;;
      *) echo "usage: $0 --lane a（可选：$LANES）" >&2; exit 2 ;;
    esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane a | --all | --list]"; exit 0 ;;
  *) echo "usage: $0 --lane a | --all | --list" >&2; exit 2 ;;
esac
for l in "${SEL[@]}"; do "lane_$l"; done
printf '\n== gate rc=%d\n' "$rc"
exit "$rc"
