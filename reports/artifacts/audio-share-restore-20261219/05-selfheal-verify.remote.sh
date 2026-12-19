#!/bin/bash
# 05-selfheal-verify.remote.sh — 设备侧只读/启一次自愈 unit 的验收脚本（在设备上以 root 跑）
set -u
U="runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001"
echo "== selfheal 四件 =="
ls -l /usr/local/sbin/wait-alsa-card-ready.sh /usr/local/sbin/wireplumber-alsa-selfheal.sh \
      /etc/systemd/user/wireplumber.service.d/50-wait-alsa.conf \
      /etc/systemd/user/wireplumber-alsa-selfheal.service 2>&1
echo "== is-enabled =="
$U systemctl --user is-enabled wireplumber-alsa-selfheal.service 2>&1
echo "== start 一次（当前会话无真 sink 才会去重启 wireplumber；现态有 Speaker，应无动作） =="
$U systemctl --user start wireplumber-alsa-selfheal.service 2>&1 || echo "start-rc=$?"
$U systemctl --user show wireplumber-alsa-selfheal.service -p ActiveState -p SubState -p Result -p ExecMainStatus -p NRestarts 2>&1
echo "== drop-in 生效（ExecStartPre + DropInPaths） =="
$U systemctl --user show wireplumber.service -p DropInPaths -p ExecStartPre 2>&1
echo "== 当前音频节点 =="
$U wpctl status 2>/dev/null | sed -n '/Sinks:/,/Sources:/p'
