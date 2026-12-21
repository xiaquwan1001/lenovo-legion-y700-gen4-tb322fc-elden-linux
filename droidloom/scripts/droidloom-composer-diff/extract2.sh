#!/bin/bash
# extract function instructions; keep immediates, mask only branch-target addresses
so=$1; sym=$2; out=$3
start=$(aarch64-linux-gnu-nm -D --defined-only "$so" | awk -v s="$sym" '$3==s{print "0x"$1}')
size=$(aarch64-linux-gnu-readelf -sW "$so" | awk -v s="$sym" '$8==s{print $3}')
end=$(printf '0x%x' $(( start + 0x$size )))
aarch64-linux-gnu-objdump -d --start-address=$start --stop-address=$end "$so" \
 | sed -n '/^ *[0-9a-f]*:/p' \
 | sed -E 's/^ *[0-9a-f]+:\s+([0-9a-f]{8}\s+)?//' \
 | sed -E 's/\b[0-9a-f]+ <([^>+]+)(\+0x[0-9a-f]+)?>/<\1>/g; s/ [0-9a-f]{5,}$//' \
 | sed -E 's/,? +\/\/.*$//; s/[[:space:]]+/ /g; s/ $//' > "$out"
