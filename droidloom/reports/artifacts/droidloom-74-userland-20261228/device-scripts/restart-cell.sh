#!/bin/sh
# restart-cell.sh — 真重启 cell（droidloomd + 用户 droidloom.service，同 droidloom-74-upgrade.sh stop_all/start_all 口径）
# 读回 ready/双绿：primary = journal(--since T0) 'Android is ready' 或 adb sys.boot_completed=1；
#                  ctl     = droidloomctl status 含 ready；
# 并确认 adb 在 stop 后消失（证明不是陈旧态）。POSIX sh，设备 root 跑。
set -u
U=xuqianhui1001
UE="HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"
SER=10.177.0.2:5555
as_user() { runuser -u "$U" -- env $UE "$@"; }

T0=$(date -u +%s)
echo "t0_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ) boot_id=$(cat /proc/sys/kernel/random/boot_id)"
echo "pre_ctl=$(as_user timeout -k 5 20 droidloomctl status 2>/dev/null | tail -1)"

echo "-- stop"
as_user timeout -k 5 30 systemctl --user stop droidloom.service; echo "user_stop_rc=$?"
systemctl stop droidloomd.service; echo "sys_stop_rc=$?"

gone=no; i=0
while [ "$i" -lt 30 ]; do
  if ! adb devices 2>/dev/null | grep -q '10\.177\.0\.2.*device'; then gone=yes; break; fi
  i=$((i+2)); sleep 2
done
echo "adb_gone=$gone after=${i}s"

echo "-- start"
systemctl start droidloomd.service; echo "sys_start_rc=$?"
as_user timeout -k 5 20 systemctl --user reset-failed droidloom.service >/dev/null 2>&1 || true
as_user timeout -k 5 30 systemctl --user start droidloom.service; echo "user_start_rc=$?"

echo "-- wait double green (poll 5s, up to 240s)"
prim=0; ctl=0; i=0
while [ "$i" -lt 240 ]; do
  st=$(as_user timeout -k 5 20 droidloomctl status 2>/dev/null) || st=""
  if printf '%s' "$st" | grep -qi ready; then ctl=1; else ctl=0; fi
  prim=0
  if as_user timeout -k 5 20 journalctl --user -u droidloom.service --since "@$T0" -o cat 2>/dev/null | grep -q 'Android is ready'; then prim=1; fi
  if [ "$prim" = 0 ] && [ "$(timeout -k 3 8 adb -s "$SER" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r\n')" = 1 ]; then prim=1; fi
  if [ "$prim" = 1 ] && [ "$ctl" = 1 ]; then echo "DOUBLE_GREEN at ${i}s"; break; fi
  i=$((i+5)); sleep 5
done
echo "final_primary=$prim final_ctl=$ctl elapsed=${i}s"
echo "ctl_status=$(as_user timeout -k 5 20 droidloomctl status 2>/dev/null | tail -1)"
echo "adb_devices:"; adb devices 2>&1 | tail -n +2
echo "boot_completed=$(timeout -k 3 8 adb -s "$SER" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r\n')"
echo "failed_units=$(systemctl --failed --no-legend 2>/dev/null | wc -l)"
echo "user_failed_units=$(as_user timeout -k 5 20 systemctl --user --failed --no-legend 2>/dev/null | wc -l)"
echo "droidloomd_active=$(systemctl is-active droidloomd.service 2>&1)"
echo "user_droidloom_active=$(as_user timeout -k 5 15 systemctl --user is-active droidloom.service 2>&1)"
echo "boot_id_after=$(cat /proc/sys/kernel/random/boot_id)"
