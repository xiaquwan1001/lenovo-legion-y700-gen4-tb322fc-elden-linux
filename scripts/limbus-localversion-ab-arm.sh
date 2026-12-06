#!/usr/bin/env bash
# limbus-localversion-ab-arm.sh — T57 内核 A/B 的单臂判据采集（KERNEL_VER 是不是 AppSealing 判据）。
#
# 每条臂做一次：记内核身份 → 前置门（resolve-activity）→ launch limbus → 3 s 判据
#   （logcat 里 `E AppSealing: Kill Process [20059]` 是否出现）+ 存活采样 + 新一代 `.hkr` 字段。
# 判据本身与 T57 历轮相同（r36 报告 §4），本脚本只做「同一把尺子」，不新造判据。
#
# 用法（设备侧动作，必须已持 device-lock）：
#   scripts/device-lock.sh -w 900 bash scripts/limbus-localversion-ab-arm.sh B-control
#   scripts/device-lock.sh -w 900 bash scripts/limbus-localversion-ab-arm.sh A-generic
#
# 写面：只读设备（logcat/pidof/getprop/读 .hkr）；不 launch 之外无写；不碰任何分区。
set -uo pipefail
cd /home/xuqianhui/y700-elden || exit 2
LABEL=${1:?usage: $0 <arm-label>}
D=out/limbus-localversion-ab-20261206
mkdir -p "$D"
OUT=$D/arm-$LABEL.txt
PKG=com.ProjectMoon.LimbusCompany
ADB=10.177.0.2:5555
HKR_DIR=/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports/com_ProjectMoon_LimbusCompany
say(){ printf '[%s] %s\n' "$(date '+%F %T %Z')" "$*"; }
user_(){ timeout -k 5 180 ssh -o BatchMode=yes -o ConnectTimeout=8 elden "$@"; }
root_(){ timeout -k 5 180 ssh -o BatchMode=yes -o ConnectTimeout=8 elden-root "$@"; }
adb_(){ timeout -k 5 120 ssh -o BatchMode=yes -o ConnectTimeout=8 elden "adb -s $ADB $*"; }

exec > >(tee "$OUT") 2>&1
say "=== arm $LABEL ==="

# ---------- 1. 内核身份（这是本轮的变量面） ----------
say "step1 kernel identity"
{
  printf '# uname -r       = '; root_ 'uname -r'
  printf '# boot_id        = '; root_ 'cat /proc/sys/kernel/random/boot_id'
  printf '# module dir .ko = '; root_ 'ls -1 /lib/modules/$(uname -r)/ 2>/dev/null | grep -c "\.ko$"'
  printf '# slot_suffix    = '; root_ 'tr " " "\n" < /proc/cmdline | grep slot_suffix'
  printf '# supervisor sha = '; root_ 'sha256sum /usr/bin/droidloom-supervisor'
  printf '# cell.json sha  = '; root_ 'sha256sum /etc/droidloom/cell.json'
  printf '# cell status    = '; user_ 'droidloomctl status'
} | tee "$D/arm-$LABEL-01-identity.txt"

# ---------- 2. 前置门 ----------
say "step2 pregate (resolve-activity)"
adb_ shell cmd package resolve-activity --brief "$PKG" | tr -d '\r' | tee "$D/arm-$LABEL-02-pregate.txt"
grep -q LimbusCompanyActivity "$D/arm-$LABEL-02-pregate.txt" || { say "ABORT pregate"; exit 1; }

# ---------- 3. launch 前最新 .hkr ----------
say "step3 hkr before"
root_ "ls -1t $HKR_DIR/*.hkr | head -1" | tr -d '\r' | tee "$D/arm-$LABEL-03-hkr-before.txt"

# ---------- 4. launch + 3 s 判据 + 存活采样 ----------
say "step4 launch"
adb_ shell logcat -c >/dev/null 2>&1
T0=$(date '+%F %T.%3N')
printf '# launch wall clock = %s\n' "$T0" | tee "$D/arm-$LABEL-04-launch.txt"
user_ "droidloomctl launch $PKG" | tee -a "$D/arm-$LABEL-04-launch.txt"

# 3 s 判据窗：等 3 s 后取窗内 AppSealing 全行（判据 = 出现 Kill Process [20059]）
sleep 3
TS3=$(date '+%F %T.%3N')
adb_ shell logcat -d -s AppSealing | tr -d '\r' > "$D/arm-$LABEL-05-logcat-appsealing.txt"
KILL3=$(grep -c 'Kill Process' "$D/arm-$LABEL-05-logcat-appsealing.txt" || true)
printf '# first-3s window end = %s ; Kill Process lines in window = %s\n' "$TS3" "$KILL3" | tee "$D/arm-$LABEL-05-judge3s.txt"
sed 's/^/  | /' "$D/arm-$LABEL-05-logcat-appsealing.txt" | tee -a "$D/arm-$LABEL-05-judge3s.txt"

# 存活采样：0.25 s 粒度到 ~10 s，再 t+15/t+35/t+65
{
  printf '# survival probe (0.25 s grain)\n'
  for i in $(seq 1 40); do
    pids=$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')
    if [ -z "$pids" ]; then printf -- '--- first-empty-pidof at rep %s (%s)\n' "$i" "$(date '+%T.%3N')"; break; fi
    sleep 0.25
  done
} | tee "$D/arm-$LABEL-06-survival.txt"
for t in 15 35 65; do
  sleep $(( t == 15 ? 15 : (t == 35 ? 20 : 30) ))
  printf -- '--- t+%ss pidof: [%s]  (wall %s)\n' "$t" "$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')" "$(date '+%T.%3N')" | tee -a "$D/arm-$LABEL-06-survival.txt"
done

# ---------- 5. 本次 .hkr 判据字段 ----------
say "step5 hkr after"
NEW=$(root_ "ls -1t $HKR_DIR/*.hkr | head -1" | tr -d '\r')
printf '# newest hkr = %s\n' "$NEW" | tee "$D/arm-$LABEL-07-hkr-after.txt"
root_ "cat $NEW" | tr -d '\r' | sed 's/|\*|/\n/g' | tee -a "$D/arm-$LABEL-07-hkr-after.txt"
say "DONE arm $LABEL"
