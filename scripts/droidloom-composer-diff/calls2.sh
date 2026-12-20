#!/bin/bash
# RETIRED 2026-12-20：零活引用/一次性或已取代（见 reports/doc-script-audit-20261220.md）
# 调用集合差分（保留 +0xNN：只有 delta=0 才是真正的函数入口调用）
set -u
[ -s /tmp/common.txt ] || exit 1
for s in $(cat /tmp/common.txt); do
  for v in 55 61; do
    start=$(aarch64-linux-gnu-nm -D --defined-only composer-$v.dylib.so | awk -v s="$s" '$3==s{print "0x"$1}')
    size=$(aarch64-linux-gnu-readelf -sW composer-$v.dylib.so | awk -v s="$s" '$8==s{print $3}')
    end=$(printf '0x%x' $(( start + 0x$size )))
    aarch64-linux-gnu-objdump -d --start-address=$start --stop-address=$end composer-$v.dylib.so \
      | grep -oE '\bbl\s+[0-9a-f]+ <[^>]+>' | sed -E 's/bl\s+[0-9a-f]+ //; s/@(plt|@Base)>/>/' | sort -u > /tmp/e$v.txt
  done
  d=$(diff /tmp/e55.txt /tmp/e61.txt)
  [ -n "$d" ] && { echo "##### ${s##*NtB?_}"; echo "$d"; }
done
exit 0
