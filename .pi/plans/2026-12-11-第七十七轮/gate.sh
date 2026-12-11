#!/usr/bin/env bash
# 第七十七轮 gate（三态：0 全绿 / 1 有 FAIL / 2 用法）。诚实 SKIP：交付未到 = SKIP，不冒充 PASS。
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 2
PLAN_DIR=".pi/plans/2026-12-11-第七十七轮"
pass=0 fail=0 skip=0
ok()   { echo "  PASS  $*"; pass=$((pass+1)); }
bad()  { echo "  FAIL  $*"; fail=$((fail+1)); }
sk()   { echo "  SKIP  $*"; skip=$((skip+1)); }

echo "== lane U: UX 帧序列采样器 =="
if [ -x scripts/ux-capture.sh ]; then
  if scripts/ux-capture.sh --selftest >/tmp/uxcap-self.log 2>&1; then ok "ux-capture --selftest rc=0"
  else bad "ux-capture --selftest 非 0（见 /tmp/uxcap-self.log）"; fi
  grep -q -- '--selftest' scripts/ux-capture.sh && ok "有 --selftest 入口" || bad "缺 --selftest"
else
  sk "scripts/ux-capture.sh 未建（lane U 未交付）"
fi
R_U=reports/ux-capture-harness-r77-20261211.md
[ -s "$R_U" ] && { grep -q '用法' "$R_U" && ok "U 报告含用法" || bad "U 报告缺用法节"; } || sk "U 报告未交"

echo "== lane A: 概览卡片鼠标上滑卡半成品态 =="
R_A=reports/ux-swipe-away-r77-20261211.md
if [ -s "$R_A" ]; then
  n=$(grep -oE '[A-Za-z0-9_.-]+\.(c|h):[0-9]+' "$R_A" | sort -u | wc -l)
  [ "$n" -ge 3 ] && ok "A 报告含定因 file:line $n 处（≥3）" || bad "A 报告 file:line 只有 $n 处（<3）"
  grep -q '待上机\|交用户\|真机判据' "$R_A" && ok "A 报告写了真机判据" || bad "A 报告缺真机判据"
else sk "A 报告未交"; fi

echo "== lane B: OSK 下滑收起（docked/鼠标）=="
R_B=reports/ux-osk-swipe-r77-20261211.md
if [ -s "$R_B" ]; then
  n=$(grep -oE '[A-Za-z0-9_.-]+\.(c|h):[0-9]+' "$R_B" | sort -u | wc -l)
  [ "$n" -ge 2 ] && ok "B 报告含定因 file:line $n 处（≥2）" || bad "B 报告 file:line 只有 $n 处"
else sk "B 报告未交"; fi

echo "== lane C: 外接键盘 ⇒ 只留候选栏 =="
R_C=reports/ux-extkbd-candidate-bar-r77-20261211.md
if [ -s "$R_C" ]; then
  grep -q 'gschema\|glib-compile-schemas' "$R_C" && ok "C 报告写了 schema 同批装" || bad "C 报告缺 schema 同批装"
  grep -q '#903' "$R_C" && ok "C 报告引用 PITFALLS #903" || bad "C 报告未引 #903"
else sk "C 报告未交"; fi

echo "== lane C 前置：phoc extkbd 补丁的隔离验证 =="
R_ISO=reports/phoc-extkbd-isolation-r77-20261211.md
if [ -s "$R_ISO" ]; then
  ok "隔离验证报告在（$(wc -l <"$R_ISO") 行）"
  for k in acfd3d9e 109518b4 a9ea1617; do
    grep -q "$k" "$R_ISO" && ok "报告含三件套读数 $k" || bad "报告缺读数 $k"
  done
  B=out/phoc-pointer-drag-r77/phoc-extkbd-v2
  if [ -s "$B" ] && [ -s ~/elden-cache/wt/phoc-pointer-drag-r77/src/input-device.c ]; then
    if [ "$(stat -c %Y "$B")" -gt "$(stat -c %Y ~/elden-cache/wt/phoc-pointer-drag-r77/src/input-device.c)" ]; then
      ok "候选件晚于源文件（件 mtime > 源 mtime，PITFALLS #904 补记）"
    else bad "候选件早于源文件 ⇒ 可能是未重编的旧逻辑"; fi
  else sk "候选件或源文件不在，未核 mtime"; fi
else sk "隔离验证报告未交（lane C 上机必须等它）"; fi

echo "== lane D: 验收机判化可行性（用户加单）=="
R_D=reports/input-sim-feasibility-r77-20261211.md
if [ -s "$R_D" ]; then
  ok "可行性报告在（$(wc -l <"$R_D") 行）"
  grep -q 'uhid' "$R_D" && ok "报告给了假物理键盘的 uhid 路" || bad "报告缺 uhid 判据"
  grep -q 'uinput-touch' "$R_D" && ok "报告复用了在役 uinput-touch" || bad "报告没核在役触摸件"
  grep -qE 'E5|TouchPoints' "$R_D" && ok "报告给了落点标定（TouchPoints）" || bad "报告缺落点标定"
  grep -q '不可机判' "$R_D" && ok "报告列了不可机判的残余" || bad "报告没列残余（会假装全可机判）"
  [ -s TASKS/next/T127.md ] && ok "台账 T127 在" || bad "台账 T127 未立"
else sk "可行性报告未交"; fi

echo "== 零外发（本批不得发邮件/投上游）=="
if git status --porcelain -- versions/send-log.tsv versions/send-approvals.tsv 2>/dev/null | grep -q .; then
  bad "发送台账有改动（本批应零外发）"
else ok "发送台账未动"; fi

echo "== 设备未被写（dl 层：/usr/bin 的两枚件应在「已知在役集合」内）=="
# 已知集合：phoc = H40 验收件 acfd3d9e…；stevia = dd0e9ac3…（H40）或 55a7aba7…（r77 lane B 鼠标下滑补丁）
if [ -x scripts/device-lock.sh ]; then
  out=$(timeout 60 scripts/device-lock.sh bash -c 'ssh -o BatchMode=yes -o ConnectTimeout=5 root@192.168.7.1 "sha256sum /usr/bin/phoc /usr/bin/phosh-osk-stevia 2>/dev/null"' 2>/dev/null) || out=""
  if [ -z "$out" ]; then sk "设备不可达，未核"; else
    case "$out" in *acfd3d9e75d4f5b0*) ok "phoc = 已知在役件（acfd3d9e…）" ;; *) bad "phoc sha 不在已知集合" ;; esac
    case "$out" in *dd0e9ac34dcae10e*|*55a7aba7477abfe7*) ok "stevia = 已知在役件（dd0e9ac3… 或 55a7aba7…）" ;; *) bad "stevia sha 不在已知集合" ;; esac
  fi
else sk "device-lock 不在，未核"; fi

echo "----"
echo "PASS=$pass FAIL=$fail SKIP=$skip"
[ "$fail" -eq 0 ] || exit 1
exit 0
