#!/usr/bin/env bash
# Run at the project root. No extraction: only catalog entries, digests and
# numerical metadata from the locked initrd. Not a test of the running driver.
set -euo pipefail
: "${RUN:?}" "${TASK:?}"
test "$TASK" = H02
src="kernel/build/reports/artifacts/daily-$RUN/H00/source.tsv"
rd=device/out/ramdisk-vk181-working.cpio.gz
sha=$(awk -F'\t' -v f="$rd" '$1=="RD" && $2==f {print $3}' "$src")
[[ $sha == 3282ae6c0c4dbf2de55ad1be3b04f9a4ec1db9478ce2b8c6b1c5b38cf9b0706e ]]
printf '%s  %s\n' "$sha" "$rd" | sha256sum -c -
export LC_ALL=C
for name in novatek_ts_csot_3k_fw.bin awinic/y700-gen4-haptic.bin; do
  path=lib/firmware/$name
  test "$(gzip -dc "$rd" | cpio -it --quiet | grep -Fxc "$path")" = 1
  gzip -dc "$rd" | cpio -i --quiet --to-stdout "$path" | od -v -An -tu1 | python3 -B -c '
import sys
name=sys.argv[1]
d=[int(x) for line in sys.stdin for x in line.split()]
n=len(d)
if name.startswith("awinic/"):
    be=lambda i: d[i]*256 + d[i+1]
    assert 9 <= n <= 0x2000-0x800
    base,first,idx=be(2),be(5),4
    assert sum(d[2:]) & 65535 == be(0)
    assert 0x800 <= base < first < base+n-4 <= 0x2000
    count,rem=divmod(first-base-1,4)
    assert not rem and 1 <= idx <= min(count,127)
    k=5+4*(idx-1)
    assert first <= be(k) <= be(k+2) < base+n-4
    print(f"{name} bytes={n} sum16={be(0):#06x} base={base:#x} first={first:#x} count={count} index={idx} span={be(k):#x}..{be(k+2):#x} sram_end_exclusive={base+n-4:#x} max=0x2000 chunks16={(n-4+15)//16}")
else:
    le=lambda i: sum(d[i+j] << (8*j) for j in range(4))
    assert n>=4096 and d[-3:]==[78,86,84] and d[-4096]+d[-4095]==255
    end=le(0); cascade=bool(d[0x20]&2)
    assert 0x30 <= end <= n and not end%16 and not d[0x28]&16
    assert not (cascade and d[0x29]&1)
    limit=next((p+16 for p in range(0x30,end,16) if le(p+4) and not le(p+8)),end)
    parts=[(le(p),le(p+4),le(p+8)) for p in [0,12]]
    parts.extend((le(p+8),le(p),le(p+4)) for p in range(0x30,limit,16) if le(p+4))
    if cascade:
        assert 2*limit<=end
        p=2*limit-16
        assert le(p+8)==limit
        parts.append((le(p+8),le(p),le(p+4)))
    assert 2<=len(parts)<=32
    print(f"{name} bytes={n} NVT_tail=ok version_pair=ok header_end={end:#x} limit={limit:#x} cascade={int(cascade)} partitions={len(parts)}")
    for off,addr,last in parts:
        assert 0 < last < n-off and addr+last<=0x7fffff
        print(f"  file_offset={off} sram={addr:#x} payload_bytes={last+1} chunks15360={(last+15360)//15360}")
' "$name"
done
