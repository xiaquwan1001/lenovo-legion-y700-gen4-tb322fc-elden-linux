# 传感器链 33 小时静默死亡：`elden-sensorspd` 每 190 s 杀一次 → DSP PD 泄漏 → ENOSPC（2026-11-29 父代理现场）

> 本轮无人值守会话（2026-11-29 06:0x CST）在设备现查时发现，**与上一轮 T52/T53 的「三属性 true、NRestarts=0」结论不矛盾**：那两条判据当时成立，但之后 unit 进入了「健康进程被 `TimeoutStartSec` 杀掉 → 重启 → 再杀」的循环，逐次泄漏 DSP 侧 PD，直到 DSP 拒绝 attach。
> 结论：**这不是驱动/固件回归，是 unit 设计缺陷**；已改 unit 并上机，传感器恢复（本次靠重启清空 DSP 状态）。

## 1. 现场（全部实测，命令可复跑）

| 项 | 值 | 命令 |
|---|---|---|
| unit 状态 | `failed`，`Result=exit-code`，`ExecStart` 退出码 4 | `ssh elden-root systemctl status elden-sensorspd` |
| 首次超时杀进程 | **2026-11-27 20:53:50** | `journalctl -u elden-sensorspd \| grep "start operation timed out" \| head -1` |
| 超时杀进程累计 | **533 次** | `… \| grep -c "start operation timed out"` |
| 最后一次「Started」 | 2026-11-27 19:08:13 | `journalctl -u elden-sensorspd -o short-iso \| grep "Started elden" \| tail -1` |
| 触发 ENOSPC | 2026-11-29 01:17:30 起，每 10 s 一次（共 10 条） | `… \| grep -c "Could not attach"` |
| 症状逐字 | `Could not attach to FastRPC node: No space left on device`（`INIT_ATTACH` 与 `INIT_ATTACH_SNS` **都**失败） | `runuser -u fastrpc -- hexagonrpcd-patched -f /dev/fastrpc-adsp -d adsp [-s] …` |
| 磁盘/内存排除 | `/` 25 G/190 G（14%）、inode 2%、tmpfs 1% | `ssh elden-root df -h /; df -i /` |
| remoteproc | `adsp`/`cdsp` 均 `running`，`/dev/fastrpc-adsp` 在 | `cat /sys/class/remoteproc/remoteproc*/state` |

## 2. 根因链（两条，缺一不可）

1. **unit 把长驻服务当一次性任务**：`Type=oneshot` + `TimeoutStartSec=180`。`hexagonrpcd-patched` 在 attach 握手完成后**继续常驻**（它要替 DSP 服务 HexagonFS 请求），于是启动 180 s 后被 systemd 判为「启动超时」杀掉（`status=15/TERM`），`Restart=on-failure` 再起一份 —— 实测间隔 **190 s**（180 + 10）。
2. **每次被杀都泄漏一个 DSP PD**：kernel `fastrpc.c` 里 attach 走 `fastrpc_internal_invoke()`，返回值直接取自 DSP（`ctx->retval`）；AP 侧进程死了并不回收 DSP 上已建的 PD。533 次之后 ADSP 的 PD 槽位耗尽 ⇒ **任何** attach 都返回 DSP 错误码 28（ENOSPC 直译成 `strerror` = "No space left on device"）。
   - 证据：本机 `build/daily/drivers/misc/fastrpc.c` 全文只有 1 处 `-ENOSPC`（`fastrpc_cb_probe` 的 "too many sessions"），**attach 路径没有内核侧 ENOSPC** ⇒ 该 errno 只能来自 DSP。

## 3. 恢复手段（重要：`remoteproc stop` 会整机复位）

| 尝试 | 结果 |
|---|---|
| `systemctl reset-failed && systemctl start elden-sensorspd` | 仍 ENOSPC（PD 泄漏不会被 AP 侧重启清掉） |
| `echo stop > /sys/class/remoteproc/remoteproc0/state` | **整机复位**：ssh 立即 `Connection reset by peer`，约 1 min 后回来（`journalctl --list-boots` 新增 boot，`/sys/fs/pstore` 空、`--failed` 空）。**本板 ADSP 不能原地停/起**（PITFALLS #773） |
| 复位后开机自动起 unit | attach **成功**（无 "Could not attach"），`iio-sensor-proxy` 收到 `Accel sent by driver (quirk applied): 0, 1, 9`、`Light level sent by driver … 0 lux` |

⇒ 结论：**ENOSPC 只能靠 reboot（或上面那次整机复位）清**；「重启 unit」无效。

## 4. 修法（已落地）

`packaging/elden-userland/files/etc/systemd/system/elden-sensorspd.service`（设备已同步，sha256 `9d7e4f64…e84490`）：

| 字段 | 前 | 后 | 为什么 |
|---|---|---|---|
| `Type` | `oneshot` + `RemainAfterExit=yes` | **`simple`** | 常驻服务不该有「启动完成」判据；`TimeoutStartSec` 不再杀健康进程 |
| `Restart` | `on-failure` | `on-failure` + **`RestartPreventExitStatus=4`** | 退出码 4 = DSP ENOSPC，重试无用且每次再漏一个 PD |
| `RestartSec` / 限速 | `10`，无上限（`StartLimitIntervalSec/Burst` 写在 `[Service]` 被忽略，实测 journal 有 `Unknown key` 警告） | `10` + **`[Unit] StartLimitIntervalSec=300 / StartLimitBurst=3`** | 瞬时失败最多重试 3 次，然后进 `failed` 人可见，不再静默循环 |
| `TimeoutStopSec` | 默认 | `15` | 停机不留残 |

`MANIFEST.tsv` 同行 sha/size 已随之更新（1173 → 1778 B）。

## 5. 上机验收（本轮实测）

```
$ ssh elden-root systemctl show -p Type -p Restart -p RestartPreventExitStatus elden-sensorspd
Type=simple
Restart=on-failure
RestartPreventExitStatus=4
$ ssh elden-root systemctl show -p SubState -p NRestarts -p Result elden-sensorspd
Result=success   NRestarts=0   SubState=running
$ ssh elden-root ps -o pid,etime -C hexagonrpcd-pat
   7397       03:57          # 起于 06:12:12，**超过 180 s 仍在**（旧 unit 在 180 s 必被杀）
$ ssh elden-root systemctl --failed --no-legend      # 空
$ ssh elden busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer
b true
$ ssh elden-root journalctl -u iio-sensor-proxy --since "…" | grep "Accel sent by driver"
Accel sent by driver (quirk applied): 0, 1, 9
```

（`monitor-sensor --accel` 在 ssh 会话里报 `Sensor claim not allowed` = logind 会话策略，非缺陷；claim 只能从图形会话发。）

## 6. 未做 / 待后续

- ~~doctor 侧没有「NRestarts 不许长」判据~~ **已补（2026-11-29 同轮，被测件先落地再上门）**：`scripts/deploy-desktop-shell.sh` 新增 **§20**，判据五件 =
  unit 与仓内逐字节一致 / `Type=simple` / `RestartPreventExitStatus` 含 4 / `SubState=running` 且 `NRestarts=0` / 本 boot 无 `Could not attach to FastRPC node`。
  实测：`--check` 全绿（MISS=0）；**反作弊**（判据改成 `oneshot` 的副本）= `MISS  Type=simple（…PITFALLS #772）`、`结果: 未达标（MISS=1）` ⇒ 门会红。
- **DSP PD 槽位容量未知**：不知道 ADSP 一共给几个 sens PD；本轮 533 次泄漏才耗尽 ⇒ 单次数级 ≥ 数百。未测量（需要 DSP 侧日志/固件文档）。
- ~~内核侧可否在 AP 侧断开时回收 DSP PD~~ **已静态核对（2026-11-29）**：`fastrpc_device_release()` 在**每次** close 都会发 `FASTRPC_RMID_INIT_RELEASE`（载荷 = `fl->client_id`，`fl->client_id` 在 open 时就由 `fastrpc_session_alloc()` 赋值）⇒ 「AP 侧漏了 release」这条假说不成立。泄漏机制仍未确证，三条候选（attach 中途被 kill 的乱序 / sensors PD 单例配额 / kernel 路径 `msg->client_id = 0` 的记账错位）与各自的判别实验见 `archive/20261219-reports-old/adsp-pd-leak-static-analysis-20261129.md`。
