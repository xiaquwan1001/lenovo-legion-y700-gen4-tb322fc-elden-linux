# #917 `pkill -x ydotoold` 停不掉它（user unit `ydotool.service` 有 Restart=always）

**现象（2026-12-13 r93，E3 A/B 首次跑）**：按 `reports/input-sim-feasibility-r77-20261211.md` §E3 的
`pkill -x ydotoold; sleep 1; ps -eo comm | grep -cx ydotoold` 执行，计数**仍是 1**，随后
`ds-probe` 仍报 `capabilities: 4 / keyboard: yes` ⇒ 如果只看探针输出，会把 A/B 判成「无差异」（假阴性）。

**根因**：设备上 `ydotoold` 由**用户级** systemd 单元管：
`cgroup = /user.slice/user-1001.slice/user@1001.service/app.slice/ydotool.service`（`Restart=always`）。
root 侧 `pkill` 杀掉后单元立刻拉起；且此后再手工 `nohup ydotoold` 就变成**两个 daemon**（实测 358598 + 359053），
两个都抢同一个 socket。

**正确口径（停/起都走单元）**：
```sh
ssh root@192.168.7.1 'su -l xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001 systemctl --user stop ydotool.service"'
# 恢复：
ssh root@192.168.7.1 'su -l xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001 systemctl --user start ydotool.service"'
```
- root 直连 `systemctl --user` 会报 `Failed to connect to user scope bus … Operation not permitted` ⇒ 必须 `su -l`。
- 顺带：`pkill -x` 之前要 `systemctl --user stop`，否则任何「停掉假鼠标源」的取证都不可信（与 #916 同一族）。

**复核读数（2026-12-13 16:0x，`scripts/device-lock.sh` 内）**：
A（单元 active）`capabilities: 4 (0x4) / keyboard: yes`、`/proc/bus/input/devices` 8 个；
B（单元 stop）`capabilities: 0 (0x0) / keyboard: no`、7 个；A2（单元 start）回到 A 的读数、`pgrep -x ydotoold` = 1。
