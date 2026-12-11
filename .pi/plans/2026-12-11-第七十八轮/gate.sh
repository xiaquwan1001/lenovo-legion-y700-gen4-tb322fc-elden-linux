#!/usr/bin/env bash
# 第七十八轮 gate（三态：0 全绿 / 1 有 FAIL / 2 用法）。诚实 SKIP：交付未到 = SKIP，不冒充 PASS。
# 用法：gate.sh [--all|--lane a|--lane b|...]  （缺省 --all）
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 2
PASS=0; FAIL=0; SKIP=0
ok()   { echo "  PASS  $*"; PASS=$((PASS+1)); }
bad()  { echo "  FAIL  $*"; FAIL=$((FAIL+1)); }
sk()   { echo "  SKIP  $*"; SKIP=$((SKIP+1)); }
WANT=${1:---all}; LANE=${2:-}

run_lane() { case "$WANT" in --all) return 0 ;; --lane) [ "$LANE" = "$1" ] && return 0 || return 1 ;; *) return 0 ;; esac; }

echo "=== r78 gate（$(date -Is)）==="

if run_lane a; then
echo "== lane A: T127 D1 出件（ds-probe + uhid-kbd） =="
R_A=reports/t127-d1-tools-r78-20261211.md
for f in tools/ds-probe.c tools/uhid-kbd.c; do
  [ -s "$f" ] && ok "源在 $f（$(wc -l <"$f") 行）" || sk "源未交 $f"
done
if [ -s tools/ds-probe.c ] && [ -s tools/uhid-kbd.c ]; then
  found=0
  for b in out/tools-r78/ds-probe out/tools-r78/uhid-kbd; do
    if [ -s "$b" ]; then
      if file -b "$b" | grep -q 'aarch64'; then ok "$b 是 aarch64 ELF"; else bad "$b 不是 aarch64（$(file -b "$b" | cut -c1-40)）"; fi
      found=$((found+1))
    fi
  done
  [ "$found" -eq 2 ] && ok "两枚主机侧产物齐（out/tools-r78/）" || sk "缺主机侧产物（found=$found/2）"
fi
if [ -s "$R_A" ]; then
  grep -q 'capabilit' "$R_A" && ok "报告含 capabilities 读数" || bad "报告缺 capabilities 读数"
  grep -q '/proc/bus/input/devices' "$R_A" && ok "报告含设备数回到 9 的判据" || bad "报告缺设备数判据"
else sk "A 报告未交"; fi
fi

if run_lane b; then
echo "== lane B: T127 D2/D4（三点标定 + ux-capture 换指针源） =="
R_B=reports/t127-e5-calibration-r78-20261211.md
if [ -x scripts/touch-calib.sh ]; then
  if scripts/touch-calib.sh --selftest >/tmp/tcalib-self.log 2>&1; then ok "touch-calib --selftest rc=0"; else bad "touch-calib --selftest 非 0（/tmp/tcalib-self.log）"; fi
else sk "scripts/touch-calib.sh 未交"; fi
if [ -s "$R_B" ]; then
  n=$(grep -oE '残差|residual' "$R_B" | wc -l)
  [ "$n" -ge 3 ] && ok "报告含三点残差（$n 处）" || bad "报告缺三点残差（$n 处）"
  grep -q '阴性\|镜像符号' "$R_B" && ok "报告含阴性对照（符号写反必不一致）" || bad "报告缺阴性对照"
else sk "B 报告未交"; fi
# D4：mouse 动词不得再用 ydotool（除非是受控 fallback 且有注释）
if grep -q 'wlrctl pointer' scripts/ux-capture.sh 2>/dev/null; then ok "ux-capture.sh 已接 wlrctl pointer"; else sk "ux-capture.sh 未接 wlrctl pointer"; fi
if scripts/ux-capture.sh --selftest >/tmp/uxcap-self-r78.log 2>&1; then ok "ux-capture --selftest 仍 rc=0"; else bad "ux-capture --selftest 非 0"; fi
if scripts/device-ctl --selftest >/tmp/devctl-self-r78.log 2>&1; then ok "device-ctl --selftest rc=0"; else bad "device-ctl --selftest 非 0（/tmp/devctl-self-r78.log）"; fi
fi

if run_lane c; then
echo "== lane C: aw88461 v2 替换件（B23，12-13 发） =="
D_C=patches/upstream/aw88461-v2-20261213
R_C=reports/aw88461-v2-0003-fix-r78-20261211.md
if [ -d "$D_C" ]; then
  n=$(ls "$D_C"/*.patch 2>/dev/null | wc -l)
  [ "$n" -ge 1 ] && ok "补丁件 $n 枚在 $D_C" || bad "$D_C 里没有 .patch"
  if grep -rq 'devm_regulator_get_enable()' "$D_C" 2>/dev/null; then ok "0003 已改用 devm_regulator_get_enable()"; else bad "未找到 devm_regulator_get_enable()（0003 真 bug 未修）"; fi
  if ls "$D_C"/GATES*.md "$D_C"/README.md >/dev/null 2>&1; then ok "门读数/README 在"; else sk "缺门读数文件"; fi
else sk "$D_C 未交"; fi
[ -s "$R_C" ] && ok "C 报告在（$(wc -l <"$R_C") 行）" || sk "C 报告未交"
fi

if run_lane d; then
echo "== lane D: D10 通信（只读） =="
R_D=reports/d10-monitor-r78-20261211.md
if [ -s "$R_D" ]; then
  ok "D 报告在（$(wc -l <"$R_D") 行）"
  grep -qE '待回|需我方回|欠回' "$R_D" && ok "报告含待回/需我方回结论" || bad "报告缺「待回」结论"
  grep -qE 'bot-review|rc=' "$R_D" && ok "报告含 bot-review 读数" || bad "报告缺 bot-review 读数"
else sk "D 报告未交"; fi
[ -d out/mail-r78 ] && ok "out/mail-r78/ 产物目录在" || sk "out/mail-r78/ 未建"
fi

if run_lane e; then
echo "== lane E: 前摄取帧（gc08a8 → video3） =="
R_E=reports/camera-front-r78-20261211.md
if [ -s "$R_E" ]; then
  ok "E 报告在（$(wc -l <"$R_E") 行）"
  grep -qE 'nonzero|非零' "$R_E" && ok "报告含非零占比读数" || bad "报告缺非零占比"
  grep -qE 'stddev|标准差' "$R_E" && ok "报告含 stddev 读数" || bad "报告缺 stddev"
  grep -qE 'PASS|FAIL' "$R_E" && ok "报告给了门判定" || bad "报告缺门判定"
  n=$(grep -c '/dev/video3' "$R_E")
  [ "$n" -ge 1 ] && ok "报告指向 video3 链路" || bad "报告未指 video3"
else sk "E 报告未交"; fi
scripts/camera-frame-gate.sh --selftest >/tmp/camgate-self-r78.log 2>&1 && ok "camera-frame-gate --selftest rc=0" || bad "camera-frame-gate --selftest 非 0"
fi

echo "== 全局：零外发 / 设备在役件未动 =="
if git diff --quiet -- versions/send-log.tsv 2>/dev/null; then ok "send-log.tsv 未改（零外发）"; else bad "send-log.tsv 有改动（本批不许外发）"; fi
_newsent=$(git status --porcelain 2>/dev/null | grep -E '^\?\? .*(SENT\.md|send-log)' | wc -l)
[ "$_newsent" -eq 0 ] && ok "无新增 SENT.md / send-log（零外发）" || bad "出现未跟踪的 SENT.md / send-log（$_newsent 条）"
if timeout -k 5 20 ssh -o BatchMode=yes -o ConnectTimeout=5 root@192.168.7.1 'sha256sum /usr/bin/phoc /usr/bin/phosh-osk-stevia /usr/libexec/phosh' 2>/dev/null > /tmp/r78-device-sha.txt; then
  grep -q '^acfd3d9e' /tmp/r78-device-sha.txt && ok "设备 phoc 仍是 acfd3d9e…（未动）" || bad "设备 phoc 变了（$(grep '/usr/bin/phoc$' /tmp/r78-device-sha.txt | cut -c1-12)）"
  grep -q '^55a7aba7' /tmp/r78-device-sha.txt && ok "设备 stevia 仍是 55a7aba7…（未动）" || bad "设备 stevia 变了（$(grep 'phosh-osk-stevia$' /tmp/r78-device-sha.txt | cut -c1-12)）"
  grep -q '^daba3194' /tmp/r78-device-sha.txt && ok "设备 phosh 仍是 daba3194…（未动）" || bad "设备 phosh 变了（$(grep '/usr/libexec/phosh$' /tmp/r78-device-sha.txt | cut -c1-12)）"
else
  sk "设备不可达（ssh 192.168.7.1 不通）⇒ 在役件判据未核"
fi

echo "----"
printf 'PASS=%d FAIL=%d SKIP=%d\n' "$PASS" "$FAIL" "$SKIP"
[ "$FAIL" -eq 0 ] || exit 1
exit 0
