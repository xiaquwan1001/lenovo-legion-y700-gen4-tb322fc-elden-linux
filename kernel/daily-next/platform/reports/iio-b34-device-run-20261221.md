# B34 iio-sensor-proxy 忙等 + SEGV：上机取证首轮（2026-12-21 12:50–13:15 CST）

> 状态：**P1（忙等一线证据）已拿到**；**P0（SEGV 真实 coredump）仍未捕获**（monitor + coredump 链路已布设并保持 armed，等设备在线续跑）。
> 设备：TB322FC/elden，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；全部设备访问经 `device/scripts/device-lock.sh`。

## 0. 数字结论

| 项 | 结果 | 证据 |
|---|---|---|
| 忙等现场（重启前 pid 1628019） | **单核 100%**：5 s 内 utime+stime 增量 **500 ticks**（HZ=100） | `device/out/iio-b34/collect-20261221-125133` |
| strace 摘要 | **100% 时间在 ppoll**：186,605 次 / 3.08 s（另一次快照 393,021 次 / 11.05 s） | `…-manual-1628019/strace-summary.txt`、`…-spin-1628019/strace-summary.txt` |
| gdb 主线程栈 | `g_main_context_iteration` → `libssc.so.2` → **`ssc_sensor_proximity_open_sync()`**（同步打开 proximity 内循环） | `…-manual-1628019/gdb-bt.txt` |
| live gcore | **47,036,984 B**（`live.core`，两份快照各一份）+ 全量 `/proc/PID`/4 线程 | 同上 |
| 进程响应性 | 重启时 `systemctl restart` 让旧 pid 停在 `deactivating` 约 **80 s**（SIGTERM 不退出，靠超时 SIGKILL） | `monitor.log`（12:55:55→12:56:39） |
| arm 布设 | systemd-coredump/gdb/strace 齐；coredump 正对照 **+1 core 文件** / 负对照（LimitCORE=0）**0 新 core 文件**；采样器正对照 **pos=1** / 负对照 **neg=0** | `device/out/iio-b34/arm-20261221-125452.log` |
| 重启后新 pid 1807117 / 1110 | 启动后 **0.0% CPU**（71 s 时 6 ticks）⇒ 忙等不是「启动即必现」，需触发/时间窗 | `monitor.log`、`check`/`status` 读数 |
| SEGV coredump | **未捕获**（首轮未再崩）；core_pattern 指向 `/usr/lib/systemd/systemd-coredump`、`LimitCORE=infinity`、coredumpctl 可用、timer active 已持久化 | 设备现态 |

## 1. 关键发现

1. **忙等位置已定位到 libssc 侧**：主线程并非纯用户态死循环，而是 `ssc_sensor_proximity_open_sync()` 反复 `g_main_context_iteration` → `ppoll`（186k~393k 次/数秒），100% 单核；`HasProximity=b false` 首次 attach 失败即与此同链（见 hexagonrpc 报告）。
2. **忙等可跨小时持续**：旧 pid 自 10:43:05 起，到 12:50 已累计 CPU 约 64% 均值（live %CPU 63.9，`time 01:21:30` / `elapsed 7645 s`），并在 12:50–12:55 瞬时 99–104%。
3. **重启（SIGTERM）不能立即终止它**：旧 pid 在 `deactivating` 卡 ~80 s 直到 systemd 超时 SIGKILL；新实例起来后 0% CPU、三属性 true。
4. **修了工具两处口径 bug（已落脚本）**：
   - `iio-b34.sh` reorg 后路径（ROOT/out/device-ctl/scripts）修正；`dssh/dctl` 补 `S_TIMEOUT`（否则 device-ctl 内层 10 s 把 apt/restart 腰斩）。
   - arm 正/负对照改用上传的 `/tmp/b34-segv.sh`（原内联 `$$` 转义在多层 ssh 下变成非法参数导致假红）；计数改按 `/var/lib/systemd/coredump` **core 文件数**（systemd-coredump 对 LimitCORE=0 仍记 "none" 记录，按 coredumpctl 行数会假红）；`LimitCore`→`LimitCORE` 属性名。
   - 受控重启步 `BOX=60→180`（覆盖 SIGKILL 等待 ~80 s）。

## 2. 证据路径（宿主）

- 采集包：`device/out/iio-b34/collect-20261221-125133/`（首次忙等现场）、`device/out/iio-b34/collect-20261221-125857/`（arm 后 spin+crash 快照）、`device/out/iio-b34/collect-20261221-131525/`（最终状态）；每包含 `export.tar.zst` + `SHA256SUMS` + `bundle/`。
- 设备侧：`/var/lib/iio-b34/{ARMED.txt,monitor.log,events/}`；timer `elden-iio-b34-monitor.timer` 保持 active；`/usr/local/sbin/iio-b34-{monitor,snapshot}` 已部署。
- 原始现场快照：`events/20261221-125054-manual-1628019/`（gdb+strace+47 MB live.core）、`…125529-spin-1628019/`。
- 报告/脚本：`kernel/sensors/scripts/iio-b34{.sh,-monitor.sh,-snapshot.sh,-monitor.service,-monitor.timer}`。

## 3. 设备现态（交回）

- 生产基线已恢复：`elden-sensorspd` enabled/active（`ExecMainStartTimestamp=13:10:43`）、`iio-sensor-proxy` active（pid 1110，0.2% CPU）、三属性 true/true/true、`systemctl --failed=0`、旧二进制 sha `55ac86a0…`（68704 B）、overlay 4 文件（18628/6851/3/9）。
- B34 取证件保持 armed：core_pattern 指向 systemd-coredump、`LimitCORE=infinity` drop-in 在、timer active；重启后新 iio 进程待触发/等待 SEGV。
- 回滚：`kernel/sensors/scripts/iio-b34.sh disarm --yes`；core_pattern/drop-in 回滚命令见设备 `/var/lib/iio-b34/ARMED.txt`。

## 4. 未解 / 下一步

- **SEGV 真实 coredump（P0）未捕获**：保持设备在线，timer 每 10 s 采样；崩后 `events/*-crash-*` 与 coredump 自动落盘，再 `collect` + 按采集到的 binary/libssc sha 备 `-g` 符号离线分析。
- **触发条件（P2/P3）**：启动后 0% ⇒ 忙等非必现；现有证据指向 proximity open（`ssc_sensor_proximity_open_sync`）路径；下一步可在单变量矩阵里复现（等待自然触发 / 客户端 proximity claim 单变量实验）。
- monitor 在测试 reboot 间记录了数条 `*-crash-*` 快照，来源是测试重启时 iio `active↔inactive` 状态转换，不是 SIGSEGV。
