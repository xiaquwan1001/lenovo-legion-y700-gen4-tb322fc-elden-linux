#!/bin/bash
# E-I 完全复位（2026-12-18）：
#  1) fastboot --set-active=b（切回 b 槽）
#  2) EDL 把 06 脚本写过的 5 段按 pre 备份原样写回（含误写进 system_ext_a 的 r3/r4 两段）
#  3) 用 linux-gpt-apply 写回 pre LUN4 GPT 双表（恢复 boot_a retry=4/boot_b retry=7 active=b）
#  4) reset 回 Linux _b，核实健康/槽位/misc/属主
# 用法：scripts/device-lock.sh -w 1800 bash out/android-aslot-invest-20261218/07-reset-ei.sh
set -u
cd /home/xuqianhui/y700-elden || exit 1
S=HA2EXB0E; export SER=$S
OUT=out/android-aslot-invest-20261218/e-i
PRE=backup/android-aslot-invest-20261218/pre
RD=backup/android-aslot-invest-20261218/e-i-reset-readback
LOG=reports/artifacts/android-aslot-invest-20261218/reset-ei.log
mkdir -p "$OUT/reset" "$RD" "$(dirname "$LOG")"
exec > >(tee "$LOG") 2>&1
. scripts/lib-hosttools.sh; ensure_hosttools --quiet
. scripts/lib-fastboot.sh
QDL=/tmp/qdl-build/qdl
LOADER=backup/official-rom-15.10.259/xbl_s_devprg_ns.melf
die() { echo "!! FAIL: $*"; exit 1; }
sh() { timeout -k 5 20 ssh -o BatchMode=yes -o ConnectTimeout=6 root@192.168.7.1 "$@"; }
SSHP="timeout -k 2 6 ssh -o BatchMode=yes -o ConnectTimeout=3 root@192.168.7.1 true"
wait_9008() { for i in $(seq 1 60); do sleep 2; lsusb -d 05c6:9008 >/dev/null 2>&1 && { echo "9008 up (${i}x2s)"; return 0; }; done; return 1; }

echo "===== E-I reset start $(date -Is) ====="
[ -x "$QDL" ] || die "no qdl"
[ -f "$LOADER" ] || die "no loader"
for f in "$OUT/pre"/r*.bin; do [ -s "$f" ] || die "missing pre $f"; done
for f in "$PRE/lun4-primary.bin" "$PRE/lun4-backup.bin"; do [ -s "$f" ] || die "missing $f"; done
( cd "$OUT/pre" && sha256sum r*.bin > SHA256SUMS.txt && cat SHA256SUMS.txt )

echo "== [1] fastboot: set-active=b =="
fbdevices "$S" || die "设备不在 fastboot"
fbx getvar current-slot; echo "$_FB_OUT"
fbx --set-active=b || die "--set-active=b failed"
fbx getvar current-slot; echo "$_FB_OUT"
[ "$(printf '%s\n' "$_FB_OUT" | awk -F': ' '/current-slot/{print $2}' | tr -d ' \r')" = b ] || die "post current-slot != b"
fbx oem edl; echo "$_FB_OUT"
wait_9008 || die "等不到 9008"

echo "== [2] EDL 写回 pre 5 段（含 system_ext_a 修复块）=="
ARGS=()
while IFS=$'\t' read -r lba nblk fn sha; do
  [ -n "$lba" ] || continue
  b=$(basename "$fn")
  ARGS+=(write "0/${lba}" "$OUT/pre/${b}")
  ARGS+=(read "0/${lba}+${nblk}" "$RD/${b}")
done < "$OUT/patch/manifest.tsv"
ARGS+=(read "0/89992+1" "$RD/misc-head4k.bin")
timeout -k 20 900 "$QDL" -s ufs -R "$LOADER" "${ARGS[@]}" 2>&1 | tail -20
ok=1
while IFS=$'\t' read -r lba nblk fn sha; do
  [ -n "$lba" ] || continue
  b=$(basename "$fn")
  if cmp -s "$OUT/pre/$b" "$RD/$b"; then echo "OK restored $b ($nblk blocks @ LBA $lba)"; else echo "FAIL mismatch $b"; ok=0; fi
done < "$OUT/patch/manifest.tsv"
[ "$ok" = 1 ] || die "readback mismatch, 不 reset"
echo "MISC_HEAD4K_SHA=$(sha256sum "$RD/misc-head4k.bin" | awk '{print $1}')"
[ "$(sha256sum "$RD/misc-head4k.bin" | awk '{print $1}')" = "ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7" ] || echo "WARN misc head nonzero"

echo "== [3] 写回 pre LUN4 GPT 双表（active=b / retry 计数 / 主备 CRC）=="
QDL="$QDL" LOADER="$LOADER" READDIR="$RD" \
  timeout -k 15 600 bash scripts/linux-gpt-apply.sh --lun 4 \
    --gpt "$PRE/lun4-primary.bin" --backup "$PRE/lun4-backup.bin" --apply --reset
rc=$?
echo "gpt-apply rc=$rc"
[ "$rc" = 0 ] || die "GPT 写回失败"
cmp -s "$RD/gpt4-primary.bin" "$PRE/lun4-primary.bin" || die "gpt primary readback mismatch"
cmp -s "$RD/gpt4-backup.bin" "$PRE/lun4-backup.bin" || die "gpt backup readback mismatch"
echo "GPT_RESTORE_READBACK_OK"

echo "== [4] 等 Linux _b 回来（≤300 s）=="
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
cmp -s "$OUT/reset/lun4-live-primary.bin" "$PRE/lun4-primary.bin" && echo "LIVE_LUN4_PRIMARY_MATCH_PRE OK" || echo "WARN LIVE_LUN4_PRIMARY_DIFFERS"
echo "===== E-I reset end $(date -Is) ====="
