#!/usr/bin/env bash
# limbus r36（T57 第三十一轮）：只读取证 —— 判定窗内 app 是否调用 uname()，以及它看到的 utsname.release 原文。
# 要判的通道 = `.hkr` 的 KERNEL_VER 字段（探测器自报、且与零售机必然不同、历轮从未测过）。
# 零写分区/零改 supervisor/零内核改动；唯一写面 = tracefs 临时探针（用后清）+ 设备 /tmp 临时件。
# 用法： scripts/device-lock.sh -w 900 bash scripts/limbus-r36-capture.sh
set -uo pipefail
cd /home/xuqianhui/y700-elden || exit 2
D=out/limbus-r36-20261206
mkdir -p "$D"
TR=/sys/kernel/tracing
PKG=com.ProjectMoon.LimbusCompany
ADB=10.177.0.2:5555
HKR_DIR=/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports/com_ProjectMoon_LimbusCompany
say(){ printf '[%s] %s\n' "$(date '+%F %T %Z')" "$*"; }
user_(){ timeout -k 5 180 ssh elden "$@"; }
root_(){ timeout -k 5 180 ssh elden-root "$@"; }
adb_(){ timeout -k 5 120 ssh elden "adb -s $ADB $*"; }

# ---------- 0. 前置门 + 运行时版本上下文 ----------
say "step0 pregate"
adb_ shell cmd package resolve-activity --brief "$PKG" >"$D/r36-00-pregate.txt" 2>&1
grep -q LimbusCompanyActivity "$D/r36-00-pregate.txt" || { say "ABORT pregate"; cat "$D/r36-00-pregate.txt"; exit 1; }
root_ 'sha256sum /usr/bin/droidloom-supervisor /usr/bin/droidloomd /etc/droidloom/cell.json; uname -r; cat /proc/sys/kernel/random/boot_id; awk "{printf \"uptime=%.3f\n\", \$1}" /proc/uptime; grep -o "\"release\": *[0-9]*" /usr/share/droidloom/package.json' >"$D/r36-01-binaries-and-uts.txt" 2>&1
user_ "droidloomctl status" >>"$D/r36-01-binaries-and-uts.txt" 2>&1
root_ "ls -1t $HKR_DIR/*.hkr | head -3" >"$D/r36-02-hkr-before.txt" 2>&1
cat "$D/r36-01-binaries-and-uts.txt"

# ---------- 1. 探针：__arm64_sys_newuname 返回探针取 utsname.release + sys_enter_newuname 计数 ----------
say "step1 tracefs setup"
root_ "echo 0 > $TR/tracing_on; echo 0 > $TR/events/enable; echo > $TR/kprobe_events; echo > $TR/uprobe_events; \
        echo > $TR/trace; echo 1024 > $TR/buffer_size_kb; echo nop > $TR/current_tracer"
root_ "echo 'r:limbus_r36_uname_ret __arm64_sys_newuname rel=+130(+0(\$arg1)):ustring rv=\$retval:s64' >> $TR/kprobe_events" \
  || { say "ABORT kprobe define"; exit 1; }
root_ "echo 1 > $TR/events/kprobes/limbus_r36_uname_ret/enable; echo 1 > $TR/events/syscalls/sys_enter_newuname/enable" \
  || { say "ABORT event enable"; exit 1; }
root_ "cat $TR/kprobe_events; cat $TR/events/kprobes/limbus_r36_uname_ret/enable; cat $TR/events/syscalls/sys_enter_newuname/enable" >"$D/r36-03-probe-setup.txt" 2>&1
cat "$D/r36-03-probe-setup.txt"

# ---------- 2. 仪器对照：2 s 空窗（无 launch）+ 宿主 uname 阳性对照 ----------
say "step2 instrument controls"
root_ "echo > $TR/trace; echo 1 > $TR/tracing_on"
sleep 2
root_ "echo 0 > $TR/tracing_on; cp $TR/trace /tmp/r36-idle.trace; awk '{printf \"uptime_idle_end=%.3f\n\", \$1}' /proc/uptime"
root_ "cat /tmp/r36-idle.trace" >"$D/r36-04-idle-window.txt" 2>&1
say "idle-window hits (2 s, no launch): $(grep -ac newuname "$D/r36-04-idle-window.txt")"

root_ "echo > $TR/trace; echo 1 > $TR/tracing_on"
root_ "env -i /bin/uname -r"
sleep 0.5
root_ "echo 0 > $TR/tracing_on; cp $TR/trace /tmp/r36-hostpos.trace; awk '{printf \"uptime_pos_end=%.3f\n\", \$1}' /proc/uptime"
root_ "cat /tmp/r36-hostpos.trace" >"$D/r36-06-host-positive-control.txt" 2>&1
say "host positive-control hits: $(grep -ac newuname "$D/r36-06-host-positive-control.txt")"

# ---------- 3. launch 下取证 ----------
say "step3 launch under trace"
root_ "echo > $TR/trace; echo 1 > $TR/tracing_on; awk '{printf \"uptime_trace_on=%.3f\n\", \$1}' /proc/uptime"
adb_ shell logcat -c >/dev/null 2>&1
{ printf '# %s  %s\n' "$(date '+%F %T %Z')" "$PKG"; user_ "droidloomctl launch $PKG"; } >"$D/r36-07-launch.txt" 2>&1
cat "$D/r36-07-launch.txt"
sleep 0.6
root_ "ps -eo pid,ppid,etimes,comm | grep -iE 'limbus|ppsealing|n.Limbus' | grep -v grep" >"$D/r36-08-family-ps.txt" 2>&1
cat "$D/r36-08-family-ps.txt"
sleep 5
root_ "echo 0 > $TR/tracing_on; cp $TR/trace /tmp/r36-launch.trace; awk '{printf \"uptime_now=%.3f\n\", \$1}' /proc/uptime"
root_ "cat /tmp/r36-launch.trace" >"$D/r36-09-launch-trace.txt" 2>&1
say "launch-window lines: $(wc -l <"$D/r36-09-launch-trace.txt"), newuname hits: $(grep -ac newuname "$D/r36-09-launch-trace.txt")"

# ---------- 4. 判据三件 ----------
say "step4 judge"
{
  printf '# survival probe (0.25 s 粒度)\n'
  for i in $(seq 1 40); do
    pids=$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')
    if [ -z "$pids" ]; then printf -- '--- first-empty-pidof at rep %s\n' "$i"; break; fi
    sleep 0.25
  done
  printf -- '--- t+10s pidof: [%s]\n' "$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')"
  sleep 55
  printf -- '--- t+70s pidof: [%s]\n' "$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')"
  printf -- '--- Kill Process lines:\n'
  adb_ shell logcat -d -s AppSealing 2>/dev/null | tr -d '\r' | grep 'Kill Process'
} >"$D/r36-10-judge.txt" 2>&1
cat "$D/r36-10-judge.txt"

NEW=$(root_ "ls -1t $HKR_DIR/*.hkr | head -1" | tr -d '\r')
say "newest hkr: $NEW"
root_ "cat $NEW" >"$D/r36-11-hkr-after.txt" 2>&1
sed 's/|\*|/\n/g' "$D/r36-11-hkr-after.txt" >"$D/r36-11-hkr-after-flat.txt" 2>&1
cat "$D/r36-11-hkr-after-flat.txt"

# ---------- 5. 清理 + 收尾 ----------
say "step5 cleanup"
root_ "echo 0 > $TR/tracing_on; echo 0 > $TR/events/enable; echo > $TR/kprobe_events; echo > $TR/uprobe_events; \
        echo 1410 > $TR/buffer_size_kb; echo > $TR/trace; rm -f /tmp/r36-*.trace" >"$D/r36-12-cleanup.txt" 2>&1
{
  printf '# tracing_on='; root_ "cat $TR/tracing_on"
  printf '# tracer=';     root_ "cat $TR/current_tracer"
  printf '# buffer_size_kb='; root_ "cat $TR/buffer_size_kb"
  printf '# kprobe_events bytes='; root_ "wc -c < $TR/kprobe_events"
  printf '# uprobe_events bytes='; root_ "wc -c < $TR/uprobe_events"
  printf '# /tmp/r36-* files='; root_ "ls /tmp/r36-* 2>/dev/null | wc -l"
  printf '# supervisor='; root_ 'sha256sum /usr/bin/droidloom-supervisor'
  printf '# systemd --failed lines='; root_ "systemctl --failed --no-legend | wc -l"
  printf '# cell='; user_ "droidloomctl status"
  printf '# resolve-activity='; adb_ shell cmd package resolve-activity --brief "$PKG" | tr -d '\r'
  printf '# boot_id='; root_ 'cat /proc/sys/kernel/random/boot_id'
  printf '# cell.json='; root_ 'sha256sum /etc/droidloom/cell.json'
} >"$D/r36-13-final.txt" 2>&1
cat "$D/r36-13-final.txt"
say "DONE"
