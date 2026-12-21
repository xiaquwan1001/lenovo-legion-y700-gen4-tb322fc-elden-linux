#!/bin/bash
# 安卓 a 槽专线调查 E-F：按 rawdump 里的两条崩溃原因做一次「修复后启动」验证。
#   (1) metadata f2fs root inode 损坏（Failed to read root inode）→ 写回原厂 metadata（a735fbc7）
#   (2) vbmeta_a 原厂 flags=0 ⇒ const vbmeta_system_a hashtree 期望 11.25GiB system，而 v1 slim super 的
#       system_a 只有 5296MiB ⇒ dm-verity "Hash device is too small (-E2BIG)" → 写回 11-18 成功态用过的
#       自签 flags=1 vbmeta（419e01ac）
# 然后走 fastboot --set-active=a（搬 type GUID，ABL 才认 a 槽）→ 启动观测（adb 优先；失败等 Linux _b 回落）。
# 写面：metadata、vbmeta_a、LUN4 GPT（--set-active=a）；全部有 pre 备份、失败后逐字节还原。
# 用法：scripts/device-lock.sh -w 1800 bash out/android-aslot-invest-20261218/01-fix-attempt.sh
set -u
cd /home/xuqianhui/y700-elden || exit 1
S=HA2EXB0E
export SER=$S
OUT=out/android-aslot-invest-20261218
BK=backup/android-aslot-invest-20261218
LOG=reports/artifacts/android-aslot-invest-20261218/fix-attempt.log
mkdir -p "$OUT/post" "$BK/pre" "$(dirname "$LOG")"
exec > >(tee "$LOG") 2>&1
. scripts/lib-hosttools.sh; ensure_hosttools --quiet
. scripts/lib-fastboot.sh
ADB=${ADB_BIN:-adb}
SSH="timeout -k 5 25 ssh -o BatchMode=yes -o ConnectTimeout=8 -o ServerAliveInterval=5 -o ServerAliveCountMax=2 root@192.168.7.1"
SSHP="timeout -k 2 6 ssh -o BatchMode=yes -o ConnectTimeout=3 root@192.168.7.1 true"
die() { echo "!! FAIL: $*"; exit 1; }
log() { echo "[$(date +%T)] $*"; }
sh() { timeout -k 5 20 ssh -o BatchMode=yes -o ConnectTimeout=6 root@192.168.7.1 "$@"; }

METADATA_FIX=out/android-aslot-invest-20261218/metadata_fix_64m.img
METADATA_FIX_SHA=29b7be672520d864c77a40dad29bebc3c46f7bac7f038f1d46fc04a07f0b9bf5
VBMETA_FIX=out/android-root-20261119/revert/vbmeta_a_flags1_selfsigned_20261118.img
VBMETA_FIX_SHA=419e01ac8af7345e69a0f7f43d0e08a71079e912c9add92a5748cf1876716f31
VBMETA_STOCK=backup/official-rom-15.10.259/vbmeta.img
VBMETA_STOCK_SHA=55929c1580d437ad9d5f43e897c37f0d6aa1f1469ffb8ede5928f4b43387f387
METADATA_PRE=$BK/pre/metadata-pre.img

echo "===== E-F fix-attempt start $(date -Is) ====="
echo "-- sha host fix artifacts --"
sha256sum "$METADATA_FIX" "$VBMETA_FIX" "$VBMETA_STOCK"
[ "$(sha256sum "$METADATA_FIX" | awk '{print $1}')" = "$METADATA_FIX_SHA" ] || die "metadata fix sha mismatch"
[ "$(sha256sum "$VBMETA_FIX" | awk '{print $1}')" = "$VBMETA_FIX_SHA" ] || die "vbmeta fix sha mismatch"
[ "$(sha256sum "$VBMETA_STOCK" | awk '{print $1}')" = "$VBMETA_STOCK_SHA" ] || die "vbmeta stock sha mismatch"

echo "== [1] pre baseline / backup =="
PRE_BOOTID=$(sh 'cat /proc/sys/kernel/random/boot_id' | tr -d '\r\n ')
echo "pre_bootid=$PRE_BOOTID"
sh 'uname -r; cat /proc/sys/kernel/random/boot_id; qbootctl -a; qbootctl' > "$BK/pre/state.txt" 2>&1
cat "$BK/pre/state.txt"
timeout -k 5 20 scp -q -o BatchMode=yes scripts/slot-attr.py scripts/partlun.py root@192.168.7.1:/tmp/ 2>/dev/null
sh 'python3 /tmp/slot-attr.py show' > "$BK/pre/slot-attr.txt" 2>&1
grep -E 'boot_[ab] |byte6' "$BK/pre/slot-attr.txt" | head
sh 'dd if=/dev/sde iflag=direct bs=4096 skip=0 count=34 status=none' > "$BK/pre/lun4-primary.bin" 2>/dev/null
sh 'dd if=/dev/sde iflag=direct bs=4096 skip=1048571 count=5 status=none' > "$BK/pre/lun4-backup.bin" 2>/dev/null
sh 'dd if=/dev/disk/by-partlabel/misc iflag=direct bs=4096 count=1 status=none' > "$BK/pre/misc-head4k.bin" 2>/dev/null
sh 'dd if=/dev/disk/by-partlabel/vbmeta_a iflag=direct bs=4096 count=16 status=none' > "$BK/pre/vbmeta_a.bin" 2>/dev/null
[ -f "$METADATA_PRE" ] || timeout -k 5 90 ssh -o BatchMode=yes root@192.168.7.1 'dd if=/dev/disk/by-partlabel/metadata iflag=direct bs=1M status=none 2>/dev/null' > "$METADATA_PRE"
( cd "$BK/pre" && sha256sum lun4-primary.bin lun4-backup.bin misc-head4k.bin vbmeta_a.bin metadata-pre.img > SHA256SUMS.txt )
cat "$BK/pre/SHA256SUMS.txt"
for p in boot_a boot_b vbmeta_a metadata super; do
  printf '%-12s ' "$p"
  if [ "$p" = super ]; then sh 'dd if=/dev/disk/by-partlabel/super iflag=direct bs=4096 count=128 status=none 2>/dev/null | sha256sum'; else sh "dd if=/dev/disk/by-partlabel/$p iflag=direct bs=1M 2>/dev/null | sha256sum"; fi
done | tee "$BK/pre/key-sha.txt"
sh 'qbootctl -a' | grep -q '_b' || die "pre active slot != _b"

echo "== [2] write fixes: metadata <- stock, vbmeta_a <- flags1 selfsigned =="
timeout -k 5 120 ssh -o BatchMode=yes -o ConnectTimeout=6 root@192.168.7.1 'dd of=/dev/disk/by-partlabel/metadata bs=1M conv=fsync status=none; echo dd_meta_rc=$?' < "$METADATA_FIX"
timeout -k 5 60 ssh -o BatchMode=yes -o ConnectTimeout=6 root@192.168.7.1 'dd of=/dev/disk/by-partlabel/vbmeta_a bs=4096 conv=fsync status=none; echo dd_vbmeta_rc=$?' < "$VBMETA_FIX"
sh 'dd if=/dev/disk/by-partlabel/metadata iflag=direct bs=1M 2>/dev/null | sha256sum' | tee "$OUT/post/metadata-readback.sha"
sh 'dd if=/dev/disk/by-partlabel/vbmeta_a iflag=direct bs=4096 count=16 2>/dev/null | sha256sum' | tee "$OUT/post/vbmeta_a-readback.sha"
sh 'dd if=/dev/disk/by-partlabel/metadata iflag=direct bs=1M 2>/dev/null | sha256sum' | grep -q "$METADATA_FIX_SHA" || die "metadata readback mismatch"
sh 'dd if=/dev/disk/by-partlabel/vbmeta_a iflag=direct bs=4096 count=16 2>/dev/null | sha256sum' | grep -q "$VBMETA_FIX_SHA" || die "vbmeta_a readback mismatch"
echo "fixes written & readback OK"

echo "== [3] Linux -> fastboot (soft) =="
timeout -k 5 150 bash scripts/to-fastboot.sh || die "to-fastboot failed"
t=0; while [ "$t" -lt 60 ]; do sleep 3; t=$((t+3)); fbdevices "$S" && break; done
fbdevices "$S" || die "fastboot 未上线"
fbx getvar current-slot; echo "$_FB_OUT"
[ "$(printf '%s\n' "$_FB_OUT" | awk -F': ' '/current-slot/{print $2}' | tr -d ' \r')" = b ] || die "pre current-slot != b"
echo "== [4] fastboot --set-active=a =="
fbx --set-active=a || die "--set-active=a failed"
echo "$_FB_OUT"
fbx getvar current-slot; echo "$_FB_OUT"
[ "$(printf '%s\n' "$_FB_OUT" | awk -F': ' '/current-slot/{print $2}' | tr -d ' \r')" = a ] || die "post current-slot != a"
fbx getvar slot-unbootable:a; echo "$_FB_OUT"
fbx getvar slot-retry-count:a; echo "$_FB_OUT"
fbx getvar slot-successful:a; echo "$_FB_OUT"
echo "== [5] fastboot reboot -> a slot =="
fbx reboot || echo "reboot rc=$? (expected maybe nonzero)"
T0=$(date +%s)
log "reboot issued; observing adb / ssh fallback <= 300 s"

MODE=none
ADB_SEEN=0
while :; do
  EL=$(( $(date +%s) - T0 ))
  if [ "$EL" -ge 300 ]; then log "300s timeout"; MODE=timeout; break; fi
  ADBDEV=$(timeout -k 2 6 "$ADB" devices 2>/dev/null | awk 'NR>1 && NF{print $1":"$2}' | tr '\n' ' ')
  if [ "$ADB_SEEN" = 0 ] && printf '%s' "$ADBDEV" | grep -q "$S"; then ADB_SEEN=1; fi
  if [ "$ADB_SEEN" = 1 ]; then
    BC=$(timeout -k 2 8 "$ADB" -s "$S" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r\n ')
    FULL=$(timeout -k 2 8 "$ADB" -s "$S" shell getprop ro.boot.veritymode 2>/dev/null | tr -d '\r\n ')
    echo "[$(date +%T)] +${EL}s ADB $S present boot_completed=[$BC] veritymode=[$FULL] adb=[$ADBDEV]" | tee -a "$OUT/post/observe.log"
    if [ "$BC" = "1" ]; then MODE=android; break; fi
    if [ "$EL" -gt 240 ]; then MODE=adb_stuck; break; fi
  else
    if $SSHP 2>/dev/null; then
      BD=$(sh 'cat /proc/sys/kernel/random/boot_id' | tr -d '\r\n ')
      if [ -n "$BD" ] && [ "$BD" != "$PRE_BOOTID" ]; then MODE=linux_fallback; log "Linux _b fallback at +${EL}s new boot_id=$BD"; break; fi
    fi
    if [ $((EL % 12)) -lt 4 ]; then
      echo "[$(date +%T)] +${EL}s adb=[$ADBDEV] usb=$(lsusb 2>/dev/null | grep -cE '05c6|18d1')" | tee -a "$OUT/post/observe.log"
    fi
  fi
  sleep 4
done
echo "MODE=$MODE elapsed=$EL" | tee "$OUT/post/result.txt"

if [ "$MODE" = android ] || [ "$MODE" = adb_stuck ]; then
  echo "== [6a] adb reachable: capture Android state =="
  timeout -k 2 10 "$ADB" -s "$S" shell getprop > "$OUT/post/android-getprop.txt" 2>&1 || true
  timeout -k 2 10 "$ADB" -s "$S" shell 'cat /proc/cmdline; echo ---; cat /proc/mounts; echo ---; df -h; echo ---; getprop sys.boot_completed' > "$OUT/post/android-cmd.txt" 2>&1 || true
  timeout -k 5 30 "$ADB" -s "$S" shell 'dmesg' > "$OUT/post/android-dmesg.txt" 2>&1 || true
  timeout -k 5 30 "$ADB" -s "$S" logcat -d -b all > "$OUT/post/android-logcat.txt" 2>&1 || true
  timeout -k 2 10 "$ADB" -s "$S" shell getprop sys.boot_completed
  timeout -k 2 10 "$ADB" -s "$S" shell getprop ro.boot.veritymode
  echo "-- tail cmd --"; tail -40 "$OUT/post/android-cmd.txt"
  echo "-- logcat error summary --"; grep -iE 'FATAL|crash|ANR|avc: denied|preinstall|bootanim' "$OUT/post/android-logcat.txt" | head -20
  echo "## ANDROID_SIDE (not restoring)"
  exit 0
fi

if [ "$MODE" = linux_fallback ]; then
  echo "== [6b] fallback Linux _b: capture fresh rawdump/logfs/state =="
  timeout -k 5 90 ssh -o BatchMode=yes root@192.168.7.1 'dd if=/dev/disk/by-partlabel/rawdump iflag=direct bs=1M status=none 2>/dev/null' > "$OUT/post/rawdump-after.bin"
  sha256sum "$OUT/post/rawdump-after.bin" | tee "$OUT/post/rawdump-after.sha"
  echo "rawdump pre:  $(awk '{print $1}' out/android-aslot-invest-20261218/rawdump-before.sha256)"
  echo "rawdump post: $(awk '{print $1}' "$OUT/post/rawdump-after.sha")"
  if cmp -s out/android-aslot-invest-20261218/rawdump.bin "$OUT/post/rawdump-after.bin"; then echo "RAWMDUMP_UNCHANGED"; else echo "RAWMDUMP_CHANGED(new crash dump)"; fi
  strings -n 6 "$OUT/post/rawdump-after.bin" > "$OUT/post/rawdump-after.strings.txt"
  grep -aiE 'Failed to read root inode|Hash device is too small|Kernel panic|device-mapper: table|F2FS-fs' "$OUT/post/rawdump-after.strings.txt" | head -20 | tee "$OUT/post/rawdump-after-keylines.txt"
  sh 'cat /proc/sys/kernel/random/boot_id; uname -r; qbootctl -a; qbootctl; cat /proc/cmdline' > "$OUT/post/post-linux-state.txt" 2>&1
  cat "$OUT/post/post-linux-state.txt"
  sh 'python3 /tmp/slot-attr.py show' > "$OUT/post/post-slot-attr.txt" 2>&1
  grep -E 'boot_[ab] |byte6' "$OUT/post/post-slot-attr.txt" | head -5
  sh 'dd if=/dev/disk/by-partlabel/misc iflag=direct bs=4096 count=1 status=none' > "$OUT/post/post-misc-head4k.bin" 2>/dev/null
  sha256sum "$OUT/post/post-misc-head4k.bin"
  sh 'dd if=/dev/disk/by-partlabel/logfs iflag=direct bs=4096 count=16 2>/dev/null' > "$OUT/post/post-logfs-seg0.bin" 2>/dev/null
  strings -n 5 "$OUT/post/post-logfs-seg0.bin" | grep -aE 'Booting from slot|Booting Into|Recovery:|Fastboot=' | head -10
  sh 'dd if=/dev/sde iflag=direct bs=4096 skip=0 count=34 status=none' > "$OUT/post/post-lun4-primary.bin" 2>/dev/null
  cmp -s "$OUT/post/post-lun4-primary.bin" "$BK/pre/lun4-primary.bin" && echo "LUN4_PRIMARY_MATCH_PRE" || echo "LUN4_PRIMARY_DIFFERS_FROM_PRE"
else
  echo "!! MODE=$MODE — 不做自动写回，先保留现状供人工/下一轮查看" | tee -a "$OUT/post/result.txt"
fi

echo "== [7] restore pre state (vbmeta_a stock + metadata pre) =="
sh 'dd if=/dev/disk/by-partlabel/vbmeta_a iflag=direct bs=4096 count=16 status=none 2>/dev/null | sha256sum' | tee "$OUT/post/restore-pre-vbmeta.sha"
timeout -k 5 60 ssh -o BatchMode=yes -o ConnectTimeout=6 root@192.168.7.1 'dd of=/dev/disk/by-partlabel/vbmeta_a bs=4096 conv=fsync status=none; echo rc=$?' < "$VBMETA_STOCK"
timeout -k 5 120 ssh -o BatchMode=yes -o ConnectTimeout=6 root@192.168.7.1 'dd of=/dev/disk/by-partlabel/metadata bs=1M conv=fsync status=none; echo rc=$?' < "$METADATA_PRE"
sh 'dd if=/dev/disk/by-partlabel/vbmeta_a iflag=direct bs=4096 count=16 2>/dev/null | sha256sum' | tee "$OUT/post/final-vbmeta.sha"
sh 'dd if=/dev/disk/by-partlabel/metadata iflag=direct bs=1M 2>/dev/null | sha256sum' | tee "$OUT/post/final-metadata.sha"
for p in boot_a boot_b vbmeta_a metadata; do
  printf 'final %-12s ' "$p"; sh "dd if=/dev/disk/by-partlabel/$p iflag=direct bs=1M 2>/dev/null | sha256sum"
done | tee "$OUT/post/final-key-sha.txt"
sh 'qbootctl -a; qbootctl; systemctl --failed --no-legend || true' > "$OUT/post/final-state.txt" 2>&1
cat "$OUT/post/final-state.txt"
echo "===== E-F end $(date -Is) MODE=$MODE ====="
