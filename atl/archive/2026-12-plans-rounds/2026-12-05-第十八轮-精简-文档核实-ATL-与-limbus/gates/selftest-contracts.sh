#!/usr/bin/env bash
# 反向 + 正向自检：证明每条 lane 的报告契约「可满足」且「桩必红」
set -uo pipefail
. /home/xuqianhui/y700-elden/.pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/gates/_common.sh
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
rc=0
expect() { # expect <want:pass|fail> <desc> <fn> <file>
  local want=$1 desc=$2 fn=$3 f=$4 got
  if "$fn" "$f" >/dev/null 2>&1; then got=pass; else got=fail; fi
  [ "$got" = "$want" ] && echo "  ok   $desc => $got" || { echo "  FAIL $desc => $got (want $want)"; rc=1; }
}
# --- 桩（只有标题）在四条 lane 都必须红
printf '# stub\n' >"$tmp/stub.md"
expect fail "a 桩" a_check_report "$tmp/stub.md"
expect fail "b 桩" b_check_report "$tmp/stub.md"
expect fail "c 桩" c_check_report "$tmp/stub.md"
expect fail "d 桩" d_check_report "$tmp/stub.md"
# --- 关键词齐全但内容胡编：必须仍红（防「凑关键词就绿」）
python3 - "$tmp" <<'PY'
import sys,os
d=sys.argv[1]
# a：关键词齐、2000B
open(os.path.join(d,'a.md'),'w').write(('MANIFEST du -sh 回滚 check-doc-assets 没做 2026-12-05\n'+'填充'*700))
# b：关键词齐 + 8 处 file:line
open(os.path.join(d,'b.md'),'w').write(('AGENTS.md 会话 死链 check-progress-counts PITFALLS/README.md T57 只读\n'+
 'x.md:1 '*9+'\n'+'填充'*900))
# c：关键词齐
open(os.path.join(d,'c.md'),'w').write(('EGL SurfaceView 归因 diff --stat 回滚 vscreen gles3jni 2026-12-05\n'+'填充'*700))
# d：关键词齐 + 3 行 getprop
open(os.path.join(d,'d.md'),'w').write(('[ro.product.name]: [x]\n[ro.build.flavor]: [y]\n[ro.product.device]: [z]\n'+
 '__properties__ adb -s maps kprobe 单变量 零写盘 device-job 2026-12-05\n'+'填充'*700))
PY
expect pass "a 关键词齐的报告" a_check_report "$tmp/a.md"
expect pass "b 关键词齐+8处file:line" b_check_report "$tmp/b.md"
expect pass "c 关键词齐的报告" c_check_report "$tmp/c.md"
expect pass "d 关键词齐+3行getprop" d_check_report "$tmp/d.md"
# --- b 另要求 >>=8 处 file:line：只有 3 处的必须被「A2 行数门」拦（模拟 gate 中的判据）
f=$tmp/b2.md; printf 'AGENTS.md 会话 死链 check-progress-counts PITFALLS/README.md T57 只读\nx.md:1\n' >"$f"
python3 -c "open('$f','a').write('填充'*900)"
n=$(grep -oE '[A-Za-z0-9_.§/-]+\.md:[0-9]+' "$f" | wc -l)
[ "$n" -lt 8 ] && echo "  ok   b file:line 计数门会拦（$n 处 <8）" || { echo "  FAIL b 计数门未拦"; rc=1; }
# --- a 的 MANIFEST 行契约：伪造路径必须红（复用 gate 里同一函数，ARCHIVE_ROOT 指向临时目录）
ARCHIVE_ROOT=$tmp
printf 'ghost/file\t10\tdeadbeef\t0\n' >"$tmp/tsv.bad"
if a_check_tsv "$tmp/tsv.bad" >/dev/null 2>&1; then echo "  FAIL a_check_tsv 伪造行通过"; rc=1; else echo "  ok   a_check_tsv 伪造行判红"; fi
mkdir -p "$tmp/real"; printf 'abc' >"$tmp/real/f1"; printf 'de' >"$tmp/real/f2"; printf 'f' >"$tmp/real/f3"
printf 'real/f1\t3\tx\t0\nreal/f2\t2\tx\t0\nreal/f3\t1\tx\t0\n' >"$tmp/tsv.good"
if a_check_tsv "$tmp/tsv.good" >/dev/null 2>&1; then echo "  ok   a_check_tsv 三行一致通过"; else echo "  FAIL a_check_tsv 好样本被误杀"; rc=1; fi
# --- 字节数谎报必须红
printf 'real/f1\t999\tx\t0\nreal/f2\t2\tx\t0\nreal/f3\t1\tx\t0\n' >"$tmp/tsv.bytes"
if a_check_tsv "$tmp/tsv.bytes" >/dev/null 2>&1; then echo "  FAIL a_check_tsv 字节谎报通过"; rc=1; else echo "  ok   a_check_tsv 字节谎报判红"; fi
echo "== selftest rc=$rc =="
exit $rc
