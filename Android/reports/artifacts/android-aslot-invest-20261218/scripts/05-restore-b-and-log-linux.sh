#!/bin/bash
# E-H 收尾：从 fastboot 进 EDL，写回 E-F pre 的 LUN4 GPT 双表（active=b、b 侧 GUID 合法），reset 回 Linux _b，
# 核实系统健康 + misc/槽位/分区 sha。不还原 super 的 5 块 debug 补丁（保留 adb 通道，pre 块已在 debug-patch/pre/）。
set -u
cd /home/xuqianhui/y700-elden || exit 1
S=HA2EXB0E; export SER=$S
OUT=out/android-aslot-invest-20261218/restore
PRE=backup/android-aslot-invest-20261218/pre
RD=backup/android-aslot-invest-20261218/restore-readback
LOG=reports/artifacts/android-aslot-invest-20261218/restore-to-linux.log
mkdir -p "$OUT" "$RD" "$(dirname "$LOG")"
exec > >(tee "$LOG") 2>&1
. scripts/lib-hosttools.sh; ensure_hosttools --quiet
. scripts/lib-fastboot.sh
QDL=/tmp/qdl-build/qdl
LOADER=backup/official-rom-15.10.259/xbl_s_devprg_ns.melf
SSH="timeout -k 5 25 ssh -o BatchMode=yes -o ConnectTimeout=8 -o ServerAliveInterval=5 -o ServerAliveCountMax=2 root@192.168.7.1"
SSHP="timeout -k 2 6 ssh -o BatchMode=yes -o ConnectTimeout=3 root@192.168.7.1 true"
die() { echo "!! FAIL: $*"; exit 1; }

echo "== restore start $(date -Is) =="
head -c 24576 "$PRE/lun4-primary.bin" > "$OUT/lun4-main.bin"
cp -f "$PRE/lun4-backup.bin" "$OUT/lun4-backup.bin"
sha256sum "$OUT/lun4-main.bin" "$OUT/lun4-backup.bin"
[ "$(stat -c%s "$OUT/lun4-main.bin")" = 24576 ] || die "main size"
[ "$(stat -c%s "$OUT/lun4-backup.bin")" = 20480 ] || die "backup size"

fbdevices "$S" || die "设备不在 fastboot"
fbx oem edl; echo "$_FB_OUT"
for i in $(seq 1 60); do sleep 2; lsusb -d 05c6:9008 >/dev/null 2>&1 && { echo "9008 up"; break; }; done
lsusb -d 05c6:9008 >/dev/null 2>&1 || die "等不到 9008"

QDL="$QDL" LOADER="$LOADER" READDIR="$RD" \
  timeout -k 15 600 bash scripts/linux-gpt-apply.sh --lun 4 \
    --gpt "$OUT/lun4-main.bin" --backup "$OUT/lun4-backup.bin" --apply --reset
rc=$?
echo "linux-gpt-apply rc=$rc"
[ "$rc" = 0 ] || die "GPT 写回失败"
cmp -s "$RD/gpt4-primary.bin" "$OUT/lun4-main.bin" || die "readback main mismatch"
cmp -s "$RD/gpt4-backup.bin" "$OUT/lun4-backup.bin" || die "readback backup mismatch"
echo "RESTORE_READBACK_MATCH OK"

echo "== 等 Linux _b 回来（≤240 s）=="
t=0; up=0
while [ "$t" -lt 240 ]; do
  sleep 5; t=$((t+5))
  if $SSHP 2>/dev/null; then up=1; echo "ssh up after ${t}s"; break; fi
done
[ "$up" = 1 ] || die "Linux _b 未回来"
$SSH 'uname -r; cat /proc/sys/kernel/random/boot_id; cat /proc/cmdline | grep -o "androidboot.slot_suffix=[_ab]"; qbootctl -a; systemctl --failed --no-legend --no-pager'
misc_sha=$($SSH 'dd if=/dev/disk/by-partlabel/misc iflag=direct bs=4096 count=1 2>/dev/null | sha256sum' | awk '{print $1}')
echo "misc-head4k = $misc_sha"
if [ "$misc_sha" != "ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7" ]; then
  echo "misc head 非零 → 清零"
  $SSH 'dd if=/dev/zero of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync 2>/dev/null; sync'
fi
$SSH 'dd if=/dev/sde iflag=direct bs=4096 skip=0 count=6 status=none' > "$OUT/final-lun4-primary.bin" 2>/dev/null
cmp -s "$OUT/final-lun4-primary.bin" "$OUT/lun4-main.bin" && echo "FINAL_LUN4_PRIMARY_MATCH OK" || echo "FINAL_LUN4_PRIMARY_MISMATCH"
timeout -k 5 25 scp -q -o BatchMode=yes -o ConnectTimeout=8 scripts/slot-attr.py scripts/partlun.py root@192.168.7.1:/tmp/ 2>/dev/null
$SSH 'python3 /tmp/slot-attr.py show | grep -E "boot_[ab] .*byte6"' 2>&1 | tee "$OUT/final-slot.txt"
$SSH 'systemctl is-system-running; systemctl --failed --no-legend --no-pager | wc -l' 2>&1
echo "== restore end $(date -Is) =="
