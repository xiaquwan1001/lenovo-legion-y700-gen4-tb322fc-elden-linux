#!/bin/bash
# RETIRED 2026-12-20：零活引用/一次性或已取代（见 reports/doc-script-audit-20261220.md）
# emit "reloff: insn" with branch targets as function-relative offsets
so=$1; sym=$2; out=$3
start=$(aarch64-linux-gnu-nm -D --defined-only "$so" | awk -v s="$sym" '$3==s{print "0x"$1}')
size=$(aarch64-linux-gnu-readelf -sW "$so" | awk -v s="$sym" '$8==s{print $3}')
end=$(printf '0x%x' $(( start + 0x$size )))
aarch64-linux-gnu-objdump -d --start-address=$start --stop-address=$end "$so" \
 | sed -n '/^ *[0-9a-f]*:/p' \
 | sed -E 's/^ *([0-9a-f]+):\s+([0-9a-f]{8}\s+)?/0x\1 /' \
 | sed -E 's/0x([0-9a-f]+) </REL:/g; s/<[^>]*>//g' \
 | sed -E 's/,? *\/\/.*$//; s/[[:space:]]+/ /g; s/ $//' > /tmp/raw.s
python3 - "$start" /tmp/raw.s "$out" <<'PY'
import sys,re
start=int(sys.argv[1],16); src=sys.argv[2]; dst=sys.argv[3]
out=[]
for line in open(src):
    line=line.rstrip('\n')
    m=re.match(r'0x([0-9a-f]+) (.*)',line)
    if not m: continue
    off=int(m.group(1),16)-start
    insn=m.group(2)
    insn=re.sub(r'REL:([0-9a-f]+)', lambda mm: '+0x%x'%(int(mm.group(1),16)-start), insn)
    out.append('%4x %s'%(off,insn))
open(dst,'w').write('\n'.join(out)+'\n')
PY
