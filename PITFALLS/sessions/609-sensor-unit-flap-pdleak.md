# #772 `elden-sensorspd` 的 `Type=oneshot` + `TimeoutStartSec` 每 190 s 杀一次长驻 rpcd ⇒ 逐次泄漏 DSP PD，最后 ENOSPC、传感器静默死 33 h

- **日期**：2026-11-29（无人值守会话现查发现；现象起点 2026-11-27 20:53）
- **现场**：`systemctl status elden-sensorspd` = `failed`，`ExecStart` 退出码 4；journal 里
  `Could not attach to FastRPC node: No space left on device`（`INIT_ATTACH` 与 `INIT_ATTACH_SNS` **都**失败），
  `start operation timed out. Terminating.` 累计 **533 次**（`journalctl -u elden-sensorspd | grep -c "start operation timed out"`）。
- **根因（两条，缺一不可）**：
  1. `hexagonrpcd-patched` 在 attach 握手完成后**继续常驻**（替 DSP 服务 HexagonFS 请求），但 unit 用的是
     `Type=oneshot` + `RemainAfterExit=yes` + `TimeoutStartSec=180` ⇒ systemd 把「启动未完成」判为超时，
     **杀掉健康进程**（`status=15/TERM`），`Restart=on-failure` 再起一份 ⇒ 实测每 **190 s** 一次（180 + RestartSec 10）。
  2. 每次被杀都泄漏一个 **DSP 侧 PD**：kernel `fastrpc.c` 的 attach 走 `fastrpc_internal_invoke()`，返回值直接取
     DSP 的 `ctx->retval`；AP 侧进程死了不会回收 DSP 上已建的 PD。533 次后 ADSP 的 PD 槽耗尽 ⇒ 所有 attach 返回
     DSP 错误码 28（`ENOSPC` 直译 "No space left on device"）。
     **判据**：`build/daily/drivers/misc/fastrpc.c` 全文只有 1 处 `-ENOSPC`（`fastrpc_cb_probe` 的 "too many sessions"），
     attach 路径没有内核侧 ENOSPC ⇒ 该 errno 只能来自 DSP。
- **玩法（做错会浪费半天）**：
  - `systemctl restart elden-sensorspd` **无效**（PD 泄漏不在 AP 侧）；
  - `monitor-sensor` 在 ssh 会话报 `Sensor claim not allowed` 是 logind 会话策略，**不是**缺陷；
  - 只有 **reboot** 能清（见 #773）。
- **修法（已落 `packaging/elden-userland/files/etc/systemd/system/elden-sensorspd.service`，设备已同步）**：
  `Type=simple`（常驻服务不该有「启动完成」判据）+ `RestartPreventExitStatus=4`（ENOSPC 重试无用且再漏一个 PD）
  + 限速写进 **`[Unit]`** 的 `StartLimitIntervalSec=300` / `StartLimitBurst=3`（写在 `[Service]` 会被 systemd 忽略，
  旧 unit 就是这样留了个「无上限」的重启循环）+ `TimeoutStopSec=15`。
- **验收**：`systemctl show -p Type -p Restart -p RestartPreventExitStatus` = `simple/on-failure/4`；
  `show -p SubState -p NRestarts -p Result` = `running/0/success`；`ps -o etime -C hexagonrpcd-pat` **> 180 s 存活**；
  `iio-sensor-proxy` journal 出现 `Accel sent by driver (quirk applied): 0, 1, 9`。
- **取证件**：`archive/20261219-reports-old/sensors-attach-flap-pdleak-20261129.md`。

---

# #773 本板 `echo stop > /sys/class/remoteproc/remoteproc0/state` 会**整机复位**（ssh 立即断，1 min 后自回）

- **日期**：2026-11-29（为清 #772 的 DSP PD 泄漏而试）
- **现场**：`ssh elden-root 'echo stop > /sys/class/remoteproc/remoteproc0/state'` ⇒ `Read from remote host 192.168.7.1: Connection reset by peer`；
  再连上时 `uptime` = 0 min、`journalctl --list-boots` 多出一个 boot，`/sys/fs/pstore` 空、`systemctl --failed` 空、
  仍是同一个内核串（`7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty`）⇒ 是**整机 reset**，不是 ADSP 子系统单独重启。
- **判据/做法**：
  - 要清 DSP（ADSP）侧状态（PD 泄漏、hexagonrpcd ENOSPC，见 #772）**不要**试 remoteproc stop —— 直接按重启流程走；
  - 若确实需要「零写盘重启」，用项目现成路径（`reboot2`/`reboot` + `qbootctl` 槽位核对），别拿 remoteproc 当开关；
  - 复位后必须复核：`systemctl --failed` 空、`droidloomctl status` = `Android is ready`、greetd/phosh 会话回来、
    `iio-sensor-proxy` 有 accel 数据（本次均在 5 min 内自愈）。
- **取证件**：`archive/20261219-reports-old/sensors-attach-flap-pdleak-20261129.md` §3。

**机器守护（2026-11-29 同日补）**：`scripts/check-shell-hygiene.py` 新增 **H6** 规则 —— 往
`/sys/class/remoteproc/*/state` **写** `stop`/`start`（`>` 重定向或 `tee` 两种写法都算，`cat` 不算）即命中；
`check-doctor §17` 增加对应反作弊（临时反样本必须判红）。当前全仓 H6 = **0 处**（`scripts/probe-camera-sensors.sh` 只 `cat` 读）。
