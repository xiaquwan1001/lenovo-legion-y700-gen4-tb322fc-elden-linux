# iio-sensor-proxy 3.9-4elden 真机部署 + Claim/Release 复验 + 回滚读回（2026-12-28）

- 任务：taskboard `t-20261228-ee9d3a`（worker）。范围 = **只做 iio-sensor-proxy 3.9-4elden 单件**（不含 libssc2）。
- 设备：TB322FC/elden，`device-ctl who` = 在线 Linux，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，active=_b，`forky/sid`。
- 设备窗口：全程经 `device/scripts/device-lock.sh` 持锁（`/tmp/elden-device-root_192_168_7_1.lock`），所有访问只走 `device/scripts/device-ctl ssh/put/get`；设备侧脚本为 POSIX sh，整文件 `put` 到 `/tmp/iio-3.9-4elden/` 再 `sh`。
- 零外发、零 git commit/push；未动 GPT/内核/DT/槽位/固件，未写删 `.sealing_reports`。

## 数字结论

| 项 | 实测 | 判据/状态 |
|---|---|---|
| 部署前版本 / 二进制 sha256 | `3.9-1` / `dbe9ee03…69e6` | 与 12-24 合同报告一致（已证实） |
| 部署后版本 / dpkg-query | `3.9-4elden`（`dpkg -V` 空，rc=0） | 已证实 |
| 部署后安装件 sha256 = 运行进程 `/proc/<pid>/exe` sha256 | `b4a8cc5d…b432`（两侧一致） | 已证实 |
| deb 两侧 sha256（宿主 / 设备） | `8e201755…b8b2`（=`verify-20261221.txt`） | 已证实 |
| apt hold | `iio-sensor-proxy`、`libssc-bin`、`libssc2` 均在 hold（部署前已 hold，部署后重申） | 已证实 |
| 进程稳定性 | `NRestarts=0`、journal `assertion|rarray|sensor_device` 计数 **0**、空闲 CPU **0 ticks / 5 s**（3 次采样：部署后 / 干净重启后 / 回滚再部署后）、无新增 iio coredump | 已证实 |
| SIGTERM 响应 | `systemctl restart` 5 次实测 **394 / 370 / 517 / 371 / 357 ms**（全部 rc=0；`stop`+`start` 45 ms）；无 84 s `deactivating` 挂起 | 已证实 |
| 启动窗口 Claim（#437） | stop→Claim 重试循环→start：第 15 次（+344.3 ms）回 OK；journal 见 `Claim from ':1.2921' … arrived before discovery finished, deferring` → `Turning deferred claim … into a real claim` → `Enabling sensor (…) in 'continuous' mode` | 已证实（#437 补丁路径命中并生效） |
| Claim/Release 往返 | **8/8** 成功（Accelerometer×4 + Light×4）；最大单次调用 **209.5 ms**（≪ 25 000 ms）；无超时、无失败、无 pid 变化 | 已证实 |
| 25 s 超时 | 本轮 8 次往返 **0 次**超时（顺序 claim→回复→release；未做同 tick Claim+Release 竞态） | 已证实（限本口径） |
| #441 嵌套重入路径 | 本轮未直接触发（未命中 `driver_open` 阻塞期跨类型重入） | 未证实 |
| 回滚演练 | `dpkg -i` 备份 3.9-1 deb → 3.9-1 / `dbe9ee03…69e6` / `dpkg -V` rc=0 / active（重启 357 ms）；随后再部署回 3.9-4elden 并读回一致 | 已证实 |
| 收尾 | `/tmp/iio-3.9-4elden` 与 teardown 临时脚本已清（`TMP_CLEAN`）；屏态 `drm_dpms=Off`、`bl_power=4`、`screen_teardown=PASS`；`boot_id` 全程未变 | 已证实 |

## 基线（部署前，17:00–17:04 CST）

`artifacts/iio-3.9-4elden-20261228/on-device/base.txt`、`state.txt`：

- `boot_id=d7658960-3b5c-4985-b248-4c4c5b516419`（uptime 1 天 2:41），`nproc=8`，`debian_version=forky/sid`。
- 包：`iio-sensor-proxy 3.9-1`、`libssc2 0.4.4-2.1`、`libglib2.0-0t64 2.90.2-1`、`libgudev-1.0-0 238-7+b2`、`libpolkit-gobject-1-0 128-1`；`apt-mark showhold` = `iio-sensor-proxy libssc-bin libssc2`。
- 二进制：`/usr/libexec/iio-sensor-proxy` sha256 `dbe9ee038ce5811417fc4f5c1f302c4961c279da26cafb92fee607572ecc69e6`（134,464 B，3.9-1）；`/usr/bin/monitor-sensor` sha256 `6b01ed82…b09e`（67,880 B）；`dpkg -V iio-sensor-proxy` rc=0。
- 服务：`active (running)`，`MainPID=1004`，`NRestarts=0`，`ExecMainStartTimestamp=2026-12-27 14:18:43 CST`，`LimitCORE=infinity`；无 drop-in；`elden-iio-b34-monitor.timer` inactive（b34 取证已 disarm，`/var/lib/iio-b34` 保留）。
- 进程：`phosh`(1734)、`gsd-power`(2350)、`hexagonrpcd-pat`(999) 在运行；`ssccli`×5（2491712–2491724，12-24 轮留下的既有进程，未动）。
- 属性：`HasAccelerometer=true`、`HasAmbientLight=true`、`HasProximity=true`、`AccelerometerOrientation=undefined`、`LightLevel=0 lux` ⇒ 采样时点无活动 claim。
- 屏态：面板 `DSI-1` `dpms=Off`。
- journal（`-u iio-sensor-proxy -b`）仅 2 行 systemd 启停记录（iio 日志为 `g_debug`，默认不落 journal）。

## 备份与回滚路径（写前）

设备侧备份目录 `/root/iio-3.9-1-backup-20261228/`（保留，未删），宿主副本 `device/backup/iio-3.9-1-20261228/`（gitignored）：

- `iio-sensor-proxy_3.9-1_arm64.deb`（36,952 B，sha256 `a72d111c…1415`；解出的 `/usr/libexec/iio-sensor-proxy` = `dbe9ee03…69e6`，与在机件逐字节一致）
- `iio-sensor-proxy.3.9-1.bin`、`monitor-sensor.3.9-1.bin`、`iio-sensor-proxy.service`、`80-iio-sensor-proxy.rules`、`net.hadess.SensorProxy.conf`、`net.hadess.SensorProxy.policy`
- `dpkg-status.txt`、`dpkg-l.txt`、`iio-sensor-proxy.list`、`iio-sensor-proxy.md5sums`、`versions.txt`、`backup-report.txt`
- 证据：`on-device/backup.txt`（含 sha 与 `dpkg-deb -I` 输出）

回滚路径可用性（写前检查）：

1. 自包含回滚（**已演练**，见下）：`dpkg -i /root/iio-3.9-1-backup-20261228/iio-sensor-proxy_3.9-1_arm64.deb && systemctl restart iio-sensor-proxy`
2. apt 回滚：`DEBIAN_FRONTEND=noninteractive apt-get install -y --reinstall iio-sensor-proxy=3.9-1 && systemctl restart iio-sensor-proxy`
   （`apt-get install --reinstall -s iio-sensor-proxy=3.9-1` 模拟 rc=0：`Inst iio-sensor-proxy [3.9-1] (3.9-1 Debian:unstable [arm64])`；`apt-cache policy` 候选 3.9-1 在 `mirrors.ustc.edu.cn/debian sid/main`。）

## 部署与写后读回

产物：`kernel/sensors/patches/iio-sensor-proxy-20261128-v2/artifacts/iio-sensor-proxy_3.9-4elden_arm64.deb`（47,472 B）。

- 宿主 sha256 = 设备侧 sha256 = `8e201755de38299b2c4d78057192f9b948f3aa268fcf80c8ee1e844852dbb8b2`（`identity.txt`、`on-device/deploy.txt`）。
- deb 载荷 `/usr/libexec/iio-sensor-proxy` sha256 = `b4a8cc5de3d5ec886495144b3388787c3a8cff0c8974d8d1e171a8775949b432`（同 build-id `fb318b90eedc22cc2d56becfe28dc4ecac90263d`）。注意：`artifacts/iio-sensor-proxy-3.9-4elden-arm64.bin` 的 sha 为 `45d42e5c…3ffc`，与 deb 载荷**只差**嵌入的 `DT_RUNPATH=/tmp/b34-fix/v2build/sysroot/usr/lib/aarch64-linux-gnu`（deb 载荷去掉了该 RUNPATH，段内留下等长 `XXXX…` 未引用串，`.text/.rodata` 无差异）。**部署读回以 deb 载荷 `b4a8cc5d…` 为准**。
- `dpkg -i` rc=0（3.9-1 → 3.9-4elden）；postinst 仅 `udevadm control --reload` + `systemctl daemon-reload`，**不自动重启服务**，故随后显式 `systemctl restart iio-sensor-proxy`（394 ms, rc=0）。
- 写后读回（`on-device/deploy.txt`、`readback-after-deploy.txt`）：
  - `dpkg-query -W -f='${Version}'` = `3.9-4elden`
  - `dpkg -V iio-sensor-proxy` 空输出（rc=0）
  - `/usr/libexec/iio-sensor-proxy` sha `b4a8cc5d…b432`；`/proc/<pid>/exe` sha 同（`readlink` = `/usr/libexec/iio-sensor-proxy`）
  - `systemctl is-active` = active，`MainPID=2570331`，`NRestarts=0`；`apt-mark hold` 仍含 `iio-sensor-proxy`
- 包内容差异（宿主解包比对，`/tmp/iio1-inspect` vs `/tmp/iio4-inspect`）：
  - 3.9-1 与 3.9-4elden **完全一致**：`/usr/lib/systemd/system/iio-sensor-proxy.service`、`/usr/lib/udev/rules.d/80-iio-sensor-proxy.rules`、`/usr/share/dbus-1/system.d/net.hadess.SensorProxy.conf`、`/usr/share/polkit-1/actions/net.hadess.SensorProxy.policy`
  - 差异：`/usr/libexec/iio-sensor-proxy`（补丁件）、`/usr/bin/monitor-sensor`（同树重编，sha `3fcecefe…`；NEEDED 集合与 3.9-1 相同，无 RUNPATH）、`/usr/share/lintian/overrides/iio-sensor-proxy`（内容不同）
  - 本地 deb **不含** `/usr/share/doc/iio-sensor-proxy/`（3.9-1 的 changelog/copyright 随 dpkg 覆盖被移除；回滚演练重装 3.9-1 后恢复）

## 稳定性（空闲 + 断言 + SIGTERM）

- 空闲 CPU：`/proc/<pid>/stat` utime+stime 5 s 增量 = **0 ticks**（三次：部署后 pid 2570331 / 干净重启后 pid 2574269 / 回滚再部署后 pid 2575872）。对照"单核 100%"= 500 ticks/5 s。
- journal（`-u iio-sensor-proxy -b`）`assertion|rarray|sensor_device` 命中计数 **0**；`systemctl --failed` 空；`NRestarts=0` 全程。
- iio coredump：`/var/lib/systemd/coredump/` 中只有 12-21 的两枚旧件（`…1110`、`…157079`，均为 B34 轮受控注入），本轮 **0 新增**。
- SIGTERM 有效性：每次 `systemctl restart` 都在 ≤517 ms 内完成（历史故障态为 `deactivating` 挂 84 s 需 SIGKILL）。干净重启后 `MainPID` 变化、`is-active=active`。

## #437/#441 启动窗口复验（defer Claim）

方法（`scripts/iio-3.9-4elden-deploy/race_test.sh` + `race_claim.py`）：`systemctl stop` → 客户端以 20 ms 间隔循环 `ClaimAccelerometer`（`ServiceUnknown` 重试）→ 0.3 s 后 `systemctl start`。测试窗口内 `systemctl set-environment G_MESSAGES_DEBUG=all` 仅供取得 iio 侧 `g_debug` 证据，测后 `unset-environment` 并再重启（manager 环境最终为 `unset`，见 `readback-after-clean-restart.txt`）。

**第一次尝试（无效，保留记录 `on-device/race-test.txt`）**：直接 `systemctl restart` 前 0.2 s 起客户端，第 1 次 Claim 落在**旧进程**（+41.7 ms OK），随后旧进程被停，Release 在新进程上为 `already released device, no-op` ⇒ 未触及启动窗口。记录在案，不作为结论。

**第二次（有效，`on-device/race-test2.txt`）**：

```text
[race] iio_pid_at_start=None prop_at_start=ERR ... ServiceUnknown
[attempt 1..14 t=0.00..0.27s] ClaimAccelerometer retry (ServiceUnknown)
[attempt 15 t=0.29s] ClaimAccelerometer reply OK at +344.3ms
[post-claim] AccelerometerOrientation=undefined iio_pid=2572441
[release] ReleaseAccelerometer OK
RESULT=PASS   start_rc=0 start_ms=45   MainPID=2572441 NRestarts=0
```

journal（`journalctl -u iio-sensor-proxy`，同秒）：

```text
Handling driver refcounting method 'ClaimAccelerometer' for accelerometer device
Claim from ':1.2921' for accelerometer device arrived before discovery finished, deferring
Discovered 'accel' sensor (…) ; Found device … type accelerometer at SSC accelerometer sensor
Turning deferred claim from ':1.2921' for accelerometer device into a real claim
Enabling sensor (7037810611998542250 6360260105974108950) in 'continuous' mode
… 1 s 后 Release → Disabling sensor (7037810611998542250 6360260105974108950)
```

判读：3.9-1 下同一窗口会「静默回成功 + 永不启动」（#437 幽灵 claim）；3.9-4elden 实测把 claim 挂起、发现完成后转真 claim 并在首个读数后回成功（延迟 344.3 ms），随后 Release 关闭传感器；期间无断言、无自旋、pid 未变。**#437 补丁路径已证实生效**。

**#441 未证实**：3.9-4elden 的 `0002-main-claim-during-driver-open` 防护（`DEVICE_FOR_TYPE()==NULL` 判空 + `driver_open()` 后补 `driver_set_polling`）本轮未构造出「跨类型 driver_open 阻塞期重入」的触发（`open_sync` 只有 proximity enable 才会阻塞，而 proximity 在本机是已知 libssc 自旋面，按报告判据主动避开）。该分支只有静态源码与上游 issue 证据，**未上机证实**。

## Claim/Release 往返（≤10，实际 8）

`scripts/iio-3.9-4elden-deploy/claim_roundtrip.py`：单连接、逐传感器顺序 `Claim → 等回复 → 读属性 → 0.4 s → Release → 等回复 → 0.4 s`；单次 D-Bus 调用 timeout = **5000 ms**（远低于 GLib 默认 25 000 ms），任何超时/错误立即中止。传感器 = `Accelerometer`×4 + `Light`×4（**不含 Proximity**：本机 SSC proximity enable 永不回复，`ssccli --sensor proximity` rc=124，libssc 0.4.4 会 100% 自旋，属另一单 libssc 范围）。

结果（`on-device/roundtrip-test.txt`，`RESULT=PASS`）：

| 轮 | 传感器 | Claim 延迟 | Release 延迟 | 属性读回 | 轮内 CPU ticks（pid 2572441） |
|---|---|---:|---:|---|---:|
| A1–A4 | Accelerometer | 10.6 / 19.8 / 25.5 / 27.8 ms | 8.6 / 9.5 / 9.2 / 7.0 ms | `AccelerometerOrientation=undefined`（设备平放：日志 `Accel sent by driver (quirk applied): 0, 1, 9` 持续 inflow） | 1 / 0 / 1 / 1 |
| L1–L4 | Light | 206.0 / 204.4 / 209.5 / 209.4 ms | 8.4 / 7.6 / 9.2 / 9.0 ms | `LightLevel` 0 → **1008.0 lux**（`Emitted light changed: from 0.000000 to 1008.000000 (first reading)`） | 20 / 21 / 20 / 21 |

- 汇总：`roundtrips=8 failures=0 max_call_ms=209.5 iio_pid_start=2572441 iio_pid_end=2572441 cpu_ticks_total=86`。
- journal 逐轮闭合：每次 `Handling driver refcounting method 'Claim<X>'` → `Enabling sensor (…) in '<continuous|on-change>' mode` → `Sensor enable request sent successfully` → 回复；Release → `Disabling sensor (…)` → `Sensor disable request sent successfully`。**无 `assertion` / `rarray` / `sensor_device`，无 25 s 超时**。
- Lights 轮 20–21 ticks/轮（≈0.2 s CPU/轮）含 `G_MESSAGES_DEBUG=all` 逐包日志与 on-change 5 Hz 样本处理，不是单核 100%（100% = 每 1 s 约 100 ticks，实测约 20 ticks/1.2 s 窗）；空载 5 s = 0 ticks。
- 读回语义：Claim 回复延迟到首个读数（accel `continuous` 首样本 ~10–28 ms；ALS `on-change` 首样本 ~205 ms）；`AccelerometerOrientation=undefined` 与 `Accel (0,1,9)`（平放、非竖持）相符，属正常值域，不是幽灵 claim（Claim 回复前已有首读数、且 journal 有 Enabling/Disabling 对）。

## 回滚演练 + 再部署（最终态）

`scripts/iio-3.9-4elden-deploy/rollback.sh`（`on-device/rollback-drill.txt`）：

```text
dpkg -i /root/iio-3.9-1-backup-20261228/iio-sensor-proxy_3.9-1_arm64.deb
dpkg: 警告: downgrading iio-sensor-proxy (3.9-4elden) to (3.9-1)
dpkg_i_rc=0   restart_ms=357
version=3.9-1  bin_sha=dbe9ee03…69e6 (match=YES)  dpkg_V_rc=0  active / pid=2575504 / proc_sha=dbe9ee03…69e6  NRestarts=0
```

随后 `deploy.sh` 重新安装 3.9-4elden（`on-device/redeploy-final-readback.txt`）：`dpkg_i_rc=0`，`restart_ms=371`，`version=3.9-4elden`，`bin_sha=b4a8cc5d…b432`，`proc_exe_sha=b4a8cc5d…b432`，`dpkg_V_rc=0`，`active`，`MainPID=2575872`，`NRestarts=0`，空闲 5 s CPU 0 ticks，`boot_id` 未变。

**最终态（`on-device/final-state.txt`，17:14 CST）**：`iio-sensor-proxy=3.9-4elden`，bin sha `b4a8cc5d…b432`，`active`，`ps -eo comm` 计 `iio-sensor-prox=1`，面板 `card0-DSI-1/dpms=Off`，`boot_id=d7658960-3b5c-4985-b248-4c4c5b516419`（全程未重启）。

## 收尾（临时件 + 屏态 teardown + 环境复原）

- 设备临时件：`rm -rf /tmp/iio-3.9-4elden`；teardown 期间放在 `/tmp/fixture-*.sh` 的两份脚本亦已删；`ls /tmp | grep -E "fixture|iio-3.9|claim|race"` 只剩 systemd 自己的 `systemd-private-…-iio-sensor-proxy.service-…`（PrivateTmp 目录，非本轮临时件）⇒ `TMP_CLEAN`（`on-device/cleanup.txt`、`cleanup-final.txt`）。
- 设备残留进程：`claim_roundtrip`/`race_claim` 计数 0。
- `G_MESSAGES_DEBUG`：测试期间用 `systemctl set-environment` 临时打开，测后 `unset-environment`（`systemctl show-environment` = `unset`），最终服务实例在 unset 之后启动（运行环境干净）。
- 屏态 teardown：`device/scripts/fixture-screen-teardown.sh --out sensors-userspace/reports/artifacts/iio-3.9-4elden-20261228` → **`screen_teardown=PASS`**，`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`、`outputs=DSI-1`（`restore/screen-teardown.txt`、`logs/`）。
- 保留：设备侧备份 `/root/iio-3.9-1-backup-20261228/`（回滚料，未删）、`/var/lib/iio-b34`（历史取证，未删）、既有 5 个 `ssccli` 进程。
- 未做：git commit/push、任何外发、libssc2 改动。

## 未解 / 残余风险

1. **#441 路径未上机证实**：`Claim()` 在跨类型 `driver_open()` 阻塞期重入（`DEVICE_FOR_TYPE()==NULL` / delayed 数组 NULL）本轮未构造触发（proximity enable 才阻塞且会踩 libssc 自旋），只有静态源码证据。
2. **25 s 超时缺陷仍在**：3.9-4elden 的 5 枚补丁不含「稳态同 tick Claim+Release 后 delayed invocation 无人应答」的修复（见 `iio-claim-release-25s-20261224.md` Finding 8）。本轮只验证了**顺序** Claim→回复→Release 8 次无超时；同 tick 竞态未复测，也不据此宣称已修。
3. **libssc2 仍是 0.4.4-2.1 原版**：SSC proximity enable 永久自旋、错误路径 `error->message` SEGV 面仍存在（3.9-4elden 仅加了 iio 侧 `error ? error->message : "UNKNOWN"` 空判，`/usr/lib/aarch64-linux-gnu/libssc.so.2` 未换）。由另一 host 任务备料。
4. **本地 deb 与发行版 3.9-1 的文件级差异**：缺 `/usr/share/doc/iio-sensor-proxy/*`；`monitor-sensor` 重编（sha `3fcecefe…`，未做功能实测）；`lintian/overrides` 内容不同。unit/udev/dbus conf/polkit 均逐字节相同。
5. **属性读回时点无 claim**：`AccelerometerOrientation=undefined`、`LightLevel=0` 说明最终时点 phosh/gsd-power 未持有 claim（屏幕 Off/blanked）。phosh 在亮屏后重 claim 的行为未在本轮验证。
6. **未做同 tick/压测**：按报告判据未做占空比 Claim/Release 与 proximity claim。

## 复跑命令（仓根）

```bash
SC=sensors-userspace/scripts/iio-3.9-4elden-deploy
# 设备侧脚本 + deb 上传（device-lock 持锁内）
device/scripts/device-lock.sh -w 180 bash -c '
  device/scripts/device-ctl ssh "mkdir -p /tmp/iio-3.9-4elden"
  for f in deploy.sh race_test.sh roundtrip_test.sh readback.sh rollback.sh claim_roundtrip.py race_claim.py; do
    device/scripts/device-ctl put '"$SC"'/$f /tmp/iio-3.9-4elden/$f --mode 755; done
  device/scripts/device-ctl put kernel/sensors/patches/iio-sensor-proxy-20261128-v2/artifacts/iio-sensor-proxy_3.9-4elden_arm64.deb \
    /tmp/iio-3.9-4elden/iio-sensor-proxy_3.9-4elden_arm64.deb
  S_TIMEOUT=90 device/scripts/device-ctl ssh "sh /tmp/iio-3.9-4elden/deploy.sh \
    /tmp/iio-3.9-4elden/iio-sensor-proxy_3.9-4elden_arm64.deb \
    8e201755de38299b2c4d78057192f9b948f3aa268fcf80c8ee1e844852dbb8b2 \
    b4a8cc5de3d5ec886495144b3388787c3a8cff0c8974d8d1e171a8775949b432"
'
# 稳定性读回
device/scripts/device-lock.sh -w 120 bash -c 'S_TIMEOUT=40 device/scripts/device-ctl ssh "sh /tmp/iio-3.9-4elden/readback.sh"'
# #437 启动窗口 Claim（需 G_MESSAGES_DEBUG=all 才看得到 deferral 日志；测完务必 unset + 重启）
device/scripts/device-lock.sh -w 180 bash -c '
  S_TIMEOUT=20 device/scripts/device-ctl ssh "systemctl set-environment G_MESSAGES_DEBUG=all"
  S_TIMEOUT=60 device/scripts/device-ctl ssh "sh /tmp/iio-3.9-4elden/race_test.sh Accelerometer"
  S_TIMEOUT=20 device/scripts/device-ctl ssh "systemctl unset-environment G_MESSAGES_DEBUG"
  S_TIMEOUT=30 device/scripts/device-ctl ssh "systemctl restart iio-sensor-proxy"
'
# Claim/Release 往返（8 次，单调用 5 s 超时）
device/scripts/device-lock.sh -w 180 bash -c 'S_TIMEOUT=90 device/scripts/device-ctl ssh "sh /tmp/iio-3.9-4elden/roundtrip_test.sh 4 5000 Accelerometer Light"'
# 回滚演练 + 再部署
device/scripts/device-lock.sh -w 180 bash -c 'S_TIMEOUT=90 device/scripts/device-ctl ssh "sh /tmp/iio-3.9-4elden/rollback.sh"'
# 收尾：删 /tmp、屏态 teardown
device/scripts/device-lock.sh -w 120 bash -c 'S_TIMEOUT=20 device/scripts/device-ctl ssh "rm -rf /tmp/iio-3.9-4elden"'
device/scripts/fixture-screen-teardown.sh --out sensors-userspace/reports/artifacts/iio-3.9-4elden-20261228
```

## 证据清单

`sensors-userspace/reports/artifacts/iio-3.9-4elden-20261228/`（哈希 `SHA256SUMS`，`sha256sum -c` 全 OK）：

- `identity.txt`：部署前现态 + 宿主 deb sha256 + 期望安装件 sha256 + `.bin` 与 deb 载荷差异说明
- `on-device/base.txt`、`state.txt`：部署前只读基线（包/二进制/单元/属性/journal/屏态/apt）
- `on-device/backup.txt`：备份 sha、cached 3.9-1 deb 解包件 sha、`apt-get -s` 回滚模拟
- `on-device/deploy.txt`：`dpkg -i` + 重启 + 写后读回
- `on-device/readback-after-deploy.txt`、`readback-after-clean-restart.txt`、`redeploy-final-readback.txt`、`final-state.txt`：稳定性/属性/断言/coredump/屏态读回
- `on-device/race-test.txt`（首次无效尝试）、`race-test2.txt`（有效启动窗口复验 + 日志）
- `on-device/roundtrip-test.txt`：8 次 Claim/Release 逐轮读数 + journal
- `on-device/rollback-drill.txt`：回滚到 3.9-1 读回
- `on-device/journal-claims.txt`：本 boot 内 claim/release/启停/journal 关键行（63 行）
- `on-device/cleanup.txt`、`cleanup-final.txt`：临时件清理与最终现态
- `restore/screen-teardown.txt`、`logs/`：屏态 teardown 读回（PASS）
- 宿主备份：`device/backup/iio-3.9-1-20261228/`（gitignored）
- 设备侧备份：`/root/iio-3.9-1-backup-20261228/`
- 脚本：`sensors-userspace/scripts/iio-3.9-4elden-deploy/{deploy.sh,readback.sh,race_test.sh,race_claim.py,roundtrip_test.sh,claim_roundtrip.py,rollback.sh}`
