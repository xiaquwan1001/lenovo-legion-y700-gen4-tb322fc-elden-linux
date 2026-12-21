# #859 61 转正窗口被 abrupt 主机复位打断（停 cell 后屏幕色带 → 整机复位），无 panic/shutdown

- **日期**：2026-12-06（第三十五轮；`reports/r35-wcn7861-v4-prep-and-legacy-retire-20261206.md` §4）
- **现场**：61 转正评估窗口（`out/droidloom-r35-20261206/window.sh`）在前置全绿（release=55、cell.json 51、adb=1、failed=0）
  之后 `apply` 启动 20 s 内出事：

```
[w35 08:13:17] == apply 61（设备侧 setsid …）==       # 设备本地 16:13:17
[w35 08:13:37] DEATH: boot_id 变化（17ddc855-… -> <不可达>）
# 串口（主机侧 /var/log/elden-serial/ttyACM0.log）
[ 7808.874811][T192153] init: powerctl_shutdown_time_ms:3308:0
===== serial closed /dev/ttyACM0 (rc=0) 2026-12-06T16:13:47+08:00 =====
===== serial open /dev/ttyACM0 2026-12-06T16:14:20+08:00 =====
```

用户目视：**复位前屏幕变成乱七八糟的色带**。复位后 34 s 自动回来，boot_id `8e4e77db-…`，55 态健康（cell.json 51、adb=1、failed=0）。

## 结论（本轮能下的）

- **1** **不是 panic 类**：串口复位前 400 行、`journalctl -b -1` 尾部都没有 `Kernel panic`/`Oops`/`systemd-shutdown`/watchdog 行；
   pstore 空（ramoops `record_size=0`，DDR 不跨复位）。
- **2** **不是 thermal/供电**：复位前最后 6 min `healthd` = 电池 97 %、33 °C，无 trip。
- **3** **时序上落在「停 cell」之后**（apply 第一步 `usys stop droidloom.service`；串口里是常规 cell teardown 后 1 s 整机掉），
   但**同样的 teardown 当天发生过 10+ 次都没有复位**（`powerctl_shutdown_time_ms` 在日志里反复出现）⇒ 不能据此判「停 cell 必复位」。
- **4** **同日另一条同类事件**（2026-12-05 20:48:10）**cell 正常运行中**也会 abrupt 断开，同样零标记 ⇒ 至少有一部分与 droidloom 动作无关。
- **5** 证据按硬性规则 12 上交：`~/hw-stability/evidence/inbox/20261206-y700-elden-abrupt-reset-color-bands/`（含 MANIFEST、串口切片、journal、dmesg、复位后锁屏截图）。

## 纪律（写进流程）

- **不要在 61 评估窗口里「再试一次」当没事**：同一动作链已两次伴随复位（12-06 14:0x、16:13），第三次之前必须有用户在场的判别实验
  （55 健康态**只** `systemctl --user stop droidloom.service`，不换文件）。
- 窗口脚本自身也要防：前置判据依赖的探针必须在**前置之前**下发（本轮 v1 把 `device-ctl put` 放在前置之后，导致 `release` 读空、
  误判「不在 55」并触发一次无谓回滚；v2 已修）。回滚只在 `APPLIED=1` 后执行。
- 色带这个观测要写进以后所有「61 上机」记录：它是复位前的唯一现场特征。

## 追加（同日 16:5x 判别实验 + 重跑结果）

- 对照（全部 55 健康态、零文件改动）：只停 cell ×3、停 cell+停 droidloomd、先 push 1.3 GB 物料（/tmp tmpfs）再停 cell
  ⇒ **0 复位**（`out/droidloom-r35-20261206/stopcell/`）。串口里同样的 `powerctl_shutdown_time_ms` + `loop3` 卸载之后正常继续。
- 随即完整重跑 61 转正窗口：apply rc=0、四组判据 **14/14 PASS**、3 次 cell 重启全绿、回滚 55 成功，**boot_id 全程不变**（`reports/droidloom-61-promotion-batch1-20261206.md`）。
- 结论修正：16:13 那次复位**不可复现**，不再阻塞 61 上机；按间歇性/硬件面挂账（证据已交 hw-stability）。以后 61 上机仍带 boot_id 守卫 + 串口切片。

## 专项审计（2026-12-06，用户要求派子代理查「脚本孤儿/竞争/副作用」；两份报告在 reports/）

- **lane A（时间线与并发，`reports/r35-reset-audit-laneA-timeline-20261206.md`）**：
  16:13 复位前 10 s（16:13:37）ssh 已不通而串口仍收到客机日志到 16:13:47 ⇒ **先局部挂（网络/调度），后整机**；
  第一次窗口的孤儿 `--rollback` **没有活到 16:13**：设备侧 `ready-probe-…T081127Z.log` 末行 08:11:32Z = `GREEN` 后结束
  ⇒ 「孤儿 rollback 与 apply 并发」**证伪**；「停 cell ⇒ vold `reboot_on_failure` ⇒ init 关机」这条序列同日出现 ≥4 次，
  其中 16:47 那次 apply 全绿未复位 ⇒ 该路径本身也**证伪**。
- **lane B（危险原语，`reports/r35-reset-audit-laneB-primitives-20261206.md`）**：16:13 链路上**无可达**的
  reboot/sysrq/fastboot/qbootctl/remoteproc/dd 原语；唯一重副作用 = `rm -rf $LIB/runtime*` + cell/droidloomd stop/start；
  历史同型最接近 #855（cell teardown 伴随 abrupt、零标记、根因未定）。
- **仍未解释的部分**：host 在 16:13:30–47 之间无任何内核消息即失去 ssh（串口继续 10 s）⇒ 与「硬挂/PMIC 复位」一致，
  与色带目视一致；6 组对照 + 两次完整 apply 都 0 复位 ⇒ 挂账为间歇性/硬件面（证据包见 MANIFEST）。
- **无论结论如何都补的防线**（已落地）：`droidloom-61-upgrade.sh` 设备侧单实例锁（flock，并发直接 die）、
  `phase`/`PHASE_LOG` 阶段标记（带 boot_id，复位后指出死点）、`stop_all` 不再吞错；doctor §48 **A8**（含反作弊）；selftest 13/13。
