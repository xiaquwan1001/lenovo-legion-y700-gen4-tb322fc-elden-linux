#!/usr/bin/env bash
# limbus r36 第二笔：把 r26 矩阵里唯一 undecided 行（maps fd 复读 1181）判掉。
# 手法 = 只开 4 个事件并给 read/lseek/close 加 `fd == 82` 过滤 ⇒ 逐事件时间戳 + open/close 配对（证/否 fd 复用）。
# 体量估算：r24 run3 全窗 fd82 read 595 + lseek 586，openat 全族 2173 ⇒ 总事件 ~3.4 k，1024 KB/CPU 不可能 overrun。
# 零写分区/零改 supervisor/零内核改动；唯一写面 = tracefs 临时位（用后清）。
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

say "fd82 step0 pregate"
adb_ shell cmd package resolve-activity --brief "$PKG" >"$D/r36f-00-pregate.txt" 2>&1
grep -q LimbusCompanyActivity "$D/r36f-00-pregate.txt" || { say "ABORT pregate"; exit 1; }

say "fd82 step1 probe setup"
root_ "echo 0 > $TR/tracing_on; echo 0 > $TR/events/enable; echo > $TR/kprobe_events; echo > $TR/trace; \
        echo 4096 > $TR/buffer_size_kb; echo nop > $TR/current_tracer"
root_ "echo 'fd == 82' > $TR/events/syscalls/sys_enter_read/filter; \
        echo 'fd == 82' > $TR/events/syscalls/sys_enter_lseek/filter; \
        echo 'fd == 82' > $TR/events/syscalls/sys_enter_close/filter"
root_ "echo 1 > $TR/events/syscalls/sys_enter_read/enable; echo 1 > $TR/events/syscalls/sys_enter_lseek/enable; \
        echo 1 > $TR/events/syscalls/sys_enter_close/enable; echo 1 > $TR/events/syscalls/sys_enter_openat/enable; \
        echo 1 > $TR/events/syscalls/sys_enter_newuname/enable"
{ root_ "for e in read lseek close; do printf '%s filter=' \$e; cat \$TR/events/syscalls/sys_enter_\$e/filter; done"
  root_ "cat $TR/events/enable"; } >"$D/r36f-01-probe-setup.txt" 2>&1
cat "$D/r36f-01-probe-setup.txt"

say "fd82 step2 launch under trace"
root_ "echo > $TR/trace; echo 1 > $TR/tracing_on; awk '{printf \"uptime_trace_on=%.3f\n\", \$1}' /proc/uptime"
adb_ shell logcat -c >/dev/null 2>&1
T0=$(date -u '+%s.%N')
{ printf '# %s  %s  T0(host utc)=%s\n' "$(date '+%F %T %Z')" "$PKG" "$T0"; user_ "droidloomctl launch $PKG"; } >"$D/r36f-02-launch.txt" 2>&1
cat "$D/r36f-02-launch.txt"
for i in $(seq 1 24); do
  p=$(adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')
  if [ -z "$p" ]; then
    printf -- 'first-empty-pidof: %.2f s after T0\n' "$(python3 -c "import sys;print(float(sys.argv[1])-float(sys.argv[2]))" "$(date -u '+%s.%N')" "$T0")" >"$D/r36f-03-survival.txt"
    break
  fi
  sleep 0.25
done
cat "$D/r36f-03-survival.txt" 2>/dev/null
sleep 5
root_ "echo 0 > $TR/tracing_on; cp $TR/trace /tmp/r36f.trace; awk '{printf \"uptime_trace_off=%.3f\n\", \$1}' /proc/uptime; grep -c . /tmp/r36f.trace"
root_ "cat /tmp/r36f.trace" >"$D/r36f-04-trace.txt" 2>&1
say "trace lines: $(wc -l <"$D/r36f-04-trace.txt")"
printf -- '--- Kill Process lines:\n' >"$D/r36f-05-judge.txt"
adb_ shell logcat -d -s AppSealing 2>/dev/null | tr -d '\r' | grep 'Kill Process' >>"$D/r36f-05-judge.txt"
printf -- '--- pidof t+60: [%s]\n' "$(sleep 55; adb_ shell pidof "$PKG" 2>/dev/null | tr -d '\r')" >>"$D/r36f-05-judge.txt"
cat "$D/r36f-05-judge.txt"
NEW=$(root_ "ls -1t $HKR_DIR/*.hkr | head -1" | tr -d '\r')
root_ "cat $NEW" >"$D/r36f-06-hkr-after.txt" 2>&1
{ printf 'newest=%s\n' "$NEW"; sed 's/|\*|/\n/g' "$D/r36f-06-hkr-after.txt"; } >"$D/r36f-06-hkr-flat.txt" 2>&1
grep -aE 'Root_Detection|ErrCode|KERNEL_VER|hackingDetected' "$D/r36f-06-hkr-flat.txt"

say "fd82 step3 cleanup"
root_ "echo 0 > $TR/tracing_on; echo 0 > $TR/events/enable; \
        echo 'none' > $TR/events/syscalls/sys_enter_read/filter; \
        echo 'none' > $TR/events/syscalls/sys_enter_lseek/filter; \
        echo 'none' > $TR/events/syscalls/sys_enter_close/filter; \
        echo 1410 > $TR/buffer_size_kb; echo > $TR/trace; rm -f /tmp/r36f.trace" >"$D/r36f-07-cleanup.txt" 2>&1
{ printf '# tracing_on='; root_ "cat $TR/tracing_on"
  printf '# buffer_size_kb='; root_ "cat $TR/buffer_size_kb"
  printf '# events/enable='; root_ "cat $TR/events/enable"
  printf '# filters='; root_ "for e in read lseek close; do printf '%s:' \$e; cat \$TR/events/syscalls/sys_enter_\$e/filter; done"
  printf '# /tmp/r36f*='; root_ "ls /tmp/r36f* 2>/dev/null | wc -l"
  printf '# supervisor='; root_ 'sha256sum /usr/bin/droidloom-supervisor'
  printf '# failed='; root_ "systemctl --failed --no-legend | wc -l"
  printf '# cell='; user_ "droidloomctl status"
} >"$D/r36f-08-final.txt" 2>&1
cat "$D/r36f-08-final.txt"
say "DONE"
