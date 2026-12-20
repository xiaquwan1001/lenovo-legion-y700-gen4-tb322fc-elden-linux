#!/bin/bash
# RETIRED 2026-11-27：DDR 黑匣子上机循环，该轮取证已完成，配方与判据在 reports/uefi-ddr-* 系列报告；可复核：archive/20261219-reports-old/doc-slim-20261102.md
# uefi-ddr-trial.sh — DDR 黑匣子专用上机循环（多条重复，只统计真正交棒的发次）
#
# 背景（2026-11-01 实测）：本机 ABL 对 `fastboot boot` 的接受/拒绝**非确定性** —— 同一份
# 镜像同 header 连续三次分别给出「交棒(HANDOFF)」「拒绝(NOJUMP)」「Invalid Parameter」。
# 所以判据必须是「重复 N 发 + 只认 HANDOFF 那几发」，不能拿单发下结论。
#
# 前置（人工/一次）：slot a 标 unbootable（`qbootctl -u a`）⇒ 崩后 ABL 不启 stock Android，
#   停在 fastboot（否则 Android 会在我们读之前把候选 DDR 窗口清零/覆盖）。
#   恢复兜底：`qbootctl -m a`。
#
# 用法：scripts/uefi-ddr-trial.sh --image <img> --label <L> [--shots 3] [--windows "0xFEF00000 0x89300000"]
# 每发流程：prep 窗口 → reboot bootloader → fastboot boot → 判定 → （HANDOFF）等 fastboot
#           → --set-active=b → reboot → 等 ssh → 读窗口。
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd); cd "$ROOT"
TAB=${TAB:-root@192.168.7.1}
SSH="ssh -o StrictHostKeyChecking=no -o ConnectTimeout=6 -o BatchMode=yes -o UserKnownHostsFile=/dev/null $TAB"
IMG=""; LABEL="ddr"; SHOTS=3; WINDOWS="0xFEF00000 0x89300000"; OUT=reports/artifacts/uefi-ddr-$(date +%Y%m%d-%H%M%S)
while [ $# -gt 0 ]; do case "$1" in
  --image) IMG=$2; shift 2;; --label) LABEL=$2; shift 2;; --shots) SHOTS=$2; shift 2;;
  --windows) WINDOWS=$2; shift 2;; --out) OUT=$2; shift 2;; *) echo "bad arg $1" >&2; exit 2;; esac; done
[ -f "$IMG" ] || { echo "no image: $IMG" >&2; exit 2; }
# PITFALLS #371：本脚本原来全是裸 fastboot —— 总线上别的设备也会收到 boot 命令。
[ -n "${SER:-}" ] || { echo "需显式 SER=<SN>（禁止裸 fastboot）" >&2; exit 2; }
. "$ROOT/scripts/lib-device-lock.sh"; device_lock_acquire   # 与其它设备脚本串行
. "$ROOT/scripts/lib-fastboot.sh"
mkdir -p "$OUT"; echo "label=$LABEL image=$IMG sha=$(sha256sum "$IMG" | cut -c1-16) out=$OUT" | tee "$OUT/summary.txt"

# PITFALLS #584：不要 `fastboot devices | grep -q`（SIGPIPE 打断 bulk 通道）。
wait_fb() { local i; for i in $(seq 1 40); do fbdevices "$SER" && return 0; sleep 3; done; return 1; }
wait_ssh() { for i in $(seq 1 30); do timeout 6 $SSH true 2>/dev/null && return 0; sleep 5; done; return 1; }

handoff=0
for n in $(seq 1 "$SHOTS"); do
  echo "--- shot $n/$SHOTS ---" | tee -a "$OUT/summary.txt"
  if ! wait_ssh; then echo "  [skip] ssh 不在（设备不在 Linux）" | tee -a "$OUT/summary.txt"; continue; fi
  for pa in $WINDOWS; do python3 scripts/blackbox.py prep --pa "$pa" >/dev/null 2>&1; done
  . "$(dirname "$0")/lib-soft-bootloader.sh"; TAB=${TAB:-root@192.168.7.1} soft_to_bootloader 30 || true
  sleep 2; wait_fb || { echo "  [fail] fastboot 没起来（PITFALLS #368，需要物理断电）" | tee -a "$OUT/summary.txt"; break; }
  # #584：输出不进管道（SIGPIPE 会打断设备侧 bulk 通道）
  FBTO=120 fbx boot "$IMG"; bt=$(printf '%s ' "$_FB_OUT" | tr '\n' ' ')
  case "$bt" in
    *usb_read*|*"FAILED (usb_read failed"*) v=HANDOFF;; *"Booting "OKAY*) v=NOJUMP;; *) v=REJECT;; esac
  echo "  verdict=$v  abl='$(echo "$bt" | cut -c1-120)'" | tee -a "$OUT/summary.txt"
  if [ "$v" = HANDOFF ]; then
    handoff=$((handoff+1))
    if wait_fb; then
      fbx --set-active=b >/dev/null 2>&1
      fbx reboot >/dev/null 2>&1
      if wait_ssh; then
        for pa in $WINDOWS; do
          echo "  read $pa:" | tee -a "$OUT/summary.txt"
          python3 scripts/blackbox.py read --pa "$pa" 2>&1 | sed -n '2,8p' | sed 's/^/    /' | tee -a "$OUT/summary.txt"
        done
      else echo "  [fail] 回 Linux 超时" | tee -a "$OUT/summary.txt"; fi
    else echo "  [warn] 崩后没等到 fastboot" | tee -a "$OUT/summary.txt"; fi
  else
    # 未交棒：设备还在 fastboot，直接恢复
    fbx --set-active=b >/dev/null 2>&1; fbx reboot >/dev/null 2>&1
    wait_ssh || echo "  [fail] 回 Linux 超时" | tee -a "$OUT/summary.txt"
  fi
  sleep 12      # 拉开与下一次 reboot2 的间隔，避开 #368
done
echo "== 真正交棒 $handoff/$SHOTS 发 ==" | tee -a "$OUT/summary.txt"

# P0（A 类）：本脚本的前置是「把 slot a 标 unbootable」。脚本自己必须负责复位，
# 否则下一轮任何「起 Android」的实验都会被这一位挡住（2026-11-18 就是这么废掉 3 发的）。
if wait_ssh; then
  timeout 40 $SSH 'python3 /usr/local/sbin/slot-attr.py mark-successful b >/dev/null 2>&1; \
    qbootctl -m b >/dev/null 2>&1; python3 /usr/local/sbin/slot-attr.py show 2>/dev/null | grep -E "^  boot_[ab] "' \
    | tee -a "$OUT/summary.txt"
else
  echo "!! 结束时设备不在 Linux：slot a 的 UNBOOTABLE 可能仍留着 —— 进 fastboot 后跑：fastboot --set-active=b（或清 bit7）" \
    | tee -a "$OUT/summary.txt"
fi
