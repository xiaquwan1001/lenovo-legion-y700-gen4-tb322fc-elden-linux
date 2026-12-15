# r108 lane B · RESET-INSTRUMENT 回执

## 1. 结论
PASS — 设备侧 `elden-hb.service`（每 10 s 写 `/dev/kmsg`：`elden-hb up= load= proc= freq=;`）与 hub 侧 `hub-tick.timer`（每 60 s 追加 `ts load1 pi进程数` 到 `~xuqianhui1001/.pi/hub-tick.log`）已部署、enable、active；经一次计划内 `systemctl reboot` 实测：心跳行被 pstore/blk console 归档（8 条，间隔 10.005 s）、ABL 新件留存、无 console 风暴/无自激。全程 `scripts/device-lock.sh -w 900` 持锁；未改内核/槽位/引导、未开 PMIC 硬看门狗、未在设备编译。

## 2. 产物路径
- 报告：`reports/reboot-r108-instrument-20261215.md`
- 原始日志/编排/备份/staging：`out/reboot-r108-instrument/{logs,backup,staging,run.sh,run2.sh}`
- 证据清单与回滚/读取命令：`reports/artifacts/reboot-r108-instrument/manifest.txt`
- 设备侧新增件：`/usr/local/sbin/elden-hb.sh`、`/etc/systemd/system/elden-hb.service`（enabled）、`~xuqianhui1001/.local/bin/hub-tick.sh`、`~xuqianhui1001/.config/systemd/user/hub-tick.{service,timer}`（timer enabled）、`~xuqianhui1001/.pi/hub-tick.log`

## 3. 关键数字
- 部署前目标路径 6 个全 `ABSENT`；基线 unit sha 部署前后一致（`elden-probe.service` `fd7193a2…`、`pstore-catch.service` `12bc85c6…`、`abl-dump.service` `85b2a54e…`、`pstore-catch.sh` `5e455a19…`）
- 新件 sha256：`elden-hb.sh` `cc287290…12385`、`elden-hb.service` `eb63c003…b04a`、`hub-tick.sh` `789f452a…d206`、`hub-tick.service` `6ce31aa9…3319`、`hub-tick.timer` `881f9d7a…9684`（设备 = 宿主 staging）
- 心跳间隔：7 个相邻间隔 10.0038–10.0063 s（均值 **10.005 s**）；格式检查 8/8 匹配
- 风暴判据：10 s 窗口 `dmesg` +1~2 行、`load1` 0.23→0.33、`printk` 仍 `1 4 1 7`；journal +109/10 s 归因既有 `iio-sensor-proxy`（100/10 s）
- 跨重启：boot_id `c298aa27-9ff3-4fb8-9177-b9b0c7ccf45e` → `49f3360c-428c-4b45-8cc9-e7d0d1c10fb2`；`/var/log/pstore/20261215-133148-console-pstore_blk-0`（294 214 B）内 `elden-hb` = **8 条**（`up=13856…13926`），末 3 行是 `systemd-shutdown`（干净重启）；`/var/log/elden-abl/1797312697-49f3360c.img`（8 388 608 B）留存、img 计数 20
- 重启后 `elden-hb.service` active、`systemctl --failed` 空、dmesg 心跳 ≥2 条（`up=10,20…`，13:34 已 11 条）；`hub-tick.timer` enabled+active，日志 6 行（含重启后 13:32/13:33/13:34）
- 回滚：`systemctl disable --now elden-hb.service; rm -f /etc/systemd/system/elden-hb.service /usr/local/sbin/elden-hb.sh; systemctl daemon-reload`；hub：`su -s /bin/sh xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user disable --now hub-tick.timer'` + 删 3 件与日志
- 下次硬复位读取：`f=$(ls -1t /var/log/pstore/*-console-pstore_blk-0 | head -1); grep -a 'elden-hb' "$f" | tail -10; tail -5 "$f"`

## 4. 复现命令
```bash
cd /home/xuqianhui/y700-elden
# 部署+验证+计划内重启（已执行；脚本幂等性未保证，重跑前先回滚）
scripts/device-lock.sh -w 900 bash out/reboot-r108-instrument/run.sh      # 阶段 1-4 成功
scripts/device-lock.sh -w 900 bash out/reboot-r108-instrument/run2.sh     # 阶段 5-9（run.sh 已修 trssh，也可整跑）
# 只读复核
scripts/device-lock.sh -w 900 ssh -o BatchMode=yes elden-root 'systemctl is-active elden-hb.service; systemctl --failed; dmesg | grep elden-hb | tail -3; f=$(ls -1t /var/log/pstore/*-console-pstore_blk-0 | head -1); grep -ac "elden-hb up=" "$f"; ls -1t /var/log/elden-abl/*.img | head -1'
scripts/device-lock.sh -w 900 ssh -o BatchMode=yes elden-root 'su -s /bin/sh xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001 systemctl --user is-active hub-tick.timer"; tail -5 /home/xuqianhui1001/.pi/hub-tick.log'
```
