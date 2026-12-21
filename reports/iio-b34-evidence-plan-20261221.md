# B34 取证方案：iio-sensor-proxy 疑似忙等 + SEGV（一手资料）

> 状态：**方案与工具已备，未上机**（平板由用户带走；上机需设备窗 + 用户放行）。
> 关联：ledger **B34**、`TASKS/dim/D22.md`、`reports/hw-route3-exec-20261220.md` §4。
> 离线自检：`scripts/iio-b34.sh --selftest` = **9/9 PASS**（fixture 假 `/proc` 正/负对照，零设备访问）。

## 0. 已有一手事实（2026-12-21 现场只读 + 重启，见 B34 note）

| 项 | 实测 | 出处命令 |
|---|---|---|
| unit 形态 | `Type=dbus`、`static`、**无 Restart=** ⇒ 崩后不自起，直接 failed | `systemctl cat iio-sensor-proxy.service` |
| 崩溃 | 2026-12-20 18:56:34 CST `signal=11/SEGV`；`Duration=3h24m52.9s` | `systemctl status` / journal |
| CPU | `3h24m25.853s / 3h24m52.938s` = **单核 ≈99.8%**（从启动就满载，疑似忙等） | 同上 `Consumed` 行 |
| 日志 | 该 boot 该 unit 仅 5 行 systemd 事件，**无应用日志** | `journalctl -b -u ... | wc -l` |
| 现态 | 12-21 10:43:05 CST 手工重启后 `active`；三属性 `true/true/true`；20 s CPU `0 ticks`（hz=100） | `busctl get-property …`、`/proc/<pid>/stat` |
| coredump | `core_pattern=core`、`systemd-coredump` inactive、`coredumpctl` 缺、`/var/lib/systemd/coredump` 空、全盘无 core | `scripts/iio-b34.sh check` 待跑 |
| 同秒旁证 | 18:56:33 kernel 有 `ydotoold` 创建 `input39` + novatek 面板固件下载（因果**未证实**） | `journalctl -k` |
| 软件身份 | `iio-sensor-proxy 3.9-1`（`NEEDED libssc.so.2`）、`libssc2 0.4.4-2.1`；后端 = SSC/QRTR | `ldd` / `dpkg -s` |

**尚未知（取证目标）**：触发条件（启动即忙等？什么外部事件/claim 态触发？）、忙等位置（libssc 回调 / GLib main loop / 轮询 timer）、SEGV 栈与内存破坏点、忙等与 SEGV 是否同根因。

## 1. 取证目标与判据（先定怎么算成功）

| 优先级 | 目标 | 成功判据（可核） |
|---|---|---|
| P0 | 崩因一手证据 | 拿到 iio-sensor-proxy 的 coredump（或 live gcore）ELF core + `thread apply all bt full` 非空，含 PC/模块/符号或偏移；`coredumpctl info` 有 `signal 11` 与 unit 时间 |
| P1 | 忙等一线证据 | 忙等触发时抓到 `/proc/PID/{stat,stack,task/*}` + `strace -c` 摘要 + `gdb thread apply all bt`（+ 可选 `gcore`/`perf`），能区分「纯用户态死循环 vs 系统调用循环 vs 等锁」 |
| P2 | 触发时间线 | `monitor.log` 有事件前后 ≥10 min 心跳、pid/启动时间、unit 状态转换、journal kernel 旁证；能对回触发时刻前的客户端/会话/输入事件 |
| P3 | 可复现实验 | 至少 1 组单变量对照（如 claim 模式 / 会话态）给出「复现/未复现 + 时长 + CPU 读数」；未复现也是结论 |
| 写入 | 反证与阴性对照 | coredump 正/负对照与采样器正/负对照都过（防空门假绿） |

## 2. 方案结构（已落盘，全离线自检）

- **设备侧采样器** `scripts/iio-b34-monitor.sh`（POSIX sh，timer 每 10 s `--once`，只读）
  - 读 `/proc/<MainPID>/stat` 瞬时占比（阈值 70%）连续 3 次，或新 pid 生命周期均值 ≥70%（已运行 ≥30 s，覆盖「启动即满载」形态）⇒ 调快照。
  - 检测 `active → failed/inactive` 转变 ⇒ 调 `crash` 快照（每次转变一次）。
  - 心跳落 `/var/lib/iio-b34/monitor.log`；冷却 600 s、最多 30 次事件、剩余 <512 MiB 跳过抓取；不 kill、不改 unit、不重启服务。
- **设备侧快照** `scripts/iio-b34-snapshot.sh`（POSIX sh）：`<ts>-<mode>-<pid>/`
  - 必抓：`meta.txt`（unit show/LimitCore/三属性/dpkg/sha256）、`journal-unit.txt`、`journal-kernel.txt`、`dmesg-tail.txt`、`ps.txt`、`ssccli-accel.txt`、`overlay.txt`、`proc-{stat,status,limits,maps,smaps_rollup,stack,wchan,io,cgroup,cmdline}`、逐线程 `threads/<tid>.txt`、coredump 清单/详情、`DONE` 标记。
  - 活进程忙等时追加：`strace -f -c -p`（≤8 s）、`gdb thread apply all bt full`（≤25 s）、`gcore`（仅剩余 ≥1 GiB；`IIO_B34_GCORE=0` 可关）、`perf record/report`（若工具在）。
  - ptrace/attach 会短暂暂停目标，不改变服务状态机；结果与 rc 落文件。
- **宿主入口** `scripts/iio-b34.sh`：`check`（只读体检）/ `arm --yes`（布设+对照）/ `status` / `capture` / `collect` / `disarm --yes` / `--selftest`。
- **systemd 单元** `scripts/iio-b34-monitor.{service,timer}`（oneshot + 10 s timer，Nice=5，`StandardOutput=null`；不碰 `iio-sensor-proxy.service`）。
- **设备窗事务** `.pi/device-jobs/20261221-iio-b34-arm.json`（pre=who，steps=check+arm，judge=timer active + monitor.log 非空）。
- **工具安装**：`systemd-coredump` + `gdb` + `strace`（apt 或离线 `--pkg-dir <arm64 deb 目录>`）；perf 可选（自定义 debug 内核上可能不可用，失败只记 rc）。

## 3. 分阶段执行（等设备回来按序做）

### Phase 0 — 只读体检（零写）
```
scripts/iio-b34.sh check
```
产出 `out/iio-b34/check-<ts>.log`；关键字段非空门（缺任一 rc=1）：`boot_id`/`uname`/unit show/props/工具表/`kernel.core_pattern`。
读数用途：确认 `LimitCore`、`core_pattern`、`ptrace_scope`、`perf_event_paranoid`、`/var/lib` 与 `/tmp` 余量、journald 是否持久、代理当前是否仍在 100% 满载；同时查 12-20 15:31/18:56 前后会话/客户端线索（`journalctl -b` 已随 boot 丢失，只能看现存 boot 与已有报告）。

### Phase 1 — `arm`（布设 + 对照，写设备）
```
scripts/device-job.sh run 20261221-iio-b34-arm
```
`arm --yes` 内部 8 步，任一步失败即返回 1：
1. 前置只读（boot_id/sensorspd/iio/core_pattern/LimitCore/ptrace/perf）。
2. 装 `systemd-coredump gdb strace`（离线用 `--pkg-dir`，dpkg -i）。
3. coredump 链路自证：确保 `kernel.core_pattern` 指向 `systemd-coredump`；`LimitCore != infinity` 时写 drop-in `10-b34-core.conf`（**只改 limit，不加 Restart**）；正对照 `systemd-run -p LimitCORE=infinity` dummy SEGV ⇒ coredump 数 +1；负对照 `LimitCORE=0` ⇒ 数 **不变**（任一不符即 FAIL）。
4. `device-ctl put` 两个脚本 + 两个 unit；`daemon-reload` + `enable` timer + 立刻跑一次 oneshot，核 timer active 且 `monitor.log` 有首行。
5. 采样器真 `/proc` 正/负对照：busy probe unit（`while :; do :; done`）35 s 后以 `HIGH_STREAK=1` 跑 `--once` ⇒ `trigger-spin ≥1`；idle probe ⇒ `trigger-spin=0`；随后停探针并清 self-test 目录。
6. 写 `/var/lib/iio-b34/ARMED.txt`（原 `core_pattern`/`LimitCore`/回滚命令）。
7. **受控重启 `iio-sensor-proxy` 一次**（前提 sensorspd active）：重启后 15 s 核 active + 三属性 true；监控进入待捕。
8. 收尾打印 failed 数/timer/事件数；之后保持设备运行，让 timer 长时采样。

**回滚**：`scripts/iio-b34.sh disarm --yes` 停 timer（保留证据目录）；drop-in / core_pattern 回滚命令在 `ARMED.txt`。

### Phase 2 — 等触发 / 定向复现（设备窗内，单变量）
- 先被动等：`status` 看心跳与 CPU 读数；若 `trigger-spin` 出现，快照自动落 `events/`。**电量安全**：若抓到 spin 后 60 min 内未崩溃，记录时间后经设备锁重启代理止损（保留已抓快照；这是唯一主动重启点，需在报告写明）。
- 如要主动复现，按单变量矩阵（每条 ≤15 min，前后 `status` 记录 CPU/属性，失败即停）：
  - M1 纯 idle（无客户端 claim）
  - M2 phosh 会话正常（rotation-manager 持 claim）
  - M3 `monitor-sensor` / D-Bus 客户端 claim-release 循环（ClaimAccelerometer / ReleaseAccelerometer 等，次数与间隔记录）
  - M4 重演 18:56 同秒旁证（仅当自然出现 uinput/面板重载时记录，不主动造异常）
  - 每轮结束后若有 spin 立即 `capture` 补充手工快照，再按电量规则处置。
- 判据：复现 = 新 pid 生命周期或瞬时占比 ≥70% 且 `events/*-spin-*` 有 DONE；未复现也留时间线读数。

### Phase 3 — 收集与离线分析
```
scripts/iio-b34.sh collect
```
- 设备侧打包 `/var/lib/iio-b34` + `/usr/libexec/iio-sensor-proxy` + `ldd` 全量库 + `*iio*` coredump + `sha256-device.txt` → `/tmp/iio-b34-export-<ts>.tar.zst` → `device-ctl get` 拉回 `out/iio-b34/collect-<ts>/`，归档 `SHA256SUMS`。
- 宿主分析：
  1. 符号匹配：按采集的二进制 sha256/build-id 备 `iio-sensor-proxy 3.9-1` 与 `libssc 0.4.4-2.1` 对应 `-g` 构建（Debian 源码/仓库内 libssc 备料；**不要拿 3.9-3elden 或旧构件的符号硬套**）。
  2. `gdb-multiarch`（用采集的库作 sysroot）对 core / `live.core`：`thread apply all bt full`、`info registers`、局部变量与堆对象；`perf-report.txt`/`strace-summary.txt` 对照区分用户态自旋 vs 轮询/锁。
  3. 时间线：`monitor.log` 心跳 + `meta.txt` + `journal-unit/kernel` 对齐触发秒/崩溃秒；核对是否与 D-Bus claim、session、ydotoold/uinput、面板重载相关。
  4. 归因后写报告（含「已证实/未证实/需上机」分层）；修复或缓解（如 `Restart=on-failure`、watchdog、上游补丁）另立 gate，不在取证阶段偷改语义。

## 4. 离线自检覆盖（已跑，9/9）

`scripts/iio-b34.sh --selftest`：① 三脚本语法；② monitor idle 0% 不触发（阴性）；③ streak=1 未达阈值不触发；④ 90%×2 触发 `snapshot spin 123`（阳性）；⑤ 冷却期内不重复；⑥ active→failed 触发 crash 且只一次；⑦ failed/pid=0 不误触 spin；⑧ snapshot 产物齐全（meta/proc/threads/DONE）；⑨ snapshot 死 pid 仍落盘并标 `proc_dump=no`。
另：`check-shell-hygiene.py --file` 三脚本均 0 未豁免命中。

## 5. 需上机 / 未解清单

| 项 | 状态 |
|---|---|
| Phase 0 `check` 在机读数（LimitCore/ptrace_scope/工具/空间） | **需上机** |
| apt 或 `--pkg-dir` 装 systemd-coredump/gdb/strace | **需上机**；设备离线时需先在宿主备 arm64 deb 目录 |
| coredump 正/负对照、采样器真 `/proc` 正/负对照 | **需上机**（脚本已内置） |
| 忙等/SEGV 是否复现、根因定位 | **需上机**（等待长时间窗） |
| 设备侧文件清单 | `scripts/iio-b34{.sh,-monitor.sh,-snapshot.sh,-monitor.service,-monitor.timer}`、`.pi/device-jobs/20261221-iio-b34-arm.json` |
| 设备侧落地位置 | `/usr/local/sbin/iio-b34-{monitor,snapshot}`、`/etc/systemd/system/elden-iio-b34-monitor.{service,timer}`、`/var/lib/iio-b34/` |
