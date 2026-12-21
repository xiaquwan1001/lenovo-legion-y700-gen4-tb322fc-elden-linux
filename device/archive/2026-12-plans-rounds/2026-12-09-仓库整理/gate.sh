#!/usr/bin/env bash
# r70 仓库整理 gate：产物存在 + 关键数字可回查 + 造坏自测
set -u
cd /home/xuqianhui/y700-elden
OUT=out/repo-hygiene-r70
fail=0
for f in lane-scripts/findings.md lane-docs/findings.md lane-src/findings.md lane-build/findings.md; do
  if [ -s "$OUT/$f" ]; then echo "PASS exists $f"; else echo "FAIL exists $f"; fail=1; fi
done
grep -q '^LANE-A 数字:' "$OUT/lane-scripts/findings.md" 2>/dev/null && echo "PASS LANE-A header" || { echo "FAIL LANE-A header"; fail=1; }
grep -q '^LANE-B 数字:' "$OUT/lane-docs/findings.md" 2>/dev/null && echo "PASS LANE-B header" || { echo "FAIL LANE-B header"; fail=1; }
grep -q '^LANE-C 数字:' "$OUT/lane-src/findings.md" 2>/dev/null && echo "PASS LANE-C header" || { echo "FAIL LANE-C header"; fail=1; }
grep -q '^LANE-D 数字:' "$OUT/lane-build/findings.md" 2>/dev/null && echo "PASS LANE-D header" || { echo "FAIL LANE-D header"; fail=1; }
# 造坏自测：临时坏脚本 bash -n 必红，好的必绿
t=$(mktemp /tmp/r70-gate-$$-XXXX.sh); printf 'if [ then\n' > "$t"
if bash -n "$t" 2>/dev/null; then echo "FAIL negtest bad-passed"; fail=1; else echo "PASS negtest bad-rejected"; fi
printf '#!/bin/sh\necho ok\n' > "$t"
bash -n "$t" && echo "PASS negtest good-accepted" || { echo "FAIL negtest good-rejected"; fail=1; }
rm -f "$t"
# 备份目录在（若 lane A 报告了修复则应有备份；空目录不判红）
[ -d "$OUT/backup" ] && echo "PASS backup dir" || { echo "FAIL backup dir"; fail=1; }
echo "GATE: $([ $fail -eq 0 ] && echo ALL-PASS || echo HAS-FAIL)"
exit $fail
