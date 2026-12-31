# B34 续测：iio-sensor-proxy.service failed 态 + coredump 链路实测（2026-12-21 13:57）

> 状态：**已上机验证（受控注入 SIGSEGV）**；自然 SEGV 根因仍未证实。
> 关联：`kernel/daily-next/platform/reports/iio-b34-evidence-plan-20261221.md`、B34。

## 1. 结论（数字）

| 项 | 实测 | 出处 |
|---|---|---|
| 触发 | `kill -SEGV 1110`（MainPID，13:57:16 CST） | 本次会话 device-lock 下命令 |
| unit 态 | `is-active=failed`，`ActiveState=failed`，`Result=core-dump`，`ExecMainStatus=11` | `systemctl show iio-sensor-proxy` |
| coredump | `3e56a953b5f54ac0bdaff0a22623fd2c`，SIGSEGV present，358.3K，Unit=iio-sensor-proxy.service，Storage=`/var/lib/systemd/coredump/core.iio-sensor-prox.0.ede3b53e…1110…zst` | `coredumpctl list/info 1110` |
| 采样器 | 13:57:20 落 `events/20261221-135720-crash-1110/`（DONE，meta `Result=core-dump`/`ExecMainStatus=11`）；monitor.log `event-crash prev_pid=1110 state=failed` | `/var/lib/iio-b34/monitor.log` |
| gdb core | `bt` 非空：Thread 1 `#1 ppoll (libc) ← g_main_loop_run ← iio-sensor-proxy+0x51cc`；PC=`0xff050a4f35e8`（libc svc） | `device/out/iio-b34/gdb-coredump-13:58.log`，解包件 `device/out/iio-b34/collect-20261221-135752/` |
| failed units | `systemctl --failed` = 1（仅 `iio-sensor-proxy.service`） | 同上 |

注：本次 SEGV 是**受控注入**（`si_code: SI_USER`），用于验收「崩后 unit 进入 failed + coredump 落盘 + 采样器 crash 快照」链路；**不是** 12-20 自然崩溃的根因证据。

## 2. 自然忙等证据（12:52 已采，摘要）

- 活进程 `gdb-bt`：Thread 1 `ppoll ← g_main_context_iteration ← libssc.so.2 ← ssc_sensor_proximity_open_sync ← iio-sensor-proxy`。
- `strace -f -c -p`（8 s）：`ppoll` **186605 次 / 3.082 s**，占比 100% ⇒ 体现为 `libssc` 同步 open 路径空转轮询（`monitor.log` trigger-spin util_pct=99，pid 1628019）。
- 样本在 `device/out/iio-b34/collect-20261221-125133/bundle/var-lib-iio-b34/events/20261221-125054-manual-1628019/{gdb-bt.txt,strace-summary.txt,live.core}`。

## 3. 回滚 / 现存状态

- 设备现态：`iio-sensor-proxy.service` **failed**（保留供观察）；`elden-iio-b34-monitor.timer` active；`elden-sensorspd` disabled/inactive；`hexagonrpcd` masked（B35 restore 基线）。
- 采样器撤除：`kernel/sensors/scripts/iio-b34.sh disarm --yes`（保留 `/var/lib/iio-b34` 证据）。
- coredump drop-in 回滚：`rm -f /etc/systemd/system/iio-sensor-proxy.service.d/10-b34-core.conf && systemctl daemon-reload`。
- 恢复代理运行：`systemctl start iio-sensor-proxy`（非脚本自动动作）。

## 4. 待办

- 自然 SEGV 复现（需服务恢复 active 后等 trigger-spin 演化）仍**未证实**；当前证据只能证明「忙等发生在 libssc proximity open 同步路径」与「崩后 failed/coredump/采样链路可用」。
