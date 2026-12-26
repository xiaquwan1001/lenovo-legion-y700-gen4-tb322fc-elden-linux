#!/usr/bin/env bash
# limbus-localversion-ab-arm.sh — T57 内核 A/B 的单臂判据采集（KERNEL_VER 是不是 AppSealing 判据）。
#
# 每条臂做一次：记内核身份 → 前置门（resolve-activity）→ launch limbus → 3 s 判据
#   （logcat 里 `E AppSealing: Kill Process [20059]` 是否出现）+ 存活采样 + 新一代 `.hkr` 字段。
# 判据与 T57 历轮相同（r36 报告 §4），本脚本只做「同一把尺子」，不新造判据。
#
# ★launch 有效性规则（2026-12-06 B 臂 attempt1 / A 臂 attempt1 实测：`droidloomctl launch` 会
#   「报 launched 但进程没起」——无 logcat 行、无新报告）。一次 attempt 判**有效**的充要条件：
#   ① 抓到我们这代的 pid（pidof 非空），② 出现**新报告文件**（mtime > launch 时刻）。
#   任一不满足 = 空发，重试，最多 3 次；每次 attempt 全量留痕。判据按 **pid 对号**取 logcat 行，
#   不靠 cell 时钟（cell 与宿主有 0–40 s 漂移，实测）。
#
# 用法（设备侧动作，必须已持 device-lock）：
#   device/scripts/device-lock.sh -w 900 bash gaming/limbus/scripts/limbus-localversion-ab-arm.sh B-control
#   device/scripts/device-lock.sh -w 900 bash gaming/limbus/scripts/limbus-localversion-ab-arm.sh A-generic
#
# 写面：只读设备（logcat/pidof/getprop/读 .hkr）；对 cell 只做 `am force-stop` 清态（不碰分区/cell.json）。
set -uo pipefail
cd /home/xuqianhui/y700-elden || exit 2
LABEL=${1:?usage: $0 <arm-label>}
D=device/out/limbus-localversion-ab-20261206
mkdir -p "$D"
OUT=$D/arm-$LABEL.txt
PKG=com.ProjectMoon.LimbusCompany
ADB=10.177.0.2:5555
HKR_DIR=/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports/com_ProjectMoon_LimbusCompany
say(){ printf '[%s] %s\n' "$(date '+%F %T.%3N %Z')" "$*"; }
user_(){ timeout -k 5 180 ssh -o BatchMode=yes -o ConnectTimeout=8 elden "$@"; }
root_(){ timeout -k 5 180 ssh -o BatchMode=yes -o ConnectTimeout=8 elden-root "$@"; }
adb_(){ timeout -k 5 120 ssh -o BatchMode=yes -o ConnectTimeout=8 elden "adb -s $ADB $*"; }
newest_report(){ root_ "ls -1t $HKR_DIR/*.hkr 2>/dev/null | head -1" | tr -d '\r'; }

exec > >(tee "$OUT") 2>&1
say "=== arm $LABEL ==="

# ---------- 1. 内核身份（本轮变量面） ----------
say "step1 kernel identity"
{
  printf '# uname -r        = '; root_ 'uname -r'
  printf '# boot_id         = '; root_ 'cat /proc/sys/kernel/random/boot_id'
  printf '# ko in module dir= '; root_ 'find /lib/modules/$(uname -r) -name "*.ko" 2>/dev/null | wc -l'
  printf '# slot_suffix     = '; root_ 'tr " " "\n" < /proc/cmdline | grep slot_suffix'
  printf '# supervisor sha  = '; root_ 'sha256sum /usr/bin/droidloom-supervisor'
  printf '# cell.json sha   = '; root_ 'sha256sum /etc/droidloom/cell.json'
  printf '# host now        = '; date '+%F %T.%3N %Z'
  printf '# cell now        = '; adb_ shell date
  printf '# cell status     = '; user_ 'droidloomctl status'
} | tee "$D/arm-$LABEL-01-identity.txt"

# ---------- 2. 前置门 ----------
say "step2 pregate (resolve-activity)"
adb_ shell cmd package resolve-activity --brief "$PKG" | tr -d '\r' | tee "$D/arm-$LABEL-02-pregate.txt"
grep -q LimbusCompanyActivity "$D/arm-$LABEL-02-pregate.txt" || { say "ABORT pregate"; exit 1; }

# ---------- 3. 静默门：清掉上一代（含 cell 起动时的 GMS job 自动拉起），等 pidof 空 ----------
say "step3 quiesce"
adb_ shell am force-stop "$PKG" >/dev/null 2>&1 || true
for i in $(seq 1 24); do
  p=$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')
  [ -z "$p" ] && { say "quiesced (try $i)"; break; }
  sleep 2.5
done
printf '# pidof before launch = [%s]\n' "$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')" | tee "$D/arm-$LABEL-03-quiesce.txt"

# ---------- 4. launch（最多 3 次；有效性见文件头）+ 3 s 判据 + 存活 ----------
ATTEMPT=0; VALID=0
while [ "$ATTEMPT" -lt 3 ] && [ "$VALID" = 0 ]; do
  ATTEMPT=$((ATTEMPT + 1))
  say "step4 attempt $ATTEMPT"
  adb_ shell logcat -c >/dev/null 2>&1
  T0=$(date +%s); TH=$(date '+%F %T.%3N %Z')
  printf '# attempt=%s launch host clock = %s (epoch %s)\n' "$ATTEMPT" "$TH" "$T0" | tee "$D/arm-$LABEL-04-launch-attempt$ATTEMPT.txt"
  user_ "droidloomctl launch $PKG" | tee -a "$D/arm-$LABEL-04-launch-attempt$ATTEMPT.txt"
  # 抓我们这代 pid
  P=""; for i in $(seq 1 20); do P=$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r'); [ -n "$P" ] && break; sleep 0.25; done
  say "attempt $ATTEMPT pid=[$P]"
  # 存活采样（0.25 s 粒度 × 40）
  { printf '# survival probe (0.25 s grain), launched pid=[%s]\n' "$P"
    for i in $(seq 1 40); do
      cur=$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')
      printf -- '--- rep %s %s pidof=[%s]\n' "$i" "$(date '+%T.%3N')" "$cur"
      [ -n "$P" ] && [ -z "$cur" ] && break
      sleep 0.25
    done; } > "$D/arm-$LABEL-06-survival-attempt$ATTEMPT.txt"
  sleep 2
  adb_ shell logcat -d -s AppSealing | tr -d '\r' > "$D/arm-$LABEL-05-logcat-appsealing-attempt$ATTEMPT.txt"
  # 新报告文件（mtime > launch epoch）
  NEW=""; for f in $(root_ "ls -1t $HKR_DIR/* 2>/dev/null | head -8" | tr -d '\r'); do
    m=$(root_ "stat -c %Y $f" | tr -d '\r'); [ -n "$m" ] && [ "$m" -ge "$T0" ] && { NEW=$f; break; }
  done
  say "attempt $ATTEMPT newest-new-report=[$NEW]"
  [ -n "$P" ] && [ -n "$NEW" ] && VALID=1
done
[ "$VALID" = 1 ] || { say "ABORT: 3 次 attempt 都不满足有效性（pid+新报告），按 PITFALLS #854 记 SKIP，不许当绿"; exit 5; }

# 判据：按 pid 对号的 AppSealing 行
{
  printf '# our pid = %s\n' "$P"
  printf '# AppSealing lines for our pid:\n'
  awk -v p="$P" '$3==p' \
      "$D/arm-$LABEL-05-logcat-appsealing-attempt$ATTEMPT.txt" 2>/dev/null || true
  printf '# raw AppSealing buffer (all pids):\n'
  cat "$D/arm-$LABEL-05-logcat-appsealing-attempt$ATTEMPT.txt"
  printf '# Kill Process lines total = %s\n' "$(grep -c 'Kill Process' "$D/arm-$LABEL-05-logcat-appsealing-attempt$ATTEMPT.txt" || true)"
} | tee "$D/arm-$LABEL-05-judge-attempt$ATTEMPT.txt"

# t+15/t+35/t+65
for t in 15 35 65; do
  case $t in 15) sleep 10 ;; 35) sleep 20 ;; 65) sleep 30 ;; esac
  printf -- '--- t+%ss pidof: [%s]  (wall %s)\n' "$t" "$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')" "$(date '+%T.%3N')" | tee -a "$D/arm-$LABEL-06-survival-attempt$ATTEMPT.txt"
done

# ---------- 5. 本次报告判据字段 ----------
say "step5 report after: $NEW"
{
  printf '# newest new report = %s\n' "$NEW"
  root_ "stat -c 'mtime=%y size=%s' $NEW"
  root_ "cat $NEW" | tr -d '\r' | sed 's/|\*|/\n/g'
} | tee "$D/arm-$LABEL-07-hkr-after.txt"
say "DONE arm $LABEL (attempts=$ATTEMPT)"
