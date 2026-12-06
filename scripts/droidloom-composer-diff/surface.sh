#!/bin/bash
# For every symbol defined in both 55 and 61 composer dylib: compare instruction
# stream exactly, and shape-only (all #imm masked). Classify.
set -u
a=composer-55.dylib.so; b=composer-61.dylib.so
comm -12 <(aarch64-linux-gnu-nm -D --defined-only $a | awk '$2=="T"{print $3}' | sort) \
         <(aarch64-linux-gnu-nm -D --defined-only $b | awk '$2=="T"{print $3}' | sort) > /tmp/common.txt
printf '%-90s %6s %6s %7s %s\n' SYMBOL sz55 sz61 diffKIND
while read -r s; do
  ./fdiff/extract2.sh $a "$s" /tmp/x55.s 2>/dev/null
  ./fdiff/extract2.sh $b "$s" /tmp/x61.s 2>/dev/null
  n55=$(wc -l </tmp/x55.s); n61=$(wc -l </tmp/x61.s)
  exact=$(diff /tmp/x55.s /tmp/x61.s | grep -c '^[<>]')
  shape=$(diff <(sed -E 's/#(0x[0-9a-f]+|[0-9]+)/#N/g' /tmp/x55.s) \
                <(sed -E 's/#(0x[0-9a-f]+|[0-9]+)/#N/g' /tmp/x61.s) | grep -c '^[<>]')
  if [ "$exact" = 0 ]; then k=IDENTICAL
  elif [ "$shape" = 0 ]; then k=OFFSET-SHIFT-ONLY
  else k=STRUCTURAL; fi
  printf '%-90s %6s %6s %7s %s/%s\n' "${s:0:90}" "$n55" "$n61" "$exact" "$k" "$shape"
done < /tmp/common.txt
