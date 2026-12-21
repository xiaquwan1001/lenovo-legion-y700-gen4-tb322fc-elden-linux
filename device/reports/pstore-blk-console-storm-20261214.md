# pstore/blk 上机后 printk 自激风暴（启动死循环）取证 — 2026-12-14

> 取证方 = 交接会话（旁观，不持有设备面）；设备面/出件方 = 同目录另一会话（T134 ② 的落地 lane）。
> **2026-12-14 14:4x 经设备面会话订正一处**：console 前端不是「只剩风险面」——IRQs-off 时被拒的 console 写
> 会被 `fs/pstore/zone.c` 标 dirty、由 500 ms 后的 workqueue 补写，实测每轮产出
> `console-pstore_blk-0` = 218 732 / 223 832 B（内容 = 上一 boot 的 console，含 droidloom 行），`/var/log/pstore/` 已归档多份。
> 故 `CONFIG_PSTORE_BLK_CONSOLE_SIZE=2048` **保留**；§4-2 的「建议 =0」据此撤回。panic 时 workqueue 跑不起来 ⇒ panic 记录仍红，与 console 通道可用是两件事。
> 本文件只记录**现场读数**与因果链，不改对方的判定与方案。原始日志在宿主侧
> `/var/log/elden-serial/ttyACM0.log`（`elden-serial-logger.service` 抓 `/dev/ttyACM0`）。

## 0 结论（一句话）

上机风暴不是 pstore/blk 的 console 前端"本身"炸，而是**诊断打印打在了一个自我喂食的路径上**：
诊断 `pr_err()` 本身是 console 输出 ⇒ 又走 pstore_blk console 前端 ⇒ 又被 `irqs_disabled=1` 拒 ⇒ 又打印
⇒ 自激。`b75308db5`（加诊断）引入、`ecf6cff7c`（Revert 同一提交）消除；同 UTS 前后两轮启动的实测对照见 §2。

## 1 现场读数（全部现查，命令在 §5）

| 项 | 读数 |
|---|---|
| 宿主侧串口日志体量 | **4 274 879 870 B / 75 088 207 行**（单个文件，未轮转） |
| `psblk write refused: in_interrupt=0 irqs_disabled=1 in_panic=0` 行数 | **33 393 006** |
| `pstore_blk: attached …` 行数 | 22 |
| `printk: legacy console [pstore_blk-1] enabled` 行数 | 43（⇒ 每轮 modprobe 都可能重复注册 console） |
| 宿主侧 USB 反复枚举 | 13:00 起 **50 次 `usb 1-1: new high-speed` + 50 次 `USB disconnect`**（≈30 s 一轮） |
| 风暴峰值行间隔 | 同 task 连续行 22–23 µs ⇒ **≈4.4 万行/s** |

## 2 因果链（同一段日志内可见，行号取自 4.2 GB 文件）

```
[   10.670609][ T1379] pstore_zone: registered pstore_blk as backend for kmsg(Oops,panic_write) pmsg console
[   10.672071][ T1379] printk: legacy console [pstore_blk-1] enabled
[   10.672139][ T1379] pstore_blk: attached /dev/disk/by-partlabel/pstoreblk (8388608) (no dedicated panic_write!)
[   10.687056][  T180] pstore_blk: psblk write refused: in_interrupt=0 irqs_disabled=1 in_panic=0
[   10.687080][  T180] pstore_blk: psblk write refused: in_interrupt=0 irqs_disabled=1 in_panic=0
…（此后 3300 万行）
```

- 触发条件 = 上面那行 `pr_err()`（`b75308db5` 新增，源码见 §5）出现在
  `psblk_generic_blk_write()` 的 `in_interrupt() || irqs_disabled()` 早退分支里。
- 放大器 = `pstore_blk` 的 **console 前端就位**：任何 console 输出都会进 `psblk_generic_blk_write()`；
  而 console 写上下文实测就是 `irqs_disabled=1` ⇒ **每一次 console 写都被同步拒绝**（不是偶发）。
  注意「被拒」≠「丢」：`fs/pstore/zone.c` 会把该 zone 标 dirty，由 500 ms 后的 workqueue 重试写入
  （实测 `console-pstore_blk-0` 每轮 218 732 / 223 832 B）⇒ 被拒只是把落盘从同步挪到异步。
  panic 时 workqueue 已停 ⇒ 同步被拒 = 真丢，这才是 panic 记录为红的根因（与 console 通道可用无关）。
- 负反馈闭环 = `pr_err()` 是 console 输出 ⇒ 再进同一条被拒路径。诊断打印因此把"被拒"变成了风暴。
- **订正**（相对初判）：console 前端单独存在时只表现为「一堆被静默拒绝的写」，不会自激；
  自激的充分条件是「该路径里有 printk」。

### 2.1 修复前后的同 UTS 对照（本会话实测）

| 启动 | UTS | 结果 |
|---|---|---|
| `b75308db5`（HEAD 带诊断） | `…-gb75308db5991` | 风暴：uptime 10.6 s 起 4.4 万行/s，SSH 起不来、USB 每 30 s 断一次，**用户物理进 fastboot 才救回** |
| `ecf6cff7c`（= Revert，当前 r99） | `…-gecf6cff7cb06` | 同一镜像、同一 modprobe.d、同一 8 MiB `pstoreblk`：`attached …(8388608)` 后 **无风暴**，uptime 47 s 已正常跑 droidloom（日志尾部是 `healthd`/`servicemanager` 行） |

当前（14:24 复核）该 UTS 的 `pstore_blk` 已随 `/lib/modules/<UTS>/updates/` 部署，attach 后
`/sys/fs/pstore/` 里同时出现 `console-pstore_blk-0` 与 **`pmsg-pstore_blk-0`**（pmsg 跨复位可读 ⇒ T134 ② 的 S5 通道已通）。

## 3 影响面

- **可用性**：风暴期间设备不进入可用态（USB gadget 每 ~30 s 掉一次，`sshd` 拿不到窗口），只能物理恢复
  （长按/进 bootloader）⇒ 属"必须当事故对待"的等级，不是可容忍的背景噪声。
- **宿主侧**：串口日志单文件涨到 4.2 GB（本轮已停在 14:18:15 `serial closed`），占 `/` 分区；
  未做轮转 ⇒ 类似风暴会持续吃盘。
- **误导性**：风暴行里 `in_panic=0` 会让人以为"panic 路径没问题"，实际它恰恰说明**这是普通 console 写路径**。

## 4 建议（判据形式，交给设备面会话裁定）

1. `pr_err` 类诊断**不得**出现在 `pstore` 写路径的拒绝分支里；要留证据就落到一个 ring buffer / 计数器
   （`/sys/kernel/debug` 或 atomic 变量），由用户态读，**绝不 printk**。可加的机检：对
   `fs/pstore/*.c` 的 `EBUSY` 早退分支做 grep 断言（出现 `pr_*` 即红）。
2. ~~`CONFIG_PSTORE_BLK_CONSOLE_SIZE=0`~~ **已撤回（2026-12-14 14:4x，设备面会话订正）**：console 前端确实有产出
   ——IRQs-off 的写被标 dirty、由 workqueue 补写，`console-pstore_blk-0` 每轮 218 732 / 223 832 B，是
   「宿主不在线也能拿到上一 boot console」（T134 ③ 缺口）的唯一来源。保留 2048；要防的是**写路径里的新 printk**，
   不是 console 前端本身。
3. `elden-serial-logger` 加体量上限（风暴时会以 4.4 万行/s 写盘，4.2 GB 只用了约 15 分钟窗口）。
4. `PITFALLS` 条目已由设备面会话定为 **#928**（本文件不重复登记）：拒绝分支禁止 printk —— 诊断打印会经
   console 前端自激成启动死循环。机检落点由对方实现为 r99 门的 `G6 = 0`（禁止本地补丁在 pstore 路径里引入打印），
   比全仓 grep 更便宜也更准。

## 5 复现命令（只读取数）

```bash
L=/var/log/elden-serial/ttyACM0.log
grep -ac 'psblk write refused' "$L"        # 33393006
grep -ac 'pstore_blk: attached' "$L"       # 22
grep -ac 'legacy console \[pstore_blk-1\] enabled' "$L"   # 43
grep -an 'psblk write refused' "$L" | head -2             # 首行 23938（uptime 10.687056）
sed -n '23930,23945p' "$L"                                # attach → refused 的相邻行
wc -l < "$L"                                # 75088207
journalctl -k --since '13:00' | grep -c 'usb 1-1: USB disconnect'   # 50
git -C out/kernel-r99/wt log --oneline -3   # ecf6cff7c Revert / b75308db5 加诊断
git -C out/kernel-r99/wt show b75308db5     # 出问题的 pr_err 原文
```

## 6 本会话在设备上做过的动作（供对账，均已复原）

1. 只读 ssh 查状态（`uname -r` / `lsmod` / `dmesg` / `ls /sys/fs/pstore` 等），未写任何分区。
2. 曾把设备侧 `/etc/modprobe.d/pstore_blk.conf` 改名 `.disabled` 试图止血，**随即改回原名**
   （现存 759 B、mtime `12月14日 13:23`、md5 `f885d6d139f9783b6ef6329590639402`）。
3. 误跑 `scripts/device-lock.sh status`（正确子命令是 `--status`）⇒ 瞬时自持锁并立即释放；
   `--status` 复核 = `free`。
