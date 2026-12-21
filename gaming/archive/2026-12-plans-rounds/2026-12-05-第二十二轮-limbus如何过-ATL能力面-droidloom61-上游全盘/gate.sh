#!/usr/bin/env bash
# 2026-12-05 第二十二轮-limbus如何过-ATL能力面-droidloom61-上游全盘 gate：薄调度器 --lane <x> | --all | --list（由 scripts/round-new.sh 生成）
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
# ★ 骨架占位：每条 lane 只有「未填写判据」的 fail() ⇒ 未填即红，空门不许绿。
set -uo pipefail
GDIR=$(cd "$(dirname "$0")" && pwd)
. "$GDIR/gates/_common.sh" || { echo "  FAIL: gates/_common.sh 加载失败（语法错？）"; exit 1; }
[ -n "${LANES:-}" ] || { echo "  FAIL: LANES 为空（_common.sh 未加载成功）"; exit 1; }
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
  if ! declare -F "lane_$l" >/dev/null 2>&1; then
    echo "  FAIL: lane $l 判据函数未定义（_common.sh 语法错或缺失）"; RC=1; continue
  fi
  bash "$GDIR/gates/$l.sh" || RC=1
done
echo "== gate rc=$RC =="
exit "$RC"
