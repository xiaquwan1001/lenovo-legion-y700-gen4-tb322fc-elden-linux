#!/usr/bin/env bash
# 2026-12-06-第二十七轮-G139黑洞判据-台账核实-门禁拆分 gate：薄调度器（由 scripts/round-gate-split.sh 生成）
# 用法：bash gate.sh --lane <x> | --all | --list
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
GDIR=$(cd "$(dirname "$0")" && pwd)
. "$GDIR/gates/_common.sh"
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
  bash "$GDIR/gates/$l.sh" || RC=1
done
echo "== gate rc=$RC =="
exit "$RC"
