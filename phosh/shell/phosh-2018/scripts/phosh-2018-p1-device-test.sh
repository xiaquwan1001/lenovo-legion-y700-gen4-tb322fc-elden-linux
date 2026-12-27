#!/bin/bash
# phosh-2018-p1-device-test.sh — 真机验证 !2018 P1（shell 层接 suggestion-inhibited）
#
# 判据（P1 验收离线外部分）：
#   1. 横屏（transform 270）+ mode=SENSOR_SUGGEST + 解锁，普通桌面/无全屏 app：
#      inhibited=0, claimed=1（传感器被 claim）
#   2. 启动独占全屏 app（GTK4 fullscreen）后：
#      shell 日志出现 `Rotation suggestion inhibited: 1 (landscape: 1)`；
#      建议清空；`Claiming accelerometer: 0` / `Released`；gdb state:
#      mode 仍 SENSOR_SUGGEST, inhibited=1, claimed=0
#   3. 关闭全屏 app 后：
#      日志出现 `Rotation suggestion inhibited: 0 (landscape: 1)`；
#      `Claiming accelerometer: 1` / `Claimed`；gdb state: inhibited=0, claimed=1, mode 仍 SENSOR_SUGGEST
#
# 只在宿主侧执行；经 device-ctl 操作设备（不写 boot/GPT/分区）。结束自动恢复 stock phosh、divert/hold、debug env、orientation-lock。
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/../../../.." && pwd)
cd "$ROOT" || exit 1
DCTL="$ROOT/device/scripts/device-ctl"
BIN="$ROOT/device/out/phosh-2018-20261224/phosh-2018-p1-7da0e3d7"
BIN_SHA="b1b9a8f01fef673ec3380d348dd20a5010ad523019794462b440e3b2205a58a3"
STOCK_SHA="8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e"
[ -f "$BIN" ] || { echo "缺少 P1 二进制：$BIN" >&2; exit 1; }
[ "$(sha256sum "$BIN" | awk '{print $1}')" = "$BIN_SHA" ] || { echo "被测件 sha 不符：$BIN" >&2; exit 1; }

TS=$(date -u +%Y%m%dT%H%M%SZ)
OUT="$ROOT/phosh/reports/artifacts/phosh-2018-p1-device-test-$TS"
mkdir -p "$OUT"
LOG="$OUT/journal.txt"; SUMMARY="$OUT/summary.txt"
TMP=$(mktemp -d /tmp/phoshp1dev.XXXXXX)
CLEANED=0
RESULT=FAIL
MARKER=/tmp/elden-phosh-p1-test.active

dc() { LOCK_WAIT="${LOCK_WAIT:-120}" timeout -k 5 60 "$DCTL" "$@"; }
dc_ssh() { LOCK_WAIT="${LOCK_WAIT:-120}" timeout -k 5 60 "$DCTL" ssh "$@"; }
say() { printf '%s\n' "$*" | tee -a "$SUMMARY"; }
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
# 收尾统一屏态终态（restore 之后）：熄屏 + 读回 drm_dpms=Off（device/fixtures 统一入口）
teardown_screen() {
  if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then say "screen_teardown=FAIL reason=missing-helper $SCREEN_TEARDOWN_SH"; return 4; fi
  local tout rc=0
  tout=$(bash "$SCREEN_TEARDOWN_SH" --out "$OUT" 2>&1) || rc=$?
  printf '%s\n' "$tout" >> "$OUT/screen-teardown.log" 2>/dev/null || true
  printf '%s\n' "$tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' | tee -a "$SUMMARY"
  return "$rc"
}
gstate() {
  dc_ssh "sh /tmp/phosh2018-p1-ctl.sh state" 2>/dev/null | tr -d '\r' | grep -E '^STATE |^\$[0-9]+ = ' || true
}
state_field() {
  printf '%s\n' "$1" | sed -n "s/.*$2=\([^ ]*\).*/\1/p" | head -1
}
wait_for_log() {
  local pat="$1" timeout_s="${2:-10}" i
  for i in $(seq 1 $((timeout_s * 2))); do
    if dc_ssh "journalctl -b --since '@$START_EPOCH' --no-pager -o short-precise | grep -E 'phosh\\[[0-9]+\\]'" 2>/dev/null | grep -qE "$pat"; then
      return 0
    fi
    sleep 0.5
  done
  return 1
}

cat > "$TMP/p1-app.py" <<'EOF'
#!/usr/bin/env python3
import sys
import gi
gi.require_version("Gtk", "4.0")
from gi.repository import Gtk, GLib

class P1App(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="io.elden.P1FullscreenTest")

    def do_activate(self):
        win = Gtk.ApplicationWindow(application=self)
        win.set_title("P1 fullscreen test")
        win.set_default_size(900, 600)
        win.fullscreen()
        win.present()
        self._win = win
        GLib.timeout_add_seconds(120, self.quit)

app = P1App()
sys.exit(app.run([]))
EOF

cat > "$TMP/phosh2018-p1-ctl.sh" <<'EOF'
#!/bin/sh
set -eu
pid=$(ps -eo pid=,comm= | awk '$2=="phosh"{print $1; exit}')
[ -n "$pid" ] || { echo "phosh not running" >&2; exit 1; }
run_gdb() {
  timeout -k 5 30 gdb -q -p "$pid" -batch \
    -ex "set pagination off" -ex "set confirm off" -ex "thread 1" \
    -ex 'set $rm = (PhoshRotationManager*)phosh_shell_get_rotation_manager(phosh_shell_get_default())' \
    "$@" 2>&1 | grep -vE '^\[New LWP|^\[Thread debugging|^Using host libthread|^\[Switching|^#0 |^0x[0-9a-f]+ in '
}
case "${1:-}" in
  state)
    run_gdb -ex 'printf "STATE mode=%d claimed=%d desired=%d lock=%d inhibited=%d blanked=%d shell=%u\n", $rm->mode, $rm->claimed, $rm->desired_claim, $rm->orientation_locked, $rm->suggestion_inhibited, $rm->blanked, phosh_shell_get_state(phosh_shell_get_default())' \
      -ex 'p $rm->suggestion->orientation'
    ;;
  unlock)
    run_gdb -ex 'call (void) phosh_lockscreen_manager_set_locked((PhoshLockscreenManager*)phosh_shell_get_lockscreen_manager(phosh_shell_get_default()), 0)'
    ;;
  set-mode) run_gdb -ex "call (void) phosh_rotation_manager_set_mode(\$rm, $2)" ;;
  set-lock) run_gdb -ex "call (void) phosh_rotation_manager_set_orientation_locked(\$rm, $2)" ;;
  set-inhibit) run_gdb -ex "call (void) phosh_rotation_manager_set_suggestion_inhibited(\$rm, $2)" ;;
  *) echo "usage: $0 state|set-mode N|set-lock 0|1|set-inhibit 0|1" >&2; exit 2 ;;
esac
EOF
printf 'export G_MESSAGES_DEBUG=all\n' > "$TMP/.phoshdebug"

stop_app() {
  dc_ssh 'pkill -f "[p]1-fullscreen-test.py" 2>/dev/null || true; rm -f /tmp/p1-fullscreen-test.py /tmp/p1-app.log' >/dev/null 2>&1 || true
}

cleanup() {
  [ "$CLEANED" = 1 ] && return 0
  CLEANED=1
  trap - INT TERM EXIT
  echo
  echo "== 恢复原版 phosh / 清理测试环境 =="
  stop_app
  dc_ssh 'rm -f /usr/libexec/phosh /usr/local/share/elden-phosh-build.txt /home/xuqianhui1001/.phoshdebug /tmp/phosh2018-p1-ctl.sh /tmp/phosh-2018-p1 /tmp/p1-fullscreen-test.py /tmp/p1-app.log 2>/dev/null; apt-mark unhold phosh >/dev/null 2>&1 || true; if dpkg-divert --list 2>/dev/null | grep -q elden-phosh-override; then dpkg-divert --package elden-phosh-override --divert /usr/libexec/phosh.dpkg-dist --rename --remove /usr/libexec/phosh >/dev/null 2>&1 || true; fi; rm -f /usr/libexec/phosh.dpkg-dist; setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus systemctl --user unset-environment G_MESSAGES_DEBUG >/dev/null 2>&1 || true; systemctl restart greetd >/dev/null 2>&1 || true' >/dev/null 2>&1 || true
  restored=0
  for _ in $(seq 1 20); do
    sleep 2
    sha=$(dc_ssh 'sha256sum /usr/libexec/phosh 2>/dev/null | cut -d" " -f1' 2>/dev/null | tail -1 | tr -d '\r')
    if [ "$sha" = "$STOCK_SHA" ]; then restored=1; break; fi
  done
  if [ "$restored" = 1 ]; then say "restore=OK stock_sha=$STOCK_SHA"; else say "restore=CHECK_MANUALLY expected=$STOCK_SHA current=$sha"; fi
  if [ -n "${ORIG_LOCK:-}" ]; then
    dc_ssh "runuser -u xuqianhui1001 -- dbus-run-session -- gsettings set org.gnome.settings-daemon.peripherals.touchscreen orientation-lock $ORIG_LOCK >/dev/null 2>&1 || true" >/dev/null 2>&1 || true
    say "orientation_lock_restored=$ORIG_LOCK"
  fi
  if [ -n "${START_EPOCH:-}" ]; then
    dc_ssh "journalctl -b --since '@$((START_EPOCH-1))' --no-pager -o short-precise | grep -E 'phosh\\[[0-9]+\\]'" 2>/dev/null > "$LOG" || true
  fi
  # 收尾统一屏态终态：restore 之后熄屏并读回 drm_dpms=Off（防亮屏过夜）
  if ! teardown_screen; then [ "$RESULT" = PASS ] && RESULT=FAIL; fi
  rm -f "$MARKER" /tmp/elden-phosh-p1-test.active 2>/dev/null || true
  echo "已保存：$LOG"
  echo "摘要：$SUMMARY"
}

trap cleanup INT TERM EXIT
: > "$MARKER"
say "start_utc=$TS target_bin=$BIN_SHA stock_sha=$STOCK_SHA"

echo "== 1/6 健康检查与部署 P1 件（commit 7da0e3d7）=="
who=$(dc who 2>&1 | tee -a "$SUMMARY" | tail -20)
echo "$who" | grep -q '在线（Linux）' || { echo "设备不在线/不是 Linux" >&2; exit 1; }
cur=$(dc_ssh 'sha256sum /usr/libexec/phosh 2>/dev/null | cut -d" " -f1' | tail -1 | tr -d '\r')
if [ "$cur" != "$STOCK_SHA" ] && [ "$cur" != "$BIN_SHA" ]; then
  echo "当前 /usr/libexec/phosh sha=$cur 既非 stock 也非 P1 件，拒绝继续" >&2; exit 1
fi
ORIG_LOCK=$(dc_ssh 'runuser -u xuqianhui1001 -- dbus-run-session -- gsettings get org.gnome.settings-daemon.peripherals.touchscreen orientation-lock 2>/dev/null' 2>/dev/null | tail -1 | tr -d '\r')
[ "$ORIG_LOCK" = true ] || ORIG_LOCK=false
say "original_orientation_lock=$ORIG_LOCK"
dc put "$BIN" /tmp/phosh-2018-p1 --mode 755 >/dev/null
dc put "$ROOT/phosh/scripts/phosh-install.sh" /tmp/phosh-install.sh --mode 755 >/dev/null
if [ "$cur" != "$BIN_SHA" ]; then
  dc_ssh 'sh /tmp/phosh-install.sh --install /tmp/phosh-2018-p1' | tee -a "$SUMMARY" | tail -12
fi
dc put "$TMP/.phoshdebug" /home/xuqianhui1001/.phoshdebug --mode 644 --owner 1001:1001 >/dev/null
dc put "$TMP/phosh2018-p1-ctl.sh" /tmp/phosh2018-p1-ctl.sh --mode 755 >/dev/null
dc put "$TMP/p1-app.py" /tmp/p1-fullscreen-test.py --mode 755 >/dev/null
old_phosh_pid=$(dc_ssh 'pid=$(ps -eo pid=,comm= | awk "\$2==\"phosh\"{print \$1; exit}"); echo "${pid:-none}"' 2>/dev/null | tail -1 | tr -d '\r')
say "old_phosh_pid=${old_phosh_pid:-none}"
dc_ssh 'systemctl restart greetd >/dev/null 2>&1; echo restart_issued=1' >/dev/null
echo "等待 greetd/phosh 启动（必须等到旧 phosh 退出且新 pid 唯一稳定）…"
phosh_pid=""
for _ in $(seq 1 40); do
  sleep 2
  pids=$(dc_ssh 'ps -eo pid=,comm= | awk "\$2==\"phosh\"{print \$1}"' 2>/dev/null | tr -d '\r' | tr '\n' ' ' | xargs 2>/dev/null || true)
  n=$(printf '%s\n' "$pids" | wc -w)
  if [ "$n" = 1 ] && [ -n "$pids" ] && [ "$pids" != "${old_phosh_pid:-none}" ]; then
    sleep 2
    pids2=$(dc_ssh 'ps -eo pid=,comm= | awk "\$2==\"phosh\"{print \$1}"' 2>/dev/null | tr -d '\r' | tr '\n' ' ' | xargs 2>/dev/null || true)
    if [ "$pids2" = "$pids" ]; then phosh_pid=$pids; break; fi
  fi
done
[ -n "$phosh_pid" ] || { echo "phosh 未起或 pid 不稳定" >&2; exit 1; }
echo "phosh pid=$phosh_pid (old=$old_phosh_pid)"
dc_ssh "tr '\\0' '\\n' < /proc/$phosh_pid/environ | grep -q '^G_MESSAGES_DEBUG=all$' && echo debug_env=OK || echo debug_env=MISSING" | tail -1 | tee -a "$SUMMARY"
sleep 2
START_EPOCH=$(dc_ssh 'date +%s' | tail -1 | tr -d '\r')
START_EPOCH=$((START_EPOCH - 1))

echo "== 2/6 解锁屏幕（wtype space，避免 gdb 直调解锁崩溃）+ 置 SENSOR_SUGGEST + 横屏 transform=270 =="
unlocked=0
for _ in 1 2 3 4 5 6; do
  dc_ssh 'runuser -u xuqianhui1001 -- env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus wtype -k space' >/dev/null 2>&1 || true
  sleep 0.5
  if dc_ssh "journalctl -b --since '@$START_EPOCH' --no-pager -o short-precise | grep -qE 'Removing PHOSH_STATE_LOCKED|Shell state changed: 0$'" 2>/dev/null; then unlocked=1; break; fi
done
say "unlock_via_wtype=$unlocked"
# orientation-lock=false 走 gsettings（与 g_settings_bind 双向同步，不直调 gdb setter）
dc_ssh 'runuser -u xuqianhui1001 -- env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus gsettings set org.gnome.settings-daemon.peripherals.touchscreen orientation-lock false' >/dev/null 2>&1 || true
dc_ssh 'sh /tmp/phosh2018-p1-ctl.sh set-mode 2' 2>&1 | tee -a "$SUMMARY" | tail -8
sleep 1
dc_ssh 'runuser -u xuqianhui1001 -- env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 wlr-randr --output DSI-1 --transform 270' 2>&1 | tee -a "$SUMMARY" | tail -5
sleep 1
wait_for_log 'Setting mode: 2' 5 || say "set_mode_log=MISSING"

echo "== 3/6 基线（无全屏 app）：期望 inhibited=0, claimed=1, mode=SENSOR_SUGGEST =="
# 等 claim 完成（最多 10s）
wait_for_log 'Claimed accelerometer' 10 || true
base_state=$(gstate)
say "baseline_state"
printf '%s\n' "$base_state" | tee -a "$SUMMARY"
b_mode=$(state_field "$base_state" mode); b_claimed=$(state_field "$base_state" claimed); b_inh=$(state_field "$base_state" inhibited); b_shell=$(state_field "$base_state" shell)
say "baseline_vals mode=$b_mode claimed=$b_claimed inhibited=$b_inh shell=$b_shell"
[ "$b_mode" = 2 ] && [ "$b_claimed" = 1 ] && [ "$b_inh" = 0 ] && [ "$b_shell" = 0 ] || { say "baseline=FAIL"; RESULT=FAIL; }

echo "== 4/6 启动独占全屏 app，期望 inhibited=1 + 释放传感器 + 清建议 =="
dc_ssh 'runuser -u xuqianhui1001 -- env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus nohup python3 /tmp/p1-fullscreen-test.py >/tmp/p1-app.log 2>&1 & echo app_pid=$!' 2>&1 | tee -a "$SUMMARY" | tail -3
if wait_for_log 'Rotation suggestion inhibited: 1' 12; then
  say "inhibit_on_log=SEEN"
else
  say "inhibit_on_log=MISSING"
fi
sleep 0.5
full_state=$(gstate)
say "fullscreen_state"
printf '%s\n' "$full_state" | tee -a "$SUMMARY"
f_mode=$(state_field "$full_state" mode); f_claimed=$(state_field "$full_state" claimed); f_desired=$(state_field "$full_state" desired); f_inh=$(state_field "$full_state" inhibited)
say "fullscreen_vals mode=$f_mode claimed=$f_claimed desired=$f_desired inhibited=$f_inh"
FS_OK=0
[ "$f_mode" = 2 ] && [ "$f_claimed" = 0 ] && [ "$f_desired" = 0 ] && [ "$f_inh" = 1 ] && FS_OK=1
if [ "$FS_OK" = 1 ]; then say "fullscreen=PASS"; else say "fullscreen=FAIL"; RESULT=FAIL; fi
if ! wait_for_log 'Claiming accelerometer: 0' 5 || ! wait_for_log 'Released accelerometer' 5; then
  say "release_log=MISSING"; RESULT=FAIL
else
  say "release_log=SEEN"
fi

echo "== 5/6 关闭全屏 app，期望 inhibited=0 + 重新 claim + 建议恢复 =="
stop_app
if wait_for_log 'Rotation suggestion inhibited: 0' 12; then
  say "inhibit_off_log=SEEN"
else
  say "inhibit_off_log=MISSING"
fi
wait_for_log 'Claimed accelerometer' 10 || true
sleep 0.5
restored_state=$(gstate)
say "after_close_state"
printf '%s\n' "$restored_state" | tee -a "$SUMMARY"
r_mode=$(state_field "$restored_state" mode); r_claimed=$(state_field "$restored_state" claimed); r_desired=$(state_field "$restored_state" desired); r_inh=$(state_field "$restored_state" inhibited)
say "after_close_vals mode=$r_mode claimed=$r_claimed desired=$r_desired inhibited=$r_inh"
RS_OK=0
[ "$r_mode" = 2 ] && [ "$r_claimed" = 1 ] && [ "$r_desired" = 1 ] && [ "$r_inh" = 0 ] && RS_OK=1
if [ "$RS_OK" = 1 ]; then say "after_close=PASS"; else say "after_close=FAIL"; RESULT=FAIL; fi
if [ "$FS_OK" = 1 ] && [ "$RS_OK" = 1 ] && [ "$b_mode" = 2 ] && [ "$b_claimed" = 1 ] && [ "$b_inh" = 0 ] && [ "$b_shell" = 0 ]; then RESULT=PASS; fi

echo "== 6/6 汇总并恢复 =="
dc_ssh "journalctl -b --since '@$START_EPOCH' --no-pager -o short-precise | grep -E 'phosh\\[[0-9]+\\]'" 2>/dev/null > "$TMP/journal.txt" || true
cp -f "$TMP/journal.txt" "$LOG"
{
  echo "== P1 真机摘要（$TS）=="
  echo "log=$LOG lines=$(wc -l < "$LOG" | tr -d ' ')"
  echo "-- P1 shell debug --"
  grep -E 'Rotation suggestion inhibited:' "$LOG" | tail -10 || true
  echo "-- 建议/claim 事件 --"
  grep -E 'Rotation suggestion:|Claiming accelerometer|Claimed accelerometer|Released accelerometer|Ignoring stale|Failed to claim' "$LOG" | tail -40 || true
  echo "-- 计数 --"
  echo "inhibit_on=$(grep -c 'Rotation suggestion inhibited: 1' "$LOG") inhibit_off=$(grep -c 'Rotation suggestion inhibited: 0' "$LOG") accepted=$(grep -cE 'Rotation suggestion [0-9]+ accepted' "$LOG")"
  echo "released=$(grep -c 'Released accelerometer' "$LOG") failed_claim=$(grep -c 'Failed to claim accelerometer' "$LOG") stale=$(grep -c 'Ignoring stale claim result' "$LOG")"
  echo "RESULT=$RESULT"
} >> "$SUMMARY"
cleanup
trap - INT TERM EXIT
cat "$SUMMARY"
[ "$RESULT" = PASS ]
