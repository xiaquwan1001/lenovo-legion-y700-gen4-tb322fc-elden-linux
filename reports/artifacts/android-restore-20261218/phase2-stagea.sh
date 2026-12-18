#!/bin/bash
# 第 6 步：set-active=a → EDL 校验 GPT/LUN → 重打 debug-adb 5 块 → 写 BCB --wipe_data → reset 进 recovery 双清。
set -u
cd /home/xuqianhui/y700-elden || exit 1
S=HA2EXB0E; export SER=$S
QDL=/home/xuqianhui/edl/qdl/build/qdl
LOADER=backup/official-rom-15.10.259/xbl_s_devprg_ns.melf
OUT=out/android-restore-20261218/phase2
DDIR=reports/artifacts/android-restore-20261218
LOG=$DDIR/phase2-stagea.log
DP=out/android-aslot-invest-20261218/debug-patch
mkdir -p "$OUT" "$DDIR"
exec > >(tee "$LOG") 2>&1
die() { echo "!! FAIL: $*"; exit 1; }
log() { echo "[$(date +%T)] $*"; }
echo "===== phase2 stageA start $(date -Is) ====="

# [0] preflight fastboot
timeout -k 5 15 fastboot -s "$S" getvar current-slot 2>&1 | grep -q 'current-slot:' || die "fastboot 无目标 $S"
timeout -k 5 15 fastboot -s "$S" getvar current-slot 2>&1 | head -1

# [1] set-active=a（复合动作：搬 GUID + 改 ACTIVE + 切 boot LUN 到 a）
log "fastboot --set-active=a"
timeout -k 5 30 fastboot -s "$S" --set-active=a 2>&1 | tail -3
CS=$(timeout -k 5 15 fastboot -s "$S" getvar current-slot 2>&1 | awk -F': ' '/current-slot:/{print $2}' | tr -d '\r\n ')
log "after set-active: current-slot=[$CS]"
[ "$CS" = "a" ] || die "current-slot=$CS != a"

# [2] 进 EDL
timeout -k 5 30 fastboot -s "$S" oem edl >/dev/null 2>&1 || log "oem edl rc=$?（可能已在 EDL）"
up=0; for i in $(seq 1 40); do sleep 2; lsusb -d 05c6:9008 >/dev/null 2>&1 && { up=1; break; }; done
[ "$up" = 1 ] || die "等不到 9008"
log "EDL up"

# [3] 读当前 LUN4 GPT 主表 6 扇区 + misc 头 16 KiB
timeout -k 10 180 "$QDL" -s ufs -R "$LOADER" \
  read "4/0+6" "$OUT/gpt4-primary-after-setactive.bin" \
  read "0/89992+4" "$OUT/misc-pre-16k.bin" 2>&1 | grep -E 'read .* successfully|ERR' || die "qdl read gpt/misc 失败"

python3 - "$OUT/gpt4-primary-after-setactive.bin" <<'PY' || exit 3
import struct,sys,uuid
b=open(sys.argv[1],'rb').read()
h=b[4096:4096+92]
assert h[:8]==b'EFI PART','no EFI PART'
nent,esz=struct.unpack_from('<II',h,80)
d={}
for i in range(nent):
    off=8192+i*esz; e=b[off:off+esz]
    if e[:16]==b'\0'*16: continue
    name=e[56:128].decode('utf-16-le').rstrip('\0')
    d[name]=(str(uuid.UUID(bytes_le=e[:16])), e[54])
for n in ['boot_a','abl_a','boot_b','abl_b','recovery_a','recovery_b']:
    if n in d: print(f"  {n}: attr=0x{d[n][1]:02x} type={d[n][0]}")
ok_a = d['boot_a'][0]!=d['abl_a'][0] and (d['boot_a'][1]&0x04)
ok_b = d['boot_b'][0]!=d['abl_b'][0]
print(f"  CHECK a_guid_pair_distinct+active={bool(ok_a)} b_guid_pair_distinct={bool(ok_b)}")
if not ok_a:
    print('FAIL: a 槽 GUID/ACTIVE 不一致，拒绝继续写'); sys.exit(3)
PY
[ $? = 0 ] || die "GPT a 槽校验失败（已留 EDL）"

# [4] 构造 BCB 4KiB: boot-recovery + "recovery\n--wipe_data\n"
python3 - "$OUT/bcb-wipe-data-4k.bin" <<'PY'
import sys
buf=bytearray(4096)
cmd=b'boot-recovery'
buf[0:len(cmd)]=cmd
rec=b'recovery\n--wipe_data\n'
buf[64:64+len(rec)]=rec
open(sys.argv[1],'wb').write(buf)
print('bcb size',len(buf),'command',cmd,'recovery',rec)
PY

# [5] 校验 5 个 debug 块当前值 = stock 原块，再写 + 读回
python3 - <<'PY' > "$OUT/debug-expected.tsv"
import hashlib
rows=[]
for line in open('out/android-aslot-invest-20261218/debug-patch/manifest.tsv').read().splitlines()[1:]:
    if not line.strip(): continue
    part,lb,fo,so,lba,fn=line.split('\t')
    with open('out/android-aslot-invest-20261218/super_stock_contig.img','rb') as f:
        f.seek(int(so)); old=f.read(4096)
    rows.append(f"{lba}\t{hashlib.sha256(old).hexdigest()}\t{fn}")
print('\n'.join(rows))
PY
ARGS=()
while IFS=$'\t' read -r lba sha fn; do
  [ -n "$lba" ] || continue
  ARGS+=(read "0/${lba}+1" "$OUT/dbg-pre-${lba}.bin")
  ARGS+=(write "0/${lba}" "$fn")
  ARGS+=(read "0/${lba}+1" "$OUT/dbg-rb-${lba}.bin")
done < "$OUT/debug-expected.tsv"
ARGS+=(write "0/89992" "$OUT/bcb-wipe-data-4k.bin")
ARGS+=(read "0/89992+1" "$OUT/bcb-rb-4k.bin")
timeout -k 15 300 "$QDL" -s ufs -R "$LOADER" "${ARGS[@]}" 2>&1 | grep -E 'write .* successfully|read .* successfully|ERR' | tail -30

ok=1
while IFS=$'\t' read -r lba sha fn; do
  [ -n "$lba" ] || continue
  gotold=$(sha256sum "$OUT/dbg-pre-${lba}.bin" | awk '{print $1}')
  if [ "$gotold" != "$sha" ]; then echo "FAIL pre block $lba sha=$gotold want=$sha"; ok=0; fi
  if cmp -s "$fn" "$OUT/dbg-rb-${lba}.bin"; then echo "OK debug readback lba $lba"; else echo "FAIL debug readback lba $lba"; ok=0; fi
done < "$OUT/debug-expected.tsv"
if cmp -s "$OUT/bcb-wipe-data-4k.bin" "$OUT/bcb-rb-4k.bin"; then echo "OK bcb readback"; else echo "FAIL bcb readback"; ok=0; fi
[ "$ok" = 1 ] || die "读回校验失败（已留 EDL，不 reset）"
echo "STAGEA_WRITES_OK"

# [6] reset → ABL 应进 recovery 执行 --wipe_data
log "qdl reset -> recovery --wipe_data"
timeout -k 10 120 "$QDL" -s ufs "$LOADER" reset 2>&1 | tail -2 || true
echo "===== phase2 stageA end $(date -Is) ====="
