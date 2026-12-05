#!/usr/bin/env bash
# 2026-12-05 第二十四轮-limbus-syscall-ATL音频-droidloom-base-T82binding gate：薄调度器 --lane <x> | --all | --list（由 scripts/round-new.sh 生成）
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
# ★ 骨架占位：每条 lane 只有「未填写判据」的 fail() ⇒ 未填即红，空门不许绿。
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
