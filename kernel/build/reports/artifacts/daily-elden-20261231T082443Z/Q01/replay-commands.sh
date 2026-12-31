#!/bin/bash
# Q01 复核命令（主机 QEMU；不接触真机/设备锁/SSH/fastboot/部署/签署/发信/推送）
# 用法：在仓根 RUN=elden-20261231T082443Z TASK=Q01 bash <本文件>
set -euo pipefail
[[ ${TASK:-} == Q01 && ${RUN:-} == elden-20261231T082443Z ]] || exit 2
A="$PWD/kernel/build/reports/artifacts/daily-$RUN"
O="$PWD/device/out/daily-$RUN"
ID="$A/B01/identity.tsv"
test "$(sha256sum "$ID" | cut -d' ' -f1)" = df08a9fc18989f27470dbbc09e3c5e387c757492d8679b9dfb057b9e877c918f || exit 2
IMAGE_REL=$(awk -F'\t' '$1=="IMAGE"{print $2}' "$ID"); IMAGE="$PWD/$IMAGE_REL"
NEG_REL=$(awk -F'\t' '$1=="NEG"{print $2}' "$ID");     NEG="$PWD/$NEG_REL"
SLIM_REL=$(awk -F'\t' '$1=="SLIM"{print $2}' "$ID");   SLIM="$PWD/$SLIM_REL"
# 严格核对，不能只打印输入摘要。复跑永不覆盖签收时的原始日志/DTB/initrd。
python3 -B device/scripts/odirect-sha.py --tsv --require-odirect "$IMAGE" "$NEG" "$SLIM" |
  awk -F'\t' 'NR==FNR {v[$1]=$2; next} {key=(++i==1?"IMAGE":i==2?"NEG":"SLIM"); print; if($3!=v[key "_SHA256"]) bad=1} END {exit (bad||i!=3)}' "$ID" -
Q01W=$(mktemp -d -- "$O/$TASK/replay-XXXXXX")
echo "Q01 replay: $Q01W"

Q=kernel/general/scripts/pstore-ram-initrd-v3/qemu-ab.sh
# 0) 输入与地址（动态计算）
ISIZE=$(stat -c %s "$SLIM"); BYTE_END=$((0x50000000 + ISIZE))
BOUNDARY_START=$(python3 -c "e=$BYTE_END; s=((e+0x80+0xff)&~0xff); assert e < s < ((e&~0xfff)+0x1000), (hex(e),hex(s)); print(hex(s))")
echo "ISIZE=$ISIZE BYTE_END=$(printf '0x%x' "$BYTE_END") BOUNDARY_START=$BOUNDARY_START"
python3 - "$SLIM" "$Q01W/bootconfig-initrd.cpio.gz" <<'PY'
import struct, sys, pathlib
slim = pathlib.Path(sys.argv[1]).read_bytes(); out = pathlib.Path(sys.argv[2])
raw = b"test.k=1234567890\n\0"; raw += b"\0" * ((-len(raw)) % 4)
assert len(raw) == 20
footer = struct.pack("<II", len(raw), sum(raw) & 0xffffffff) + b"#BOOTCONFIG\n"
out.write_bytes(slim + b"\0" * ((-len(slim)) % 4096) + raw + footer)
print("bootconfig initrd bytes", len(out.read_bytes()), "tail_start", hex(0x50000000 + len(slim) + ((-len(slim)) % 4096)))
PY
BCINITRD="$Q01W/bootconfig-initrd.cpio.gz"; BC_SIZE=$(stat -c %s "$BCINITRD")
GZIP_PAGE_END=$(python3 -c "print(hex(0x50000000 + ((($ISIZE+4095)//4096)*4096)))")
TAIL_START=$GZIP_PAGE_END  # 0x50105000
echo "TAIL_START=$TAIL_START BC_SIZE=$BC_SIZE"

# 1) 全链 smoke（全新 qfc-* 工作区，保留）
QFC_TMPDIR="$Q01W" BOOT_WAIT=150 bash device/scripts/qemu-full-chain-smoke.sh --keep "$IMAGE" "$SLIM" | tee "$Q01W/full-chain.log"

# 2) 5 个 guard + nonoverlap + NEG
bash "$Q" guard "$IMAGE" "$SLIM" "$Q01W/root"
bash "$Q" guard "$IMAGE" "$SLIM" "$Q01W/reserved" 0x4ff00000 reserved
bash "$Q" nonoverlap "$IMAGE" "$SLIM" "$Q01W/separate" 0x4fc00000 reserved
EXTRA_CMDLINE=retain_initrd bash "$Q" guard "$IMAGE" "$SLIM" "$Q01W/retain"
bash "$Q" guard "$IMAGE" "$SLIM" "$Q01W/boundary" "$BOUNDARY_START" root
EXTRA_CMDLINE=bootconfig bash "$Q" guard "$IMAGE" "$BCINITRD" "$Q01W/bootconfig-tail" "$TAIL_START" root
bash "$Q" expect-fail "$NEG" "$SLIM" "$Q01W/negative"

# 3) kdump：W 必须独立子目录（脚本会 rm -rf "$W/root"）；先存绝对路径
KDW="$Q01W/kdump-work"; KDOUT="$Q01W/kdump"
env IMAGE="$IMAGE" SRC_INITRD="$SLIM" CRASH_ARG=crashkernel=640M CRASH_SIZE_BYTES=671088640 \
    W="$KDW" OUT="$KDOUT" TIMEOUT=120 \
    bash kernel/power/scripts/qemu-kdump-crashkernel.sh

# 4) 逐臂复核（不以脚本退出码代替）：UTS、计数、注册、bootconfig、panic/oops
for f in "$Q01W"/root/*.log "$Q01W"/reserved/*.log "$Q01W"/separate/*.log "$Q01W"/retain/*.log \
         "$Q01W"/boundary/*.log "$Q01W"/bootconfig-tail/*.log "$Q01W"/negative/*.log; do
  echo "== $f"
  printf 'uts=%s\n' "$(grep -am1 -o 'Linux version [^ ]*' "$f" | cut -d' ' -f3)"
  printf 'refusal=%s using=%s registered=%s run_init=%s unpack_failed=%s panic_oops=%s\n' \
    "$(grep -ac 'refusing ramoops .*overlaps initrd pages' "$f")" \
    "$(grep -acE 'ramoops.*:? using 0x[0-9a-f]+@0x' "$f")" \
    "$(grep -ac 'pstore: Registered ramoops as persistent store backend' "$f")" \
    "$(grep -ac 'Run /init as init process' "$f")" \
    "$(grep -ac 'Initramfs unpacking failed' "$f")" \
    "$(grep -acE 'Kernel panic|Oops|Unable to handle' "$f")"
  case "$f" in
    */negative/*) grep -aq 'Initramfs unpacking failed: invalid magic' "$f" ;;
    *) if grep -aqE 'Kernel panic|Oops|Unable to handle|Initramfs unpacking failed' "$f"; then exit 1; fi
       if [[ "$f" == */separate/* ]]; then
         grep -aq 'Registered ramoops as persistent store backend' "$f"
       elif grep -aq 'Registered ramoops' "$f"; then exit 1; fi ;;
  esac
  if [[ "$f" == */bootconfig-tail/* ]]; then
    grep -am1 -E 'Load bootconfig: [1-9][0-9]* bytes [1-9][0-9]* nodes' "$f"
  fi
done
for f in "$KDOUT"/serial-*.log; do
  echo "== $f"
  grep -aE 'Linux version|QEMU-INIT=|QEMU-CRASHKERNEL=|QEMU-IOMEM-CRASH|QEMU-RESULT=' "$f"
done
