#!/bin/bash
# 标准安卓恢复第 3 步：在原厂全量线刷 + fastboot -w 后，
# 写入已备好的完好 capex 5 段补丁（out/android-aslot-invest-20261218/e-i/patch），reset 并观测 a 槽启动。
set -u
cd /home/xuqianhui/y700-elden || exit 1
S=HA2EXB0E
QDL=/home/xuqianhui/edl/qdl/build/qdl
LOADER=backup/official-rom-15.10.259/xbl_s_devprg_ns.melf
BASE=out/android-aslot-invest-20261218
PRE=out/android-restore-20261218/e-i-pre
RB=out/android-restore-20261218/e-i-rb
LOG=reports/artifacts/android-restore-20261218/e-i-patch-observe.log
mkdir -p "$PRE" "$RB" "$(dirname "$LOG")"
exec > >(tee "$LOG") 2>&1
die() { echo "!! FAIL: $*"; exit 1; }
log() { echo "[$(date +%T)] $*"; }
echo "===== E-I patch + observe start $(date -Is) ====="
# 入口：fastboot 或 EDL
if lsusb -d 05c6:9008 >/dev/null 2>&1; then
  log "already EDL"
else
  timeout -k 3 10 fastboot -s "$S" getvar current-slot 2>&1 | head -1 || die "not fastboot"
  timeout -k 5 30 fastboot -s "$S" oem edl >/dev/null 2>&1 || die "fastboot oem edl failed"
  ok=0; for i in $(seq 1 30); do sleep 2; lsusb -d 05c6:9008 >/dev/null 2>&1 && { ok=1; break; }; done
  [ "$ok" = 1 ] || die "wait 9008 timeout"
  log "EDL up"
fi
# 校验补丁与 manifest
while IFS=$'\t' read -r lba nblk fn sha; do
  [ -n "${lba:-}" ] || continue
  p="$BASE/$fn"
  [ -f "$p" ] || die "missing patch $p"
  got=$(sha256sum "$p" | awk '{print $1}')
  [ "$got" = "$sha" ] || die "sha mismatch $p got=$got want=$sha"
done < "$BASE/e-i/patch/manifest.tsv"
# 一段 EDL 会话：先读 pre 5 段，再写 5 段，再读回 5 段
ARGS=()
while IFS=$'\t' read -r lba nblk fn sha; do
  [ -n "${lba:-}" ] || continue
  b=$(basename "$fn"); p="$BASE/$fn"
  ARGS+=(read "0/${lba}+${nblk}" "$PRE/$b")
  ARGS+=(write "0/${lba}" "$p")
  ARGS+=(read "0/${lba}+${nblk}" "$RB/$b")
done < "$BASE/e-i/patch/manifest.tsv"
timeout -k 20 900 "$QDL" -s ufs -R "$LOADER" "${ARGS[@]}" 2>&1 | tail -30
ok=1
while IFS=$'\t' read -r lba nblk fn sha; do
  [ -n "${lba:-}" ] || continue
  b=$(basename "$fn"); p="$BASE/$fn"; rb="$RB/$b"
  [ -s "$rb" ] || { echo "FAIL missing readback $rb"; ok=0; continue; }
  if cmp -s "$p" "$rb"; then echo "OK readback $b ($nblk blocks @ LBA $lba)"; else echo "FAIL readback mismatch $b"; ok=0; fi
done < "$BASE/e-i/patch/manifest.tsv"
[ "$ok" = 1 ] || die "readback verification failed; leave device in EDL"
echo "EI_PATCH_READBACK_OK (1588 blocks = 6 504 448 B)"
# reset
timeout -k 10 120 "$QDL" -s ufs "$LOADER" reset 2>&1 | tail -2 || true
log "reset sent; observing boot up to 420s"
T0=$(date +%s); MODE=timeout; LAST=""
while :; do
  EL=$(( $(date +%s) - T0 ))
  [ "$EL" -ge 420 ] && break
  ADB=$(timeout -k 2 5 adb devices 2>/dev/null | awk -v s="$S" '$1==s{print $2}' | head -1)
  if [ "$ADB" = "device" ]; then
    BC=$(timeout -k 2 8 adb -s "$S" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r\n ')
    ZY=$(timeout -k 2 8 adb -s "$S" shell getprop init.svc.zygote 2>/dev/null | tr -d '\r\n ')
    CUR="adb=$ADB boot_completed=[$BC] zygote=[$ZY]"
    if [ "$CUR" != "$LAST" ]; then log "+${EL}s $CUR"; LAST="$CUR"; fi
    if [ "$BC" = "1" ]; then MODE=android; break; fi
  else
    SSHP=$(timeout -k 2 4 ssh -o BatchMode=yes -o ConnectTimeout=3 root@192.168.7.1 true 2>/dev/null && echo yes || echo no)
    FB=$(timeout -k 2 5 fastboot devices 2>/dev/null | awk -v s="$S" '$1==s{print $1}' | head -1)
    CUR="adb=none ssh=$SSHP fb=${FB:-none}"
    if [ "$CUR" != "$LAST" ]; then log "+${EL}s $CUR"; LAST="$CUR"; fi
    # 落在 fastboot 时不继续空等（ABL 已判定无法启动）
    if [ -n "$FB" ] && [ "$EL" -gt 45 ]; then MODE=fastboot; break; fi
  fi
  sleep 5
done
echo "MODE=$MODE elapsed=$(( $(date +%s) - T0 ))s" | tee out/android-restore-20261218/e-i-result.txt
if [ "$MODE" = android ]; then
  {
    echo "--- props ---"
    timeout -k 2 10 adb -s "$S" shell 'getprop sys.boot_completed; getprop ro.boot.slot_suffix; getprop ro.boot.veritymode; getprop init.svc.zygote; getprop init.svc.surfaceflinger; getprop init.svc.bootanim; getprop ro.build.display.id; uptime' 2>&1
    echo "--- apex/ps ---"
    timeout -k 2 10 adb -s "$S" shell 'ls -ld /apex/com.android.ondevicepersonalization 2>&1; ps -A | grep -E "system_server|zygote"' 2>&1
  } | tee out/android-restore-20261218/android-state.txt
  timeout -k 5 30 adb -s "$S" logcat -d -b all > out/android-restore-20261218/android-logcat.txt 2>&1 || true
  echo "--- logcat fatal grep ---"
  grep -iE 'FATAL EXCEPTION|System zygote died|NoClassDefFoundError|Unexpected component count' out/android-restore-20261218/android-logcat.txt | head -10 || true
fi
echo "===== E-I patch + observe end $(date -Is) MODE=$MODE ====="
