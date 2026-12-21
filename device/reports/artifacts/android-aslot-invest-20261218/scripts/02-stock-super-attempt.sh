#!/bin/bash
# 安卓 a 槽专线 E-G（S3 基线）：从 fastboot 进 EDL，全量备份在机 v1 super，写原厂 super（14.54 GiB），
# 清 BCB，reset 观察 Android 首启。写面：super（覆盖）+ misc 头 4 KiB（清零，本来就 0）。
# 用法：scripts/device-lock.sh -w 1800 bash out/android-aslot-invest-20261218/02-stock-super-attempt.sh
set -u
cd /home/xuqianhui/y700-elden || exit 1
S=HA2EXB0E
export SER=$S
OUT=out/android-aslot-invest-20261218
BK=backup/android-aslot-invest-20261218
LOG=reports/artifacts/android-aslot-invest-20261218/stock-super-attempt.log
mkdir -p "$OUT/stock" "$BK/stock" "$(dirname "$LOG")"
exec > >(tee "$LOG") 2>&1
. scripts/lib-hosttools.sh; ensure_hosttools --quiet
. scripts/lib-fastboot.sh
ADB=${ADB_BIN:-adb}
QDL=/tmp/qdl-build/qdl
LOADER=backup/official-rom-15.10.259/xbl_s_devprg_ns.melf
IMG=$OUT/super_stock_contig.img
IMG_SHA=0c1b79630cec2c5819e5d96cecf17c93ed3110762d117f84fbd1035b8459c6e5
V1_SHA_HEAD512K=67ff7604e59f5b70343846572f492d1d0b405a914fda9e4d86a1982affc47479
LBA_SUPER=90504
NSECT_SUPER=3810446
LBA_MISC=89992
log() { echo "[$(date +%T)] $*"; }
wait_9008() { for i in $(seq 1 60); do sleep 2; lsusb -d 05c6:9008 >/dev/null 2>&1 && { echo "9008 up (${i}x2s)"; return 0; }; done; return 1; }

echo "===== E-G stock-super start $(date -Is) ====="
[ -x "$QDL" ] || { echo "!! no qdl $QDL"; exit 1; }
[ -f "$LOADER" ] || { echo "!! no loader $LOADER"; exit 1; }
[ "$(sha256sum "$IMG" | awk '{print $1}')" = "$IMG_SHA" ] || { echo "!! host super sha mismatch"; exit 1; }
echo "host super: $(stat -c%s "$IMG") B sha=$IMG_SHA"

echo "== [1] fastboot pre-state =="
fbdevices "$S" || { echo "!! 设备不在 fastboot（需用户按键）"; exit 2; }
fbx getvar current-slot; echo "$_FB_OUT"
CUR=$(printf '%s\n' "$_FB_OUT" | awk -F': ' '/current-slot/{print $2}' | tr -d ' \r')
echo "current-slot=$CUR"
[ "$CUR" = a ] || { echo "!! current-slot != a"; exit 3; }
for v in slot-unbootable:a slot-retry-count:a slot-successful:a; do fbx getvar "$v"; echo "$_FB_OUT"; done
fbx oem edl; echo "$_FB_OUT"
wait_9008 || { echo "!! 等不到 9008"; exit 4; }

echo "== [2] EDL 备份在机 v1 super / GPT / misc =="
timeout -k 15 900 "$QDL" -s ufs -R "$LOADER" \
  read "0/$LBA_SUPER+2171264" "$BK/stock/super_v1_prefill.img" \
  read "0/0+6" "$BK/stock/lun0-gpt-primary.bin" \
  read "4/0+6" "$BK/stock/lun4-gpt-primary.bin" \
  read "0/$LBA_MISC+1" "$BK/stock/misc-head4k.bin" 2>&1 | tail -12
ls -l "$BK/stock/"
head -c 524288 "$BK/stock/super_v1_prefill.img" | sha256sum
V1H=$(head -c 524288 "$BK/stock/super_v1_prefill.img" | sha256sum | awk '{print $1}')
[ "$V1H" = "$V1_SHA_HEAD512K" ] && echo "V1_SUPER_BACKUP_HEAD_OK" || echo "WARN: v1 super head sha != expected ($V1H)"
python3 - "$BK/stock/lun4-gpt-primary.bin" <<'PY'
import struct,sys,uuid
d=open(sys.argv[1],'rb').read(); sec=4096; h=d[sec:sec+92]
entlba,=struct.unpack_from('<Q',h,72); n,esz=struct.unpack_from('<II',h,80)
g={}; b6={}
for i in range(n):
 e=d[entlba*sec+i*esz:entlba*sec+(i+1)*esz]
 if len(e)<128 or e[:16]==b'\0'*16: continue
 name=e[56:128].decode('utf-16-le').rstrip('\0'); g[name]=str(uuid.UUID(bytes_le=e[:16])); b6[name]=e[54]
for s in 'ab':
 print(f"  boot_{s}={g.get('boot_'+s)} abl_{s}={g.get('abl_'+s)} equal={g.get('boot_'+s)==g.get('abl_'+s)} byte6=0x{b6.get('boot_'+s,0):02x}")
PY

echo "== [3] EDL 写原厂 super（$NSECT_SUPER sectors = 14.54 GiB）=="
timeout -k 20 1500 "$QDL" -s ufs -R "$LOADER" \
  write "0/$LBA_SUPER" "$IMG" \
  sha256 "0/$LBA_SUPER+$NSECT_SUPER" \
  read "0/$LBA_SUPER+4096" "$BK/stock/readback-head16m.bin" \
  read "0/$((LBA_SUPER+NSECT_SUPER-4096))+4096" "$BK/stock/readback-tail16m.bin" 2>&1 | tee "$BK/stock/qdl-write.log" | tail -15
DEV_SHA=$(grep -oE '^[0-9a-f]{64}$' "$BK/stock/qdl-write.log" | tail -1 || true)
echo "device sha256 = ${DEV_SHA:-none}"
echo "expect sha256 = $IMG_SHA"
head -c 16777216 "$IMG" > "$BK/stock/src-head16m.bin"
tail -c 16777216 "$IMG" > "$BK/stock/src-tail16m.bin"
if [ -n "$DEV_SHA" ] && [ "$DEV_SHA" = "$IMG_SHA" ]; then echo "SUPER_DEVICE_SHA_OK"; else echo "WARN: device sha mismatch"; fi
cmp -s "$BK/stock/readback-head16m.bin" "$BK/stock/src-head16m.bin" && echo "SUPER_HEAD16M_OK" || echo "FAIL: head16m mismatch"
cmp -s "$BK/stock/readback-tail16m.bin" "$BK/stock/src-tail16m.bin" && echo "SUPER_TAIL16M_OK" || echo "FAIL: tail16m mismatch"

echo "== [4] EDL 清 BCB（misc 头 4 KiB 零）+ 读回 =="
head -c 4096 /dev/zero > "$BK/stock/zero4k.bin"
timeout -k 10 120 "$QDL" -s ufs -R "$LOADER" \
  write "0/$LBA_MISC" "$BK/stock/zero4k.bin" \
  read "0/$LBA_MISC+1" "$BK/stock/misc-after.bin" 2>&1 | tail -5
sha256sum "$BK/stock/misc-after.bin"
cmp -s "$BK/stock/misc-after.bin" "$BK/stock/zero4k.bin" && echo "BCB_ZERO_OK" || echo "WARN: BCB readback not zero"

echo "== [5] EDL reset → 观察 Android 首启（≤600 s）=="
timeout -k 10 120 "$QDL" -s ufs "$LOADER" reset 2>&1 | tail -2 || true
T0=$(date +%s)
MODE=none; ADB_SEEN=0
while :; do
  EL=$(( $(date +%s) - T0 ))
  if [ "$EL" -ge 600 ]; then log "600s timeout"; MODE=timeout; break; fi
  ADBDEV=$(timeout -k 2 6 "$ADB" devices 2>/dev/null | awk 'NR>1 && NF{print $1":"$2}' | tr '\n' ' ')
  if [ "$ADB_SEEN" = 0 ] && printf '%s' "$ADBDEV" | grep -q "$S"; then ADB_SEEN=1; fi
  if [ "$ADB_SEEN" = 1 ]; then
    BC=$(timeout -k 2 8 "$ADB" -s "$S" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r\n ')
    VM=$(timeout -k 2 8 "$ADB" -s "$S" shell getprop ro.boot.veritymode 2>/dev/null | tr -d '\r\n ')
    echo "[$(date +%T)] +${EL}s ADB present [$ADBDEV] boot_completed=[$BC] veritymode=[$VM]" | tee -a "$OUT/stock/observe.log"
    if [ "$BC" = "1" ]; then MODE=android_booted; break; fi
  else
    if [ $((EL % 12)) -lt 4 ]; then
      echo "[$(date +%T)] +${EL}s adb=[$ADBDEV] usb=$(lsusb 2>/dev/null | grep -cE '05c6|18d1')" | tee -a "$OUT/stock/observe.log"
    fi
  fi
  sleep 4
done
echo "MODE=$MODE elapsed=$EL" | tee "$OUT/stock/result.txt"

if [ "$ADB_SEEN" = 1 ]; then
  echo "== [6] adb reachable: capture state =="
  timeout -k 2 10 "$ADB" -s "$S" shell 'getprop sys.boot_completed; getprop ro.build.version.incremental; getprop ro.boot.veritymode; getprop init.svc.bootanim; uptime' | tee "$OUT/stock/android-state.txt" 2>&1 || true
  timeout -k 2 10 "$ADB" -s "$S" shell 'dumpsys window | grep -m3 -E "mCurrentFocus|EnableScreen"; dumpsys activity activities | grep -m3 -E "ResumedActivity|mFocusedApp"' > "$OUT/stock/android-focus.txt" 2>&1 || true
  cat "$OUT/stock/android-focus.txt" 2>/dev/null | head -10
  timeout -k 5 30 "$ADB" -s "$S" logcat -d -b all > "$OUT/stock/android-logcat.txt" 2>&1 || true
  timeout -k 5 20 "$ADB" -s "$S" shell 'dmesg' > "$OUT/stock/android-dmesg.txt" 2>&1 || true
  grep -iE 'FATAL|ANR in|Preinstall|bootanim|avc: denied' "$OUT/stock/android-logcat.txt" 2>/dev/null | head -20
  timeout -k 5 20 "$ADB" -s "$S" shell getprop > "$OUT/stock/android-getprop.txt" 2>&1 || true
  [ "$MODE" = android_booted ] && echo "===== ANDROID_BOOTED =====" || echo "===== ADB_PRESENT_MODELESS ====="
else
  echo "!! adb never appeared in 600s; 需人工看屏/按键"
fi
echo "===== E-G end $(date -Is) MODE=$MODE ====="
