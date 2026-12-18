#!/bin/bash
# E-I 复位续：设备已在 EDL，写回 pre LUN4 GPT 双表（main 6 扇区切片）并 reset 回 Linux _b 核实。
set -u
cd /home/xuqianhui/y700-elden || exit 1
S=HA2EXB0E; export SER=$S
OUT=out/android-aslot-invest-20261218/e-i
PRE=backup/android-aslot-invest-20261218/pre
RD=backup/android-aslot-invest-20261218/e-i-reset-readback
LOG=reports/artifacts/android-aslot-invest-20261218/reset-ei-gpt.log
mkdir -p "$OUT/reset" "$RD" "$(dirname "$LOG")"
exec > >(tee "$LOG") 2>&1
. scripts/lib-hosttools.sh; ensure_hosttools --quiet
QDL=/tmp/qdl-build/qdl
LOADER=backup/official-rom-15.10.259/xbl_s_devprg_ns.melf
die() { echo "!! FAIL: $*"; exit 1; }
sh() { timeout -k 5 20 ssh -o BatchMode=yes -o ConnectTimeout=6 root@192.168.7.1 "$@"; }
SSHP="timeout -k 2 6 ssh -o BatchMode=yes -o ConnectTimeout=3 root@192.168.7.1 true"

echo "===== E-I reset-gpt start $(date -Is) ====="
lsusb -d 05c6:9008 >/dev/null 2>&1 || die "设备不在 EDL 9008"
head -c 24576 "$PRE/lun4-primary.bin" > "$OUT/reset/lun4-main.bin"
cp -f "$PRE/lun4-backup.bin" "$OUT/reset/lun4-backup.bin"
[ "$(stat -c%s "$OUT/reset/lun4-main.bin")" = 24576 ] || die "main size"
[ "$(stat -c%s "$OUT/reset/lun4-backup.bin")" = 20480 ] || die "backup size"

QDL="$QDL" LOADER="$LOADER" READDIR="$RD" \
  timeout -k 15 600 bash scripts/linux-gpt-apply.sh --lun 4 \
    --gpt "$OUT/reset/lun4-main.bin" --backup "$OUT/reset/lun4-backup.bin" --apply --reset
rc=$?
echo "gpt-apply rc=$rc"
[ "$rc" = 0 ] || die "GPT 写回失败"
cmp -s "$RD/gpt4-primary.bin" "$OUT/reset/lun4-main.bin" || die "gpt primary readback mismatch"
cmp -s "$RD/gpt4-backup.bin" "$OUT/reset/lun4-backup.bin" || die "gpt backup readback mismatch"
echo "GPT_RESTORE_READBACK_OK"

echo "== 等 Linux _b 回来（≤300 s）=="
t=0; up=0
while [ "$t" -lt 300 ]; do
  sleep 5; t=$((t+5))
  if $SSHP 2>/dev/null; then up=1; echo "ssh up after ${t}s"; break; fi
done
[ "$up" = 1 ] || die "Linux _b 未回来"
sh 'uname -r; cat /proc/sys/kernel/random/boot_id; cat /proc/cmdline | grep -o "androidboot.slot_suffix=[_ab]"; qbootctl -a; systemctl is-system-running; systemctl --failed --no-legend --no-pager | wc -l' | tee "$OUT/reset/linux-state.txt"
misc_sha=$(sh 'dd if=/dev/disk/by-partlabel/misc iflag=direct bs=4096 count=1 status=none 2>/dev/null | sha256sum' | awk '{print $1}')
echo "misc-head4k=$misc_sha"
timeout -k 5 20 scp -q -o BatchMode=yes scripts/slot-attr.py root@192.168.7.1:/tmp/ 2>/dev/null
sh 'python3 /tmp/slot-attr.py show | grep -E "boot_[ab] .*byte6"' | tee "$OUT/reset/slot-attr.txt"
sh 'dd if=/dev/sde iflag=direct bs=4096 skip=0 count=6 status=none 2>/dev/null' > "$OUT/reset/lun4-live-primary.bin" 2>/dev/null || true
cmp -s "$OUT/reset/lun4-live-primary.bin" "$OUT/reset/lun4-main.bin" && echo "LIVE_LUN4_PRIMARY_MATCH_PRE OK" || echo "WARN LIVE_LUN4_PRIMARY_DIFFERS"
echo "===== E-I reset-gpt end $(date -Is) ====="
