#!/bin/bash
# 第六十轮 gate。用法：gate.sh [--lane e|f | --all | --list]
set -u
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd); cd "$REPO" || exit 2
rc=0; say(){ printf '\n=== %s\n' "$*"; }; ok(){ printf '  [ok]   %s\n' "$*"; }; bad(){ printf '  [FAIL] %s\n' "$*"; rc=1; }
ER=reports/t82-dt-diffset-attribution-r60-20261208.md
FR=reports/t83-a-class-device-r60-20261208.md
lane_e(){ say "lane e: T82 差集归因"
  [ -s "$ER" ] && ok "E1 报告在盘" || { bad "E1 缺报告"; return; }
  for k in 'run A' 'run C' 'run W'; do grep -q "$k" "$ER" && ok "E2 记了 $k" || bad "E2 缺 $k 读数"; done
  grep -qE '归因|attribut' "$ER" && ok "E3 有逐条归因" || bad "E3 无归因"
  grep -qE '收口清单|待收口' "$ER" && ok "E4 有收口清单" || bad "E4 无收口清单"
  grep -qE '本轮不改 ?DT|不投递' "$ER" && ok "E5 明写不动 DT/不投" || bad "E5 缺边界声明"
}
lane_f(){ say "lane f: T83 A 类固件上机"
  [ -s "$FR" ] && ok "F1 报告在盘" || { bad "F1 缺报告"; return; }
  grep -qE 'sha256|sha ' "$FR" && ok "F2 有 sha 对照" || bad "F2 无 sha"
  grep -qE '回滚|rollback' "$FR" && ok "F3 有回滚" || bad "F3 无回滚"
  grep -qE 'device-ctl|ssh ' "$FR" && ok "F4 有设备侧判据" || bad "F4 无设备判据"
  grep -qE 'SKIP|未达成|失败' "$FR" && ok "F5 有诚实失败面记录" || bad "F5 缺失败面记录"
}
LANES="e f"; SEL=()
case "${1:---all}" in
  --lane) [ $# -ge 2 ] || { echo "usage: $0 --lane e|f" >&2; exit 2; }
          case " $LANES " in *" $2 "*) SEL=("$2");; *) echo "usage: $0 --lane e|f" >&2; exit 2;; esac;;
  --all|"") SEL=($LANES);; --list) for l in $LANES; do echo $l; done; exit 0;;
  -h|--help) echo "usage: $0 [--lane e|f | --all]"; exit 0;;
  *) echo "usage: $0 --lane e|f | --all" >&2; exit 2;;
esac
for l in "${SEL[@]}"; do "lane_$l"; done
printf '\n== gate rc=%d\n' "$rc"; exit "$rc"
