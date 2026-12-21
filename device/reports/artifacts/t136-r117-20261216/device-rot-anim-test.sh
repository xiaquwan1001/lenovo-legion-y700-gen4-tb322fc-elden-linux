#!/bin/sh
# T136-ANIM-DEVICE r117 — 设备侧旋转过渡动画验收脚本（POSIX sh，整文件 scp 到 /tmp 再 sh）
# 前置：新件（368d4372…）已按 scripts/phoc-install.sh --install 装入 /usr/bin/phoc，
#       greetd 已 stop/start；/tmp/phoc-r113-freeze（8e8b7219…）在位作回滚件。
# 用法（设备上 root）：sh /tmp/r117-rot-anim-test.sh
# 退出码：0 = 全程稳定；2 = 触发回滚门（已自动回滚到 freeze 档并重启 greetd）
set -u
LOG=/tmp/r117-rot-anim.log
: > "$LOG"
say() { printf '%s\n' "$*"; printf '%s\n' "$*" >> "$LOG"; }
UDIR=/run/user/1001
U=$(getent passwd 1001 | cut -d: -f1)
W() { su "$U" -c "export XDG_RUNTIME_DIR=$UDIR WAYLAND_DISPLAY=wayland-0; $1"; }

hc=0; rec=0; gres=0; to=0; ab=0
counts() {
  hc=$(dmesg | grep -c "hangcheck detected gpu lockup" || true)
  rec=$(dmesg | grep -c recover_worker || true)
  gres=$(journalctl -b --no-pager _COMM=phoc 2>/dev/null | grep -c "GPU reset" || true)
  to=$(journalctl -b --no-pager _COMM=phoc 2>/dev/null | grep -c "Timeout (3000ms)" || true)
  ab=$(journalctl -b --no-pager _COMM=phoc 2>/dev/null | grep -c "Atomic commit failed" || true)
  np=$(ps -eo comm | grep -cx phoc || true)
  ns=$(ps -eo comm | grep -cx phosh || true)
  nc=$(ls /var/lib/coredump/core.phoc.* 2>/dev/null | wc -l | tr -d ' ')
  say "SAMPLE up=$(cut -d' ' -f1 /proc/uptime) hc=$hc rec=$rec gres=$gres to=$to atombusy=$ab phoc=$np phosh=$ns core=$nc"
}

rollback() {
  say "!! ROLLBACK GATE: $1"
  INST=/tmp/phoc-install-r117.sh
  [ -f "$INST" ] || INST=/root/phoc-install.sh
  if [ -f /tmp/phoc-r113-freeze ]; then
    sh "$INST" --install /tmp/phoc-r113-freeze
  else
    say "!! /tmp/phoc-r113-freeze 缺失，回 /root/phoc-current-r96"
    sh "$INST" --install /root/phoc-current-r96
  fi
  say "!! greetd restart"
  systemctl stop greetd; sleep 3; systemctl start greetd; sleep 10
  say "!! after rollback: sha=$(sha256sum /usr/bin/phoc | cut -c1-16) greetd=$(systemctl is-active greetd)"
  counts
  say "!! failed=$(systemctl --failed --no-legend 2>/dev/null | wc -l | tr -d ' ')"
  dmesg | grep -E "hangcheck|recover_worker" | tail -8
  say "!! DONE rollback"
  exit 2
}

check() {
  if [ "$hc" -gt "$b_hc" ] || [ "$rec" -gt "$b_rec" ] || [ "$gres" -gt "$b_gres" ]; then
    say "!! counter increased: hc $b_hc->$hc rec $b_rec->$rec gres $b_gres->$gres"
    dmesg | grep -E "hangcheck|recover_worker" | tail -10
    journalctl -b --no-pager _COMM=phoc 2>/dev/null | grep -E "GPU reset|Timeout" | tail -6
    rollback "hangcheck/recover_worker/GPU reset increased"
  fi
  if [ "$np" != 1 ] || [ "$ns" != 1 ]; then
    say "!! process count off: phoc=$np phosh=$ns"
    rollback "phoc/phosh process count != 1"
  fi
}

rot_round() {
  tag=$1; tr=$2
  say "== rotate tag=$tag transform=$tr"
  W "wlr-randr --output DSI-1 --transform $tr" >>"$LOG" 2>&1
  i=0
  while [ $i -lt 6 ]; do
    W "grim /tmp/r117-$tag-f$i.png" >/dev/null 2>&1 || true
    i=$((i+1))
  done
  sleep 2
  W "wlr-randr | grep -E 'Transform|current'" >>"$LOG" 2>&1 || true
  counts
  check
}

say "== 0. pre-state"
say "kernel=$(uname -r) boot=$(cut -d' ' -f1 /proc/uptime) user1001=$U"
say "sha_phoc=$(sha256sum /usr/bin/phoc | cut -c1-16) sha_r96=$(sha256sum /root/phoc-current-r96 | cut -c1-16)"
say "greetd=$(systemctl is-active greetd) failed=$(systemctl --failed --no-legend 2>/dev/null | wc -l | tr -d ' ')"
counts
b_hc=$hc; b_rec=$rec; b_gres=$gres
say "BASELINE hc=$b_hc rec=$b_rec gres=$b_gres to=$to atombusy=$ab"

say "== 1. idle observation 80s (8 x 10s)"
i=0
while [ $i -lt 8 ]; do
  sleep 10; counts; check; i=$((i+1))
done

say "== 2. rotation pass 1 (90/270/90/180/normal)"
rot_round a1 90
rot_round a2 270
rot_round a3 90
rot_round a4 180
rot_round a5 normal

say "== 3. observation 150s (10 x 15s)"
i=0
while [ $i -lt 10 ]; do
  sleep 15; counts; check; i=$((i+1))
done

say "== 4. rotation pass 2 (90/270/90/180/normal)"
rot_round b1 90
rot_round b2 270
rot_round b3 90
rot_round b4 180
rot_round b5 normal

say "== 5. observation 300s (20 x 15s)"
i=0
while [ $i -lt 20 ]; do
  sleep 15; counts; check; i=$((i+1))
done

say "== 6. final state"
counts
say "greetd=$(systemctl is-active greetd) failed=$(systemctl --failed --no-legend 2>/dev/null | wc -l | tr -d ' ')"
say "sha_phoc=$(sha256sum /usr/bin/phoc | cut -c1-16)"
dmesg | grep -E "hangcheck|recover_worker" | tail -5
say "RESULT: STABLE"
exit 0
