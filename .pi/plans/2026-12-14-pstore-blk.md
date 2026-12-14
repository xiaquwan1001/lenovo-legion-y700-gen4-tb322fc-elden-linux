# PLAN — pstore/blk 专用分区（T134 ② 的落地路线）

> 立项 2026-12-14（用户：`可以开始规划专门的分区`）。前置结论见 `reports/ramoops-panic-20261214.md`：
> 本机 ramoops 所在物理区跨复位被改坏（131 072 B 里 44 723 B 错，34 %），且每次复位都是 ABL 冷启动
> （`ddr_init = 1 cold boot`）⇒ **panic 现场只能写 UFS**。
> 已被实测否掉的替代：装置端 `/dev/pmsg0` 心跳（同一物理区）。

## 1 事实（全部现查，勿凭记忆）

| 事实 | 读数 / 来源 |
|---|---|
| UFS LUN0 逻辑扇区 | **4096 B** ⇒ sgdisk/gdisk 会按 512 解析读错（`scripts/gpt-dump.sh` 头注；本轮复核 `gpt-surgery list`：`last_usable=123871226`） |
| 现存 `pstoredump` | first=5939624 last=5972391 = **32768 扇区 = 128 MiB**，GUID `2187997d-3489-d0bf-fe0a-cf543f52cc52`，类型 `71d24153…`，未挂载、无文件系统、mainline 无人用（`DEVICE/README.md` §3 已把它列为 Android 专属可回收） |
| GPT 尾部空闲 | **0**（`linux17.last == last_usable`）⇒ 不能纯追加，必须缩某个分区 |
| `pstoredump` 跨复位保内容 | ✅ 实测：写 1 MiB LCG 图案到 +64 MiB → `systemctl reboot` → 读回 sha 完全一致（`13216012…`） |
| pstore/blk 的代价 | `pstore_zone` 给每个 kmsg chunk `kmalloc(record_size)`，`kmsg 区 = total_size - console - pmsg` ⇒ **分区多大就吃多少内核 RAM**（128 MiB 分区 = ~128 MiB RAM）⇒ 必须切小 |
| 后端互斥 | `pstore_register()` 只允许一个 backend（第二个 `-EBUSY`）⇒ ramoops 必须让位（DT `status="disabled"`） |
| pstore/blk 驱动 | `fs/pstore/blk.c`，`=m` 时模块名 `pstore_blk`；`blkdev` 支持 `PARTUUID=<uuid>`；`kmsg_size/pmsg_size/console_size` 单位 KiB 且须 4 KiB 对齐；`max_reason` 默认 2（OOPS，含 PANIC） |
| panic 上下文写盘的风险 | `psblk_generic_blk_write()` 在 `in_interrupt() || irqs_disabled()` 时直接 `-EBUSY`；且 UFS 的 IO 完成依赖中断/workqueue ⇒ **panic 时可能写不进去甚至卡住**（见 §5 风险 R2） |

## 2 方案（选定）

**把 `pstoredump` 从 128 MiB 缩到 120 MiB，在腾出的尾部插入 8 MiB 新分区 `pstoreblk`，mainline `pstore/blk` 独占使用 `pstoreblk`。**

- 不搬任何分区（目标分区不在尾部，只改它的 `last`），其它 24 个条目的字节完全不变。
- 保留 `pstoredump`（120 MiB）给原厂语义 ⇒ 将来回 Android 不受影响。
- 8 MiB 的内核 RAM 代价可接受；不可回收的只有这 8 MiB + pstore 的 8 MiB 常驻。

### 2.1 GPT 改动（`scripts/gpt-surgery-tb322fc.py resize-mid`，本轮新增子命令）

```
pstoredump: 5939624..5972391 (128 MiB) -> ..5970343 (120 MiB)
pstoreblk:  slot 17  5970344..5972391 (8 MiB)  type=Linux filesystem
                                          PARTUUID=8c39a36f-f560-4315-90d2-9fdd3c87dfff
```

自检（脚本内建 + 独立复核）：两份头 CRC OK、条目 CRC OK、`list` 复核、
**除目标条目外逐字节不变**（`cmp -l` 56 B = 目标 last + 新条目 + 两个 CRC）、
阴性对照（`--new-mib 128`）⇒ `缩出来的 32768 扇区 >= 目标分区现有 32768 扇区，拒绝`。

### 2.2 内核配置（`=m`，理由见 R1）

```
CONFIG_PSTORE_BLK=m
CONFIG_PSTORE_BLK_BLKDEV="PARTUUID=8c39a36f-f560-4315-90d2-9fdd3c87dfff"
CONFIG_PSTORE_BLK_KMSG_SIZE=256          # 20 个 chunk（(8-2-1)MiB / 256KiB）
CONFIG_PSTORE_BLK_CONSOLE_SIZE=2048      # console 前端落盘（顺带补 ③ 的宿主盲区）
CONFIG_PSTORE_BLK_PMSG_SIZE=1024
CONFIG_PSTORE_BLK_FTRACE_SIZE=0
CONFIG_PSTORE_BLK_MAX_REASON=2           # OOPS 级（含 PANIC）
```

DT：`reserved-memory/ramoops@c2000000` 加 `status = "disabled"`（node/reg 保留，可一行回退；平台设备
`c2000000.ramoops` 实测由 `of_platform` 创建 ⇒ `status` 生效）。不删 node 的理由 = 回退成本最低。

## 3 执行顺序（每步都能单独验收）

- **S0 备份**（已完成）：`backup/HA2EXB0E-16+512/gpt-20261214/{gpt_main0.bin,gpt_backup0.bin}`
  （sha `b0aef4657bc9…` / `063d8c8a82e0…`）；回滚脚本 = `scripts/gpt-restore-tb322fc.py`。
- **S1 写 GPT**：`dd if=new-gpt_main0.bin of=/dev/sda bs=4096 seek=0 conv=notrunc` +
  `dd if=new-gpt_backup0.bin of=/dev/sda bs=4096 seek=123871231 conv=notrunc` + `partprobe`。
  验收：`gpt-dump` 重取 ⇒ `list` 与 §2.1 一致；`lsblk` 见 `pstoreblk` 8 MiB；`blockdev --getsize64 /dev/disk/by-partlabel/pstoreblk` = 8388608；
  其它分区 start/size 与 S0 一致；`/` 仍可读写。
- **S2 冷启一次**：确认 GPT 可用、root 正常、`pstoredump`/`pstoreblk` 都在。
- **S3 出件 vk209**：`out/kernel-r99/`（新 worktree 自 `439f5f334b2b`）：DTS `status="disabled"` + 上述 config 片段；`kbuild` 出 Image.gz/dtbs/modules；
  门：`pstore_blk` 在 vmlinux/模块里、`strings` 命中 `pstore_blk`、config 锚点、DT 无 ramoops 平台设备（用 dtbs `fdtget … status` 断言）、
  阴性对照（把 BLKDEV 改成错 PARTUUID ⇒ 上机 attach 必须失败，dmesg 有 `failed to open`）。
- **S4 零写盘上机**（`fastboot boot`）：`modprobe pstore_blk`（或开机自动）⇒ dmesg `attached … (8388608)`；
  `/sys/module/pstore_blk/parameters/blkdev` = PARTUUID；`/sys/fs/pstore` 可枚举。
- **S5 跨复位（非 panic）判据**：`echo marker > /dev/pmsg0`（走 pstore/blk 的 pmsg 前端）→ `systemctl reboot` →
  `/sys/fs/pstore/pmsg-pstore_blk-0` 含 marker（**这一步就证明「UFS 通道可用」**，与 panic 无关）。
- **S6 panic 判据**：`echo c > /proc/sysrq-trigger` → 自动重启 → `/sys/fs/pstore/dmesg-pstore_blk-0` 含 `Kernel panic`；
  同时核 `pstore-catch.service`（设备侧已有）把它归档到 `/var/log/pstore/`。
- **S7 收尾**：模块部署、`check-doctor`、报告 `reports/pstore-blk-partition-20261214.md` + `PITFALLS` + 版本账 vk209 + T134 ②③ 更新、提交推送。

## 4 回滚

| 场景 | 动作 |
|---|---|
| GPT 写坏 / 起不来 | EDL 或 Linux 侧 `dd` 回 S0 的两份 bin（`scripts/gpt-restore-tb322fc.py`），主备表同时回 |
| 新核有问题 | 重刷 vk208 件 `out/kernel-r98/boot-elden-ramoops.img`（boot_b 现役） |
| 只想停用 pstore/blk | DT 去掉 `status="disabled"`（ramoops 回来）+ 不 modprobe `pstore_blk`；分区留着无害 |

## 5 风险与对策

- **R1 早启 attach 竞态**：`pstore_blk` 若 `=y`，`late_initcall` 时 UFS/SCSI 异步扫描可能还没出盘 ⇒ `-ENODEV` 且不重试。
  对策 = 本轮先 `=m`，由 userspace（udev 之后）加载；等 S5/S6 通过再评估是否用 initramfs 内置提前到 root 挂载前。
- **R2 panic 上下文写 UFS 可能失败/卡住**：`psblk_generic_blk_write` 在 IRQ 关/原子上下文直接 `-EBUSY`；UFS 完成依赖中断。
  ⇒ 先做 S5（普通上下文）证明通道，再做 S6；S6 若卡死需**长按电源键**恢复（物理动作，事先告知）。
  保底：`panic=15` 仍在，且 ABL logfs 每次启动落盘（T134 ④）提供重启侧证据。
- **R3 pstore-zone 的 128 MiB 上限**：`register_pstore_zone` 把 `total_size` 截到 ≤128 MiB（我们是 8 MiB，不受影响）。
- **R4 分区被别的东西写**：`pstoredump` 已实测跨复位不变；`pstoreblk` 只给 pstore/blk（`O_EXCL` 打开）。
- **R5 udev/其它服务碰新分区**：不在 fstab、无文件系统、无 udev 规则 ⇒ 只有 pstore_blk 会 `O_EXCL` 打开。

## 6 判据（收口口径，机械可查）

1. `parted /dev/sda unit s print` 里 `pstoreblk` = 2048 扇区（8 MiB），`pstoredump` = 30720 扇区（120 MiB），其它 24 条与 S0 逐字节一致。
2. `blockdev --getsize64 /dev/disk/by-partlabel/pstoreblk` = 8388608。
3. `dmesg` 有 `pstore: Registered pstore_blk` 之类 attach 行 + `attached … (8388608)`；`/sys/fs/pstore` 可枚举。
4. **S5 红/绿判据**：pmsg marker 跨冷启动可读（现状必红：ramoops 侧不可用）。
5. **S6 红/绿判据**：`dmesg-pstore_blk-0` 含 `Kernel panic` 且 > 8 KiB 文本（现状必红）。
6. 阴性对照：BLKDEV 指向不存在的 PARTUUID ⇒ attach 失败（证明「能 attach」不是恒真）。

---

## 7 执行结果（2026-12-14 收口，逐条对 §3 验收）

| 步 | 结果 | 读数 |
|---|---|---|
| S0 备份 | ✅ | `backup/HA2EXB0E-16+512/gpt-20261214/{gpt_main0.bin,gpt_backup0.bin}`（sha `b0aef465…`/`063d8c8a…`） |
| S1 写 GPT | ✅ | 写后重 dump 与本地两份 bin 逐字节一致；`pstoreblk` 8 MiB、`pstoredump` 120 MiB、其余 24 条不变 |
| S2 冷启 | ✅ | 新表可用、`/` 可读写、by-partlabel 与 PARTUUID 都在 |
| S3 出件 | ✅ | `out/kernel-r99/boot-elden-pstoreblk.img` sha `2c279fd1…`、UTS `…-gecf6cff7cb06`；门 `PASS=8 FAIL=0 SKIP=0`（含 G6 = fs/pstore 里禁止新增 `pr_*`，阴性对照 2） |
| S4 上机 attach | ✅ | `pstore_zone: registered pstore_blk as backend for kmsg(Oops,panic_write) pmsg console` + `attached … (8388608)` |
| S5 跨复位 pmsg | ✅ **绿** | 写 `pstoreblk-mark-052441 …` → 冷启动 → `/sys/fs/pstore/pmsg-pstore_blk-0` 44 B 逐字读回 |
| S5b 跨复位 console | ✅ **绿**（额外收获，补 ③） | 每 boot 导出上一 boot 的 console（218 732 / 223 832 B）→ 归档 `/var/log/pstore/` |
| S6 panic | ❌ **红** | 无 `dmesg-pstore_blk-0`、kmsg 区（20×256 KiB）全零、console 记录止于 panic 前（uptime 73.5 s）；根因 = `psblk_generic_blk_write()` 在 panic（IRQs off）时 `-EBUSY` |
| S7 收尾 | ✅ | 报告 `reports/pstore-blk-partition-20261214.md`、坑 `PITFALLS #927/#928`、版本账 vk209 |

**与 §5 风险的对照**：R1（早启竞态）实际形态是「multi-user 那一刻 by-partlabel 还没出现」⇒ 已在
`pstore-catch.sh` 里等节点 ≤120 s + `/dev/sda18` 兜底；R2（panic 写不进/卡住）实测**不卡**（被拒即返回），
但正因如此 panic 记录留不住 ⇒ 结论改为走 kdump。**新增风险 R6（自伤）**：在 pstore console 前端里 `pr_*`
会自激成 boot 循环，本轮真踩（`PITFALLS #928`，需用户物理进 fastboot 才救回）。
