#!/bin/bash
# 安卓 a 槽 E-I：把 GSI (BP2A.250605.031.A3) 的完好 com.android.ondevicepersonalization.capex
# (version 360499999, 同 apex_pubkey b2bc5a28…) 换入 super 的 system_a ext4 文件系统。
# 做法：离线在 system_a.img 副本上用 debugfs rm+write 重建该文件（size 6 492 160，比原件 +8 块），
# 逐 4K 块 diff 出 5 段（共 1588 块 = 6.5 MB），从 Linux _b → fastboot → EDL 只写这 5 段。
# 写后读回逐段比对；reset 回 Linux _b；再 to-fastboot + --set-active=a 启动 Android a 槽观测。
# 用法：scripts/device-lock.sh -w 1800 bash out/android-aslot-invest-20261218/06-ei-odp-capex.sh
set -u
cd /home/xuqianhui/y700-elden || exit 1
S=HA2EXB0E; export SER=$S
OUT=out/android-aslot-invest-20261218/e-i
LOG=reports/artifacts/android-aslot-invest-20261218/ei-odp-capex.log
mkdir -p "$OUT/pre" "$OUT/rb" "$OUT/post" "$(dirname "$LOG")"
exec > >(tee "$LOG") 2>&1
. scripts/lib-hosttools.sh; ensure_hosttools --quiet
. scripts/lib-fastboot.sh
ADB=${ADB_BIN:-adb}
QDL=/tmp/qdl-build/qdl
LOADER=backup/official-rom-15.10.259/xbl_s_devprg_ns.melf
die() { echo "!! FAIL: $*"; exit 1; }
log() { echo "[$(date +%T)] $*"; }
sh() { timeout -k 5 20 ssh -o BatchMode=yes -o ConnectTimeout=6 root@192.168.7.1 "$@"; }
SSHP="timeout -k 2 6 ssh -o BatchMode=yes -o ConnectTimeout=3 root@192.168.7.1 true"
wait_9008() { for i in $(seq 1 60); do sleep 2; lsusb -d 05c6:9008 >/dev/null 2>&1 && { echo "9008 up (${i}x2s)"; return 0; }; done; return 1; }
wait_linux() { # $1=timeout_s
  local t=0; while [ "$t" -lt "$1" ]; do sleep 5; t=$((t+5)); if $SSHP 2>/dev/null; then echo "linux up after ${t}s"; return 0; fi; done; return 1; }

echo "===== E-I odp-capex start $(date -Is) ====="
[ -x "$QDL" ] || die "no qdl $QDL"
[ -f "$LOADER" ] || die "no loader"
[ "$(sha256sum "$OUT/patch/r2_lba344850_1576blk.bin" | awk '{print $1}')" = "274f6e52210b8f17b7a23c4f50c456c2c866da9ff9b264364cf2abb7699d3a7f" ] || die "patch r2 sha mismatch"
[ "$(sha256sum "$OUT/gsi_odp.capex" | awk '{print $1}')" = "b3dfad96a3685ee61d067042fc92b571f3cf94884f788fa76ec9e24dfc792a63" ] || die "gsi capex sha mismatch"

echo "== [1] pre-state =="
if $SSHP 2>/dev/null; then
  PRE_BOOTID=$(sh 'cat /proc/sys/kernel/random/boot_id' | tr -d '\r\n ')
  echo "pre_bootid=$PRE_BOOTID"
  sh 'uname -r; cat /proc/cmdline | grep -o "androidboot.slot_suffix=[_ab]"; qbootctl -a; systemctl is-system-running; systemctl --failed --no-legend --no-pager | wc -l' | tee "$OUT/pre/linux-state.txt"
  sh 'dd if=/dev/disk/by-partlabel/misc iflag=direct bs=4096 count=1 status=none 2>/dev/null | sha256sum' | tee "$OUT/pre/misc-head4k.sha"
else
  echo "!! Linux 不在线；检查 fastboot/EDL"
  lsusb -d 05c6:9008 >/dev/null 2>&1 || { fbdevices "$S" && echo "fastboot present" || die "device unreachable"; }
fi

echo "== [2] 若在 Linux 则先软进 fastboot，再 fastboot oem edl =="
if lsusb -d 05c6:9008 >/dev/null 2>&1; then
  echo "already in EDL 9008"
else
  if $SSHP 2>/dev/null; then
    timeout -k 5 150 bash scripts/to-fastboot.sh || die "to-fastboot failed"
    t=0; while [ "$t" -lt 60 ]; do sleep 3; t=$((t+3)); fbdevices "$S" && break; done
  fi
  fbdevices "$S" || die "fastboot 未上线"
  fbx oem edl; echo "$_FB_OUT"
  wait_9008 || die "等不到 9008"
fi

echo "== [3] EDL 备份原 5 段 → 写入新 5 段 → 读回 =="
ARGS=()
while IFS=$'\t' read -r lba nblk fn sha; do
  [ -n "$lba" ] || continue
  b=$(basename "$fn")
  fn="out/android-aslot-invest-20261218/$fn"
  ARGS+=(read "0/${lba}+${nblk}" "$OUT/pre/${b}")
  ARGS+=(write "0/${lba}" "$fn")
  ARGS+=(read "0/${lba}+${nblk}" "$OUT/rb/${b}")
done < "$OUT/patch/manifest.tsv"
timeout -k 20 900 "$QDL" -s ufs -R "$LOADER" "${ARGS[@]}" 2>&1 | tail -20
ok=1
while IFS=$'\t' read -r lba nblk fn sha; do
  [ -n "$lba" ] || continue
  fn="out/android-aslot-invest-20261218/$fn"
  b=$(basename "$fn"); rb="$OUT/rb/$b"
  if [ ! -s "$rb" ]; then echo "FAIL missing readback $rb"; ok=0; continue; fi
  if cmp -s "$fn" "$rb"; then echo "OK readback $b ($nblk blocks @ LBA $lba)"; else echo "FAIL readback mismatch $b"; ok=0; fi
done < "$OUT/patch/manifest.tsv"
[ "$ok" = 1 ] || { echo "!! readback failed, 不 reset（设备留 EDL）"; exit 5; }
echo "EI_PATCH_READBACK_OK (1588 blocks = 6 504 448 B)"

echo "== [4] EDL reset → 等回 Linux _b =="
timeout -k 10 120 "$QDL" -s ufs "$LOADER" reset 2>&1 | tail -2 || true
wait_linux 300 || die "Linux _b 未回来（先查设备态，勿自行连续试错）"
sh 'cat /proc/sys/kernel/random/boot_id; uname -r; qbootctl -a; systemctl is-system-running; systemctl --failed --no-legend --no-pager | wc -l' | tee "$OUT/post/linux-after-write.txt"
sh 'dd if=/dev/disk/by-partlabel/misc iflag=direct bs=4096 count=1 status=none 2>/dev/null | sha256sum' | tee "$OUT/post/misc-after-write.sha"

echo "== [5] to-fastboot → --set-active=a → reboot 观测 Android a 槽（≤360 s）=="
timeout -k 5 150 bash scripts/to-fastboot.sh || die "to-fastboot failed (2)"
t=0; while [ "$t" -lt 60 ]; do sleep 3; t=$((t+3)); fbdevices "$S" && break; done
fbdevices "$S" || die "fastboot 未上线 (2)"
fbx getvar current-slot; echo "$_FB_OUT"
fbx --set-active=a || die "--set-active=a failed"
fbx getvar current-slot; echo "$_FB_OUT"
fbx reboot || true
T0=$(date +%s); MODE=none; ADB_SEEN=0
while :; do
  EL=$(( $(date +%s) - T0 ))
  if [ "$EL" -ge 360 ]; then MODE=timeout; break; fi
  ADBDEV=$(timeout -k 2 6 "$ADB" devices 2>/dev/null | awk 'NR>1 && NF{print $1":"$2}' | tr '\n' ' ')
  if [ "$ADB_SEEN" = 0 ] && printf '%s' "$ADBDEV" | grep -q "$S"; then ADB_SEEN=1; log "adb present at +${EL}s"; fi
  if [ "$ADB_SEEN" = 1 ]; then
    BC=$(timeout -k 2 8 "$ADB" -s "$S" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r\n ')
    if [ $((EL % 12)) -lt 4 ]; then echo "[$(date +%T)] +${EL}s boot_completed=[$BC]" | tee -a "$OUT/post/observe.log"; fi
    if [ "$BC" = "1" ]; then MODE=android; break; fi
  else
    if $SSHP 2>/dev/null; then
      BD=$(sh 'cat /proc/sys/kernel/random/boot_id' | tr -d '\r\n ')
      if [ -n "$BD" ]; then MODE=linux_fallback; log "Linux fallback at +${EL}s boot_id=$BD"; break; fi
    fi
    if [ $((EL % 12)) -lt 4 ]; then echo "[$(date +%T)] +${EL}s adb=[$ADBDEV]" | tee -a "$OUT/post/observe.log"; fi
  fi
  sleep 4
done
echo "MODE=$MODE elapsed=$EL" | tee "$OUT/post/result.txt"
if [ "$MODE" = android ]; then
  echo "== [6] Android a 槽启动成功，抓验收 =="
  timeout -k 2 10 "$ADB" -s "$S" shell 'getprop sys.boot_completed; getprop init.svc.zygote; getprop init.svc.surfaceflinger; getprop init.svc.bootanim; getprop ro.boot.slot_suffix; getprop ro.boot.veritymode; uptime' | tee "$OUT/post/android-state.txt" 2>&1 || true
  timeout -k 2 10 "$ADB" -s "$S" shell 'ls -la /apex/com.android.ondevicepersonalization 2>&1; ps -A | grep -E "system_server|zygote" ' > "$OUT/post/android-apex-ps.txt" 2>&1 || true
  timeout -k 5 30 "$ADB" -s "$S" logcat -d -b all > "$OUT/post/android-logcat.txt" 2>&1 || true
  echo "-- errors --"
  grep -iE 'FATAL EXCEPTION|System zygote died|NoClassDefFoundError|Unexpected component count' "$OUT/post/android-logcat.txt" | head -10
else
  echo "!! MODE=$MODE（未达 boot_completed=1）"
  if $SSHP 2>/dev/null; then sh 'cat /proc/sys/kernel/random/boot_id; qbootctl -a; python3 /tmp/slot-attr.py show 2>/dev/null | grep -E "boot_[ab] .*byte6"' | tee "$OUT/post/post-fallback.txt"; fi
fi
echo "===== E-I odp-capex end $(date -Is) MODE=$MODE ====="
