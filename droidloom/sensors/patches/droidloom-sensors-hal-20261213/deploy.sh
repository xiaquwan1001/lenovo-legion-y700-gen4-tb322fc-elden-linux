#!/usr/bin/env bash
# deploy.sh — 把注入过 sensors HAL 的 vendor 镜像部署到在役 cell 并跑三级判据（r94 / T131 路 B）
#
# 部署语义（**不动既有件**）：新镜像另起文件名 vendor-r94-sensors.img，只把 cell.json 的
#   vendor_image 指过去 ⇒ 回滚 = 把 cell.json 改回 + 重启 cell。
# 用法：
#   out/sensors-r94/deploy.sh deploy     # 上传 + 改 cell.json + 重启 + 判据
#   out/sensors-r94/deploy.sh rollback   # 恢复 cell.json + 重启
#   out/sensors-r94/deploy.sh check      # 只跑判据（不重启）
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IMG="${IMG:-$HERE/vendor-r94-sensors.img}"
EDITOR="$HERE/edit-cell-json.py"
HOST=root@192.168.7.1
SER=10.177.0.2:5555
REMOTE_IMG="${REMOTE_IMG:-/usr/lib/droidloom/images/images/vendor-r94-sensors.img}"
CELL_JSON=/etc/droidloom/cell.json
LOCK="$HERE/.deploy.lock"

say() { printf '\n[%s] %s\n' "$(date +%H:%M:%S)" "$*"; }
dev() { timeout -k 5 120 ssh -o BatchMode=yes "$HOST" "$@"; }
cell() { timeout -k 5 160 ssh -o BatchMode=yes "$HOST" "timeout -k 5 140 adb -s $SER shell '$*'"; }
lock() { exec 9>"$LOCK"; flock -w 600 9 || { echo "FATAL: 设备锁被占" >&2; exit 2; }; }
restart_cell() {
  # 唯一可靠的重启路径 = 桌面属主(1001)的 user unit（PITFALLS #920）：
  #   root 或 su 下跑 `droidloomctl restart` 会走 package setup 并以 EACCES/“desktop owner” 失败，
  #   报“runtime was not started”但旧实例仍在跑（假重启）。systemctl --user restart 才是真重启。
  local rc=0
  timeout -k 10 700 ssh -o BatchMode=yes "$HOST" "timeout -k 10 400 su xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user restart droidloom.service'" 2>&1 | tail -3 || rc=$?
  sleep 8
  timeout -k 10 700 ssh -o BatchMode=yes "$HOST" "timeout -k 10 400 su xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 droidloomctl wait'" 2>&1 | tail -3 || rc=$?
  return $rc
}

l1() { say "L1 devInitCheck（期望 0，且无 'No Sensors on the device'）"; cell 'dumpsys sensorservice | head -3' 2>&1 | tail -5; }
l2() {
  say "L2 HAL 服务与进程"
  cell 'service list | grep -i "android.hardware.sensors"' 2>&1 | tail -3
  cell 'service list | grep -c "android.hardware.sensors"' 2>&1 | tail -1
  # 字符组避免自匹配（本项目坑：grep -f 自匹配）
  cell 'for p in /proc/[0-9]*; do tr "\000" " " < $p/cmdline 2>/dev/null; echo; done | grep -c "[a]ndroid\.hardware\.sensors-service"' 2>&1 | tail -2
}
l3() {
  say "L3-a 传感器列表"
  cell 'dumpsys sensorservice | grep -A12 "Sensor List:"' 2>&1 | head -16
  # 无客户端时 framework 会关闭数据流（实测 21:31 `activate 1=0`）⇒ 无客户端时"事件不涨"不是红；F2 需先 activate
  say "L3-c 事件计数（两次取样，间隔 6 s；无 active client 时不涨属正常）"
  n1=$(cell 'dumpsys sensorservice | grep -c "Recent Sensor events"' 2>/dev/null | tr -dc '0-9')
  sleep 6
  n2=$(cell 'dumpsys sensorservice | grep -c "Recent Sensor events"' 2>/dev/null | tr -dc '0-9')
  echo "events n1=$n1 n2=$n2"
  say "L3-c2 Recent Sensor events 原文尾部"
  cell 'dumpsys sensorservice | grep -A4 "Recent Sensor events" | tail -10' 2>&1 | tail -12
}
kmsg() { say "HAL/kmsg 相关尾部"; dev "timeout -k 5 60 adb -s $SER shell 'dmesg | tail -120 | grep -i -E \"sensor|avc\"'" 2>&1 | tail -25; }
# L0 一致性（r95）：声明面条数 == HAL 列表台数 —— 参考实现版（10 台 vs 3 条）就是本条的反例
l0() {
  say "L0 一致性：声明面条数 == HAL 列表台数"
  nf=$(cell 'pm list features | grep -c "android.hardware.sensor"' 2>/dev/null | tr -dc '0-9')
  ns=$(cell 'dumpsys sensorservice | grep -o "Total [0-9]* h/w sensors"' 2>/dev/null | tr -dc '0-9' | head -1)
  echo "features=$nf  hw_sensors=${ns:-0}"
  if [ -z "$nf" ] || [ "$nf" != "${ns:-0}" ]; then
    echo "L0 FAIL：声明面与 HAL 列表不一致（HAL 多暴露的类型会被 app 当已支持）"; L0_RC=1
  else
    echo "L0 PASS: $nf == ${ns:-0}"; L0_RC=0
  fi
}
# 投影在位性（r95）：缺了 HAL 列表为空（第一次部署的真因）
proj_check() {
  say "投影在位性（/var/lib/droidloom-sensors -> /droidloom/sensors）"
  timeout -k 5 60 scp -q "$HERE/enable-sensors-projection.py" "$HOST:/tmp/" 2>/dev/null
  dev "python3 /tmp/enable-sensors-projection.py $CELL_JSON --check" 2>&1 | tail -2
}

case "${1:-deploy}" in
check) lock; proj_check; l0; l1; l2; l3 ;;
deploy)
  lock
  say "0 前置：镜像与设备现态"
  [ -f "$IMG" ] || { echo "FATAL: 缺 $IMG" >&2; exit 2; }
  sha256sum "$IMG"
  dev "python3 -c \"import json;print('cell.json vendor_image =',json.load(open('$CELL_JSON'))['vendor_image'])\""
  dev "df -h /usr/lib/droidloom | tail -1"
  say "1 上传新镜像（1 GiB；远端 sha 相同则跳过）"
  LOCAL_SHA=$(sha256sum "$IMG" | cut -d' ' -f1)
  REMOTE_SHA=$(dev "sha256sum $REMOTE_IMG 2>/dev/null | cut -d' ' -f1" 2>/dev/null | tr -d '\r')
  if [ "$LOCAL_SHA" = "$REMOTE_SHA" ]; then
    echo "远端已是同一镜像（$REMOTE_SHA），跳过上传"
  else
    timeout -k 10 1800 scp -q "$IMG" "$HOST:$REMOTE_IMG" || { echo "FATAL: scp 失败" >&2; exit 2; }
    dev "sha256sum $REMOTE_IMG" 2>&1 | tail -2
  fi
  say "2 备份 cell.json 并改 vendor_image"
  CELL_SHA_BEFORE=$(dev "sha256sum $CELL_JSON | cut -d' ' -f1" 2>/dev/null | tr -d '\r')
  timeout -k 5 60 scp -q "$EDITOR" "$HOST:/tmp/edit-cell-json.py"
  dev "cp -a $CELL_JSON $CELL_JSON.r94-bak.\$(date +%Y%m%dT%H%M%S) && ls -1t $CELL_JSON.r94-bak.* | head -1"
  dev "python3 /tmp/edit-cell-json.py $CELL_JSON $REMOTE_IMG"
  say "2b 目录投影（幂等；r95 坑：缺投影 ⇒ 列表为空）"
  timeout -k 5 60 scp -q "$HERE/enable-sensors-projection.py" "$HOST:/tmp/" || { echo "FATAL: scp 投影脚本失败" >&2; exit 2; }
  dev "python3 /tmp/enable-sensors-projection.py $CELL_JSON" 2>&1 | tail -2
  say "3 重启 cell（systemctl --user restart droidloom.service）"
  restart_cell
  CELL_SHA_AFTER=$(dev "sha256sum $CELL_JSON | cut -d' ' -f1" 2>/dev/null | tr -d '\r')
  echo "cell.json sha before=$CELL_SHA_BEFORE after=$CELL_SHA_AFTER"
  if [ -n "$CELL_SHA_AFTER" ] && [ "$(dev "stat -c %s $CELL_JSON" | tr -d '\r')" = 0 ]; then
    echo "FATAL: cell.json 被重启流程截空（PITFALLS #920），立即从备份恢复"; exit 3
  fi
  sleep 5
  say "5 adb 侧身份"
  dev "timeout -k 5 120 adb -s $SER shell id" 2>&1 | tail -2
  l0; l1; l2; l3; kmsg
  ;;
rollback)
  lock
  say "回滚：恢复基线 cell.json（/etc/droidloom/cell.json.r94-baseline，sha 5f7941…）+ 重启"
  dev "cp -a $CELL_JSON.r94-baseline $CELL_JSON && chmod 600 $CELL_JSON && python3 -c \"import json;print('vendor_image =',json.load(open('$CELL_JSON'))['vendor_image'])\" && sha256sum $CELL_JSON"
  restart_cell
  sleep 3; l1
  ;;
*) echo "用法: $0 {deploy|rollback|check}" >&2; exit 2 ;;
esac
