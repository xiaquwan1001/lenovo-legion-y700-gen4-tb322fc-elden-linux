#!/bin/bash
# for each symbol defined in both: diff the multiset of bl callees (normalized to last path segment)
set -u
[ -s /tmp/common.txt ] || comm -12 \
  <(aarch64-linux-gnu-nm -D --defined-only composer-55.dylib.so | awk '$2=="T"{print $3}' | sort) \
  <(aarch64-linux-gnu-nm -D --defined-only composer-61.dylib.so | awk '$2=="T"{print $3}' | sort) > /tmp/common.txt
while read -r s; do
  for v in 55 61; do
    ./fdiff/extract2.sh composer-$v.dylib.so "$s" /tmp/c$v.s 2>/dev/null
    grep -oE '\bbl <[^>]+>' /tmp/c$v.s | sed -E 's/@(plt|@Base)>/>/; s/<_?R[Nv][^_]*_1[0-9][^>]*NtB[0-9]_//; s/<//; s/>//' | sort > /tmp/cc$v.txt
  done
  d=$(diff /tmp/cc55.txt /tmp/cc61.txt)
  [ -n "$d" ] && { echo "##### $s"; echo "$d"; }
done < /tmp/common.txt
exit 0
