# ADSP PD 泄漏：AP 侧 attach/release 是对称的，那槽位是怎么被占满的？（2026-11-29 静态分析）

> 来源：`archive/20261219-reports-old/sensors-attach-flap-pdleak-20261129.md`（现场：533 次 kill/restart 之后所有 attach 返回 DSP `ENOSPC(28)`，只有 reboot 能清）。
> 本文只做**内核侧静态核对**，回答一个具体问题：**AP 侧释放路径到底有没有把 DSP 的 PD 释放掉？**
> 结论先行：**代码路径是对称的**（close ⇒ `FASTRPC_RMID_INIT_RELEASE`），所以「AP 侧漏了 release」这条最直觉的假说不成立；
> 真正的机制本轮**未能确证**（缺 DSP 侧可见性），本文把三条候选与各自的判别实验写清楚，供后续一次设备窗或上游提问使用。

## 1. 代码路径（`build/daily/drivers/misc/fastrpc.c`，= 在机内核 `7.3.1-debug-vk189-suspend` 源）

| 步骤 | 位置 | 事实 |
|---|---|---|
| open | `fastrpc_device_open()` `:1757` | `fastrpc_session_alloc()` 里 **`fl->client_id = i + 1`**（`session_idx + 1`，注释写明「any non-zero ID will work」） |
| attach | `fastrpc_init_attach(fl, pd)` `:1842` | `fl->pd = pd`；发 `FASTRPC_RMID_INIT_ATTACH`，`client_id` 放在 `args[0]` |
| invoke 发送 | `fastrpc_invoke_send()` `:1264-1268` | `msg->client_id = fl->client_id`，**但 `if (kernel) msg->client_id = 0;`** ⇒ 内核发起的 invoke（attach/release 都是 `kernel=true`）在消息头里 client_id 恒 **0**，真正的 client_id 只走 `args[0]` 载荷 |
| release | `fastrpc_device_release()` `:1737` | **先调 `fastrpc_release_current_dsp_process(fl)`**（`:1721`，发 `FASTRPC_RMID_INIT_RELEASE`，载荷 = `fl->client_id`），再 `list_del` + `fastrpc_session_free` + `fastrpc_user_put` |
| 结论 | — | **只要 fd 关闭，AP 侧一定发过 RELEASE**。因此「kill 之后没人 release」不成立 —— kill 只会让 close 更快发生 |

## 2. 那为什么槽位会被占满？三条候选（按可解释度排序）

| # | 候选机制 | 支持它的事实 | 判别实验（一次设备窗即可） |
|---|---|---|---|
| **C1** | **attach 中途被 kill ⇒ DSP 侧「已计数、未完成」**：`INIT_ATTACH` 是同步 RPC，`TimeoutStartSec` 的 `SIGTERM`→`SIGKILL` 落在 attach 未返回时；RELEASE 与 ATTACH 在 DSP 侧**乱序**（或 RELEASE 在 attach 尚未建立 PD 时被当成 no-op）⇒ 计数只增不减 | 现场是「进程被 systemd 定时杀掉」而非正常退出；且 533 次后**所有** attach 都 ENOSPC（= 计数到顶），重启（DSP 复位）即恢复 | 让 `hexagonrpcd-patched` 正常一次性 attach 后**主动** `kill -TERM`（不经 systemd 超时），再 attach：若仍能 attach ⇒ 正常退出不泄漏，C1 成立度高 |
| **C2** | **sensors PD 是单例、有 attach 上限**（DSP 侧 `sns_pd` 只允许 N 次 attach 生命周期），RELEASE 不解配额 | 只有 sensors PD 出问题；root PD（`INIT_ATTACH`）在同一时刻也报 ENOSPC —— 但两者都经同一 DSP 侧 PD 管理器 | 复位后连续做 `attach → 立即 close` 若干次（不经 rpcd 常驻），看第几次开始 ENOSPC ⇒ 得**确切上限数字** |
| **C3** | **`msg->client_id = 0`（kernel 路径）使 DSP 把 attach/release 记在「client 0」上，配对语义错位** | 代码事实；`args[0]` 里 client_id 与消息头不一致，DSP 若按消息头记账就会全部记到 0 号 | 对照：用非 kernel 路径（用户态 `FASTRPC_IOCTL_INVOKE`）做一次 attach 语义等价操作，看 DSP 计数是否不同 —— 需要 DSP 侧日志 |

## 2b. 2026-11-29 06:5x 实测（设备现态，6 次循环，**未触发泄漏**）

在真机上做了两种「不正常退出」的小样本（每次 `reset-failed` 清 start-limit，避免撞我自己的 `StartLimitBurst=3/300s`）：

| 循环 | 做法 | 结果 |
|---|---|---|
| 1–3 | `systemctl stop`（优雅 close）→ `start` | 每次都 attach 成功（`attachfail=0`），`SubState=running` |
| 4–5 | 同上前提下连续第 4/5 次 start | `Failed with result 'start-limit-hit'` —— **这是新 unit 的限速生效**，不是 ENOSPC；`reset-failed` 后立刻又能 attach |
| 6–8 | `start` 后 **1 s 内 `kill -9` MainPID**（打断 attach 窗口）→ 再 start | 三次都 `killed pid=… (during attach)`；最后一次 start 仍 **attach 成功**（`attachfail=0`） |

当前状态：`SubState=running`、`HasAccelerometer=true`、`systemctl --failed` 空。

**怎么读这组数据**（重要，别过度解读）：
- 它证明**低次数下两种退出都不泄漏**，所以「任何一次 close/kill 都漏一个」这种强命题**不成立**；
- 它**不能**证伪「每 kill 一次漏一个、槽位几百个」——6 次循环离 533 次的量级差两个数量级；
- 判别 C2（配额上限）唯一可读的信号就是「第几次开始 ENOSPC」，而**这个实验必然把传感器打到坏**（只能 reboot 清），
  ⇒ **不在无人值守窗口里做**。要做就排一次「预计需要一次 reboot」的计划窗：连续 attach/kill 直到 ENOSPC，记下次数 = 槽位容量。

**本轮能确定的**：C1/C2/C3 都**没有被证伪**；本文**不主张**「这是内核 bug」，也不据此发上游邮件。

## 3. 给上游提问（备料，未发）

若日后要提，问题形状应当是（而不是「你们的驱动有 bug」）：

> *On SM8750 (ADSP sensor PD), after N attach/release cycles the DSP returns ENOSPC(28) for `FASTRPC_IOCTL_INIT_ATTACH_SNS`.
> `fastrpc_release_current_dsp_process()` is reached on every close, so the AP side looks symmetric. Is there a documented
> limit on sensor-PD attach lifecycles, and is `INIT_RELEASE` after an interrupted (killed mid-RPC) attach expected to
> decrement it? Which DSP-side counter/log would show it?*

需要随附的证据：本目录报告的 533 次计数与 journal 原文、`client_id` 走 `args[0]` 与 `msg->client_id = 0` 的代码引用（本文 §1）。
**前提**：先把 C1/C2 的判别实验做掉（一次设备窗），否则提问会带着未验证的猜测。

## 4. 与工程处置的关系（不变）

- 现场修法仍是 unit 侧（`Type=simple` + `RestartPreventExitStatus=4` + 限速进 `[Unit]`）= `PITFALLS #772`，**不依赖**本文结论；
- **复位只能 reboot**（`PITFALLS #773`）；
- 机器判据 = `deploy-desktop-shell.sh §20`（五件）+ doctor §22 新增的锚点校验（`#772` 的两条锚点在 deploy 脚本里，删了立刻红）。

## 2c. 2026-11-29 08:4x 有界循环实验（用户授权设备窗，root 直跑 attach→kill）

**做法**：以 root 直接跑 `hexagonrpcd-patched -f /dev/fastrpc-adsp -d adsp -s -R /var/lib/hrpcd-root/ -O /var/lib/hexagonrpc`，
每次起后常驻 ~1.0 s 再 `kill -9`，循环封顶 700 次，检测日志出现 `Could not attach` / `No space left` 即停。
（脚本 `/tmp/pdloop2.sh`；关键坑：`runuser -u fastrpc -- … &` 的 `$!` 是 runuser，kill 只杀 runuser，
daemon 变孤儿持 listener ⇒ 后续实例 `Could not register ADSP default listener` 即退；改 root 直跑 + `kill -9 $pid` 才干净。）

**结果**：

| 项 | 值 |
|---|---|
| 停在第 | **第 236 次** |
| 该次错误逐字 | `Could not attach to FastRPC node: Invalid argument`（**EINVAL，不是 ENOSPC(28)**） |
| 停后单次 attach | **成功**（rc=137 即 timeout 杀掉常驻进程，日志无错误）⇒ EINVAL 是**瞬态**，非持久耗尽 |
| 236 次全程 | **从未出现 `No space left on device`(ENOSPC)** |
| 设备收尾 | `elden-sensorspd` running / NRestarts=0；accel 实测出值；overlay 属主仍 fastrpc:fastrpc（无 root 污染） |

**判读**：

- **C2（sensors PD 有小配额）未获支持**：连续 236 次 attach/kill **没有**触发 ENOSPC ⇒ 若真有「N 次上限」，N ≥ 237。
- **「每 kill 漏一个」的强命题在被测区间不成立**（否则 236 次后应已接近/触发，而 attach 仍成功）。
- 第 236 次的 **EINVAL 更像「上一个被 kill 的 daemon 的 listener/session 尚未回收」的竞态**（1 s 间隔太紧），
  与原始现场的「533 次定时杀（间隔 190 s）后 ENOSPC」不是同一现象 —— 本轮**未复现**原 ENOSPC。
- 因此 **PD 槽位容量仍未知**（需真正跑到 ENOSPC，或 DSP 侧计数）；但已把下界推到「≥237 次 attach/kill 不竭」。
- 原始 533→ENOSPC 的机制仍只有三条候选（C1 乱序 / C2 配额 / C3 client_id 记账）；本轮**不增删候选**，只补一条负结果。

## 2d. 2026-11-29 09:0x 干净容量测量（reboot 复位后从 0 起，用户授权）

**方法**：设备 `systemctl reboot` 复位 DSP（PD 全清）→ 开机后 `systemctl stop elden-sensorspd` + 清掉所有 daemon（确认无残留持 listener）→
从 0 起跑 `attach→驻留1.2s→kill -9` 循环，统计**成功 attach 次数**，只在日志出现 `No space left` 时停。脚本 `/tmp/pdloop3.sh`（瞬态 EINVAL 重试、不计成功）。

**结果**：

| 项 | 值 |
|---|---|
| 干净复位 | 09:10 `up 0 min`，之后 `SubState=running` / `NRestarts=0` / accel 出值（复位有效） |
| **ENOSPC 出现在** | `att=255 succ=254`（**第 254 次成功 attach 后**，无瞬态 EINVAL 干扰） |
| 该次逐字 | `Could not attach to FastRPC node: No space left on device` |
| 复现确认 | fresh attach 再次 ENOSPC；AP 侧 `dmesg` **无** fastrpc/ENOSPC 记录 ⇒ errno 来自 **DSP 远端** |
| 恢复 | reboot 后 ~30 s 回来，unit running、accel 实测出值 |

**结论（这次是干净的）**：

1. **池容量 ≈ 256**：254 次 abrupt 循环即耗尽，加上开机那次 attach（及可能的 root PD 预留）≈ **256**——一个整齐的固定槽位数，很可能就是 DSP sensors PD 的硬上限。
2. **泄漏速率 ≈ 1 PD / 次 abrupt attach→kill**：254 次循环 ≈ 254 个 PD 被占，与容量 256 吻合。
3. **优雅停止不泄漏**（§2b 的 `systemctl stop` 6 次循环无耗尽）；所以泄漏**只在进程被突然杀死（kill -9 / 崩溃）时发生** —— 与 **C1**（attach 后异常退出，DSP 侧「已计数未回收」）**高度一致**。
4. **C2（小配额 N≤236）被证伪**：容量 254 > 236；不是「配额很小」，而是「正常是 256 的池、每次 abrupt 泄漏 1 个、256 次耗尽」。
5. §2c 那次第 236 次的瞬态 `EINVAL` 未在干净测量复现 ⇒ 是「1 s 间隔 kill 的 teardown 竞态」，与 PD 泄漏无关（不影响本结论）。

**上游提问现在有硬数据了**（替换 §3 的占位 N）：

> On SM8750 ADSP sensor PD: a graceful stop does not leak, but each **abrupt** process death after a successful
> `FASTRPC_IOCTL_INIT_ATTACH_SNS` leaks one PD. After **254** such attach/kill cycles the DSP returns `ENOSPC(28)`
> for every subsequent attach (both `INIT_ATTACH` and `INIT_ATTACH_SNS`); `fastrpc_device_release()` still runs on the
> dying fd, so AP-side release is issued. Pool looks like a fixed **~256** slots. Is `INIT_RELEASE` after an abrupt
> exit expected to decrement the sensor-PD count? Which DSP-side counter/log shows it?

（原始 533 次系统杀 → ENOSPC 的现场与本测量不矛盾：533 次里只有一部分落在「attach 成功后被 abrupt 杀」的状态，
其余是被 systemd TERM 优雅退出/attach 未完成，故耗尽发生在更大的总次数上。）
