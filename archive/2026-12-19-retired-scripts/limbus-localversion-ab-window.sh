#!/usr/bin/env bash
# limbus-localversion-ab-window.sh — T57 内核 A/B 的一臂上机窗口（零写盘 fastboot boot → 判据 → 回生产 boot_b）。
#
# 用法（外层必须持 device-lock，本脚本不自己取锁）：
#   scripts/device-lock.sh -w 3600 bash scripts/limbus-localversion-ab-window.sh B-control out/limbus-localversion-ab-20261206/boot-B-localversion-unchanged.img
#
# 零写盘：只 `fastboot boot`（不 flash、不动槽元数据、不改 boot_b）；回程 = sysrq-b 回生产 boot_b。
set -uo pipefail
cd /home/xuqianhui/y700-elden || exit 2
LABEL=${1:?usage: $0 <arm-label> <img>}
IMG=${2:?usage: $0 <arm-label> <img>}
D=out/limbus-localversion-ab-20261206
ADB=10.177.0.2:5555
SER=${SER:-HA2EXB0E}
LOG=$D/window-$LABEL.txt
say(){ printf '[%s] %s\n' "$(date '+%F %T %Z')" "$*"; }
user_(){ timeout -k 5 120 ssh -o BatchMode=yes -o ConnectTimeout=8 elden "$@"; }
root_(){ timeout -k 5 120 ssh -o BatchMode=yes -o ConnectTimeout=8 elden-root "$@"; }
adb_(){ timeout -k 5 60 ssh -o BatchMode=yes -o ConnectTimeout=8 elden "adb -s $ADB $*"; }

exec > >(tee "$LOG") 2>&1
say "=== window $LABEL img=$IMG ==="
sha256sum "$IMG"

# ---------- 1. 进 fastboot 并发（零写盘） ----------
say "step1 to-fastboot + fastboot boot"
SER=$SER timeout -k 5 900 bash scripts/to-fastboot.sh --boot "$IMG" || { say "ABORT to-fastboot/boot"; exit 2; }
timeout -k 5 400 bash scripts/device-ctl wait-ssh 300 || { say "ABORT no ssh after boot"; exit 3; }
say "ssh up:"; root_ 'uname -r; cat /proc/sys/kernel/random/boot_id'

# ---------- 2. 等 cell / adb 就绪 ----------
say "step2 wait cell+adb"
for i in $(seq 1 60); do
  st=$(user_ 'droidloomctl status' 2>/dev/null | tr -d '\r')
  bc=$(adb_ shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  if printf '%s' "$st" | grep -q 'Android is ready' && [ "$bc" = 1 ]; then say "cell ready (try $i)"; break; fi
  sleep 5
done
user_ 'droidloomctl status'

# ---------- 3. 判据采集（同一把尺子） ----------
say "step3 arm measurement"
bash scripts/limbus-localversion-ab-arm.sh "$LABEL"
say "arm rc=$?"

# ---------- 4. 回程：sysrq-b → 生产 boot_b ----------
say "step4 return to production boot_b (sysrq-b)"
root_ 'sync; echo b > /proc/sys/kernel/sysrq-trigger' || true
sleep 20
timeout -k 5 400 bash scripts/device-ctl wait-ssh 300 || { say "ABORT no ssh after return"; exit 4; }
say "return verified:"
{
  printf '# uname -r    = '; root_ 'uname -r'
  printf '# boot_id     = '; root_ 'cat /proc/sys/kernel/random/boot_id'
  printf '# slot_suffix = '; root_ 'tr " " "\n" < /proc/cmdline | grep slot_suffix'
  printf '# uptime      = '; root_ 'cat /proc/uptime'
} | tee "$D/window-$LABEL-return.txt"
say "DONE window $LABEL"
