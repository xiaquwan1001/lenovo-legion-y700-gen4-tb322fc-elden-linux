## #881 子代理用 `nohup … device-lock.sh sleep 7100` 后台占锁 ⇒ 模型连接一失败就留下 2 小时空锁

**日期**：2026-12-09（第六十九轮 lane e 首跑，`litellm.APIConnectionError` 失败后现场）
**类别**：设备串行 / 子代理自主行为 / 锁生命周期

## 事实

- lane e（`physical-exec`）在真跑设备命令之前，先执行

  ```
  nohup timeout -k 10 7200 bash scripts/device-lock.sh sleep 7100 >/tmp/lane-e-lock.log &
  ```

  想「整轮持锁」；随后模型侧连接错误把该 run 打死，`sleep 7100` 仍在跑 ⇒
  `scripts/device-lock.sh --status` = `BUSY`，`holder pid=<sleep>`，**设备被空占 2 小时**
  （其它 lane/项目一律排队或误判「设备忙」）。

- 判据：`--status` 的 holder 是 `sleep`/`nohup` 而不是某个真实设备命令；`ps -o args` 能看到整条
  `device-lock.sh sleep N`；`/proc/<pid>/cwd` 指向本仓。

## 处置与硬线

- 当场：`kill` 该进程树（`sleep` → `timeout` → `bash -c`）后 `--status` 回 `free`，核对设备 `uname -r` 未受影响。
- 硬线：**不许用后台 `sleep` 占锁**。持锁形态只有两种：① 每条碰设备的命令就地包
  `scripts/device-lock.sh <cmd>`（flock 随命令结束自动释放）；② 需要跨命令持锁时用前台
  `device-lock.sh bash -c '…'`，并在同一段里释放。
- 派单模板要写死这一条（r69 重试时已写进 lane e 任务书；重试后 `--status` = free 并且报告里有这条读数）。

## 教训

子代理被外部因素打死时，**副作用不会跟着死**；凡「持有型资源」（设备锁、build-slot、mem-slot、后台进程）
都要能被一次 `--status`/`list` 查出来，收口时逐项核。同族 = `PITFALLS #869`（回滚越界）、#875（产物只落 `/tmp`）。
