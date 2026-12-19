#!/bin/bash
# 36-firmware-manifest.sh — §36 设备固件台账双向门（P3 固件清单化 lane，2026-11-29）。
#
# 立此门的原因：设备 /lib/firmware 43 MB / 121 件 100% 手工注入（dpkg -S 零命中，无包管兜底，
#   见 archive/20261219-reports-old/align-firmware-inventory-20261129.md），此前没有任何门——手工换固件/新注入件
#   不记账就会静默漂移。真源 = versions/firmware-manifest.tsv；判定器 = scripts/firmware-audit.sh
#   （本门只做调度与语义转译，不重复实现判据，双向对账逻辑与反作弊在 audit 脚本内）。
# 判定：
#   a) audit --selftest 必须绿（正例绿 + 三阴性对照各自判红；反作弊被删/短路 ⇒ 本门 FAIL）；
#   b) audit --check（ssh 只读 elden-root:/lib/firmware 双向 sha 对账）：
#        rc=0  → ok；rc=1 → FAIL（盘表漂移，逐行 FAIL 由 audit 打出）；rc=77 → warn SKIP
#        （设备不可达，诚实不判 PASS 不判 FAIL——收尾轮在有设备的机器上跑全量补核）；rc=2 → FAIL（台账缺/坏）。
# 耗时：selftest ~0.2 s；--check 一次 ssh 只读（find+sha256sum 121 件）实测 ~2 s ⇒ 只进全量档。
# 环境变量透传：FW_SSH / FW_MANIFEST（同 firmware-audit.sh）。
. "$(dirname "$0")/_lib.sh"

section '36. 设备固件台账门（/lib/firmware 手工注入件 ↔ versions/firmware-manifest.tsv 双向对账）'

AUDIT="$HELPERS/firmware-audit.sh"

# a) 自检（不联网）
out=$(sh "$AUDIT" --selftest 2>&1); rc=$?
if [ $rc -eq 0 ]; then
  ok "firmware-audit --selftest：正例绿 + 三阴性对照（改 sha / 表多 ghost 行 / 删表行）各自判红"
else
  bad "firmware-audit --selftest 失效（rc=$rc）：$(printf '%s' "$out" | grep '\[FAIL\]' | head -3 | tr '\n' ' ')"
fi

# b) 真设备对账（设备侧只读）
out=$(sh "$AUDIT" --check 2>&1); rc=$?
case $rc in
  0) ok "设备固件台账双向一致：$(printf '%s\n' "$out" | sed -n 's/^\[ok\] //p' | tr '\n' ' ' | tr -s ' ')"
     printf '  [info] %s\n' "$(printf '%s\n' "$out" | sed -n 's/^\[info\] //p' | head -2 | tr '\n' ' ')" ;;
  77) warnf "SKIP：设备不可达（${FW_SSH:-elden-root}）——本次未核，不当 PASS；$(printf '%s' "$out" | head -1)" ;;
  2)  bad "台账环境错：$(printf '%s' "$out" | grep '\[FAIL\]' | head -2 | tr '\n' ' ')" ;;
  *)  bad "设备固件台账漂移（rc=$rc）：$(printf '%s' "$out" | grep '\[FAIL\]' | head -6 | tr '\n' ' ')" ;;
esac

exit 0
