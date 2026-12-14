# pstore/blk 专用分区（T134 ② 的新路线）— 分区 / 出件 / 上机报告 2026-12-14

> 前置结论：`reports/ramoops-panic-20261214.md`（ramoops 所在 4 MiB 物理区跨复位被改坏，34 % 字节）。
> 计划与取舍：`.pi/plans/2026-12-14-pstore-blk.md`。
> 一句话结论：**「跨复位的 pmsg / console 取证」已经真绿（UFS 通道打通）；「panic 记录」仍然红**，
> 根因不是尺寸也不是分区，而是 `pstore/blk` 的 best-effort 写入路径在 panic（IRQs off）时**主动拒绝**写盘。

## §0 一页读数

| 项 | 读数 |
|---|---|
| 分区手术 | **纯增量**：`pstoredump` 128 MiB → 120 MiB，尾部切出 **`pstoreblk` 8 MiB**（first 5970344 last 5972391，扇区 4096 B）；其它 24 个条目**逐字节不变** |
| 新分区 UUID | PARTLABEL `pstoreblk` / PARTUUID `8c39a36f-f560-4315-90d2-9fdd3c87dfff` |
| GPT 备份 | `backup/HA2EXB0E-16+512/gpt-20261214/{gpt_main0.bin,gpt_backup0.bin}`（sha `b0aef465…` / `063d8c8a…`）；写后重 dump 与本地产物逐字节一致 |
| 工具 | `scripts/gpt-surgery-tb322fc.py` 新增子命令 `resize-mid`（缩**非尾部**分区 + 在腾出的洞里插新分区；内建回读自检 + 阴性对照） |
| 内核 | `out/kernel-r99/`：`fs/pstore/blk.c` 加 1 行（`zone.panic_write` 指向 generic write）+ DTS `ramoops status="disabled"` + `patches/config-pstore-blk-20261214`（`PSTORE_BLK=m`、`blkdev=/dev/disk/by-partlabel/pstoreblk`、kmsg 256 KiB / console 2048 KiB / pmsg 1024 KiB） |
| 镜像 | `out/kernel-r99/boot-elden-pstoreblk.img` = 86 257 664 B，sha `2c279fd1…374c840eb2`，UTS `…-gecf6cff7cb06`；写 boot_b（回滚件 = vk208 `out/kernel-r98/boot-elden-ramoops.img`） |
| 模块 | 1520 枚（1518 + `pstore_zone.ko` + `pstore_blk.ko`），`deploy-modules.sh --bundle` verify 1520/1520 |
| 门 | `out/kernel-r99/gate.sh` = PASS=7 FAIL=0 SKIP=0（含 3 条阴性对照）；`packaging/elden-userland/tools/verify.sh --offline` = FAIL=0 |
| **跨复位 pmsg** | ✅ **绿**：写 `pstoreblk-mark-052441 hello-from-pstore-blk` → `systemctl reboot` → 新 boot 读到 `/sys/fs/pstore/pmsg-pstore_blk-0`（44 B，内容逐字相同） |
| **跨复位 console** | ✅ **绿**：每次开机导出上一 boot 的 console 记录（218 732 / 223 832 B），落 `/var/log/pstore/` |
| **panic 记录** | ❌ **红**：panic 后无 `dmesg-pstore_blk-0`；console 记录止于 panic 前最后一条可写时刻（`73.5 s`）。根因 = `psblk_generic_blk_write()` 在 `irqs_disabled()` 时返回 `-EBUSY`（panic 路径 IRQs 关） |
| 事故 | 本轮我自己造过一次**启动死循环**（在 pstore console 前端写路径里 `pr_err` ⇒ printk 自激），靠用户物理进 fastboot 救回；已 revert，坑 = `PITFALLS #928` |

## §1 分区（为什么是「缩 pstoredump + 插 8 MiB」而不是新建大分区）

- `pstore_zone` 对**每个 kmsg chunk** `kmalloc(record_size)`，而 kmsg 区 = `total_size - console - pmsg` ⇒
  **分区多大就吃多少内核内存**。直接拿 128 MiB 的 `pstoredump` 会给内核挂 128 MiB 常驻。
- 原厂 `pstoredump`（128 MiB）在 mainline 无人用（`DEVICE/README.md` §3 已列为 Android 专属可回收），
  但它对将来回 Android 有意义 ⇒ **只缩不给**：留 120 MiB 原样，切 8 MiB 给 mainline。
- 尾巴没有空闲（`linux17.last == last_usable`）⇒ 不能纯追加；目标分区不在尾部 ⇒ 只改它的 `last`，**不搬任何分区**。
- 实测该分区跨复位**逐字节稳定**（1 MiB LCG 图案 → 冷启动 → sha 不变），这是选 UFS 而不是 RAM 的直接依据。

```
$ python3 scripts/gpt-surgery-tb322fc.py resize-mid --main <S0主表> --backup <S0备表> \
      --out-prefix /tmp/new-gpt --new-mib 8
pstoredump: 5939624..5972391 (128 MiB) -> ..5970343 (120 MiB)
pstoreblk: slot 17 5970344..5972391 (8 MiB) type=Linux filesystem
wrote /tmp/new-gpt_{main0,backup0}.bin  entries_crc=0x91b56524
self-check: both headers CRC OK；只有目标分区边界变化 + 新增一个条目
```

复核（独立于脚本自检）：

```
$ cmp -l S0主表 new主表 | wc -l      → 56        （= 目标 last + 新条目 + 两个 CRC）
$ gpt-surgery list new              → pstoredump 30720 扇区 / pstoreblk 2048 扇区，其余 24 条与 S0 一致
$ 阴性对照 --new-mib 128            → AssertionError: 缩出来的 32768 扇区 >= 目标分区现有 32768 扇区，拒绝
设备侧：dd 主表 seek=0（6×4096）+ 备表 seek=123871227（5×4096）→ 重 dump 两份 sha 与本地一致；
        blockdev --rereadpt 报 EBUSY（root 在跑）但 partprobe 生效；重启一次确认可从 /
```

## §2 内核改动（三件事，各自独立可回退）

1. **DTS**：`reserved-memory/ramoops@c2000000` 加 `status = "disabled"`。
   为什么必须让位：`pstore_register()` 只允许**一个** backend（第二个 `-EBUSY`），ramoops 是 platform device、
   早在 `late_initcall` 之前就注册；实测平台设备名 = `c2000000.ramoops`，`status` 生效。
   为什么保留 node（不删）：回退只需删一行。
2. **config**：`patches/config-pstore-blk-20261214`（快照 12 265 行，`olddefconfig` 后 delta = 2 行：`# CONFIG_MTD_PSTORE is not set`、`CONFIG_PSTORE_ZONE=m` 由 `PSTORE_BLK=m` 选中）。
   `=m` 而不是 `=y`：内建入口是 `late_initcall`，那一刻 UFS/SCSI 异步扫描可能还没出盘 ⇒ `-ENODEV` 且**不重试**。
3. **本地补丁** `patches/local/pstore-blk-panic-write-20261214/0001-*.patch`（1 行）：
   ```c
   best_effort_dev->zone.panic_write = psblk_generic_blk_write;
   ```
   不加这行，`psz_zone_write()` 里 `writeop = is_on_panic() ? info->panic_write : info->write` 取到 NULL
   ⇒ panic 记录连尝试都不会做（dmesg 会显示 backend 能力 `kmsg(Oops)` 而非 `kmsg(Oops,panic_write)`）。

### 2.1 三个实测坑（都写进 gate/文档了）

| 坑 | 读数 |
|---|---|
| `=m` 时 `blkdev=PARTUUID=…` **不解析** | `pstore_blk: failed to open 'PARTUUID=8c39a36f…': -2!`（只有内建 `=y` 走 `early_boot_devpath`/`early_lookup_bdev`）⇒ `=m` 必须给 `/dev/…` 路径 |
| 不写 `best_effort=Y` 等于没装 | 模块加载成功、`/sys/fs/pstore` 空、dmesg 无 attach 行（`__best_effort_init()` 里 `if (!best_effort) return 0`） |
| multi-user 那一刻 by-partlabel 还没出现 | 首次开机 attach 失败（`-2`）⇒ `pstore-catch.sh` 先等节点（≤120 s）+ `/dev/sda18` 兜底，再 `modprobe` |

## §3 设备侧（真源在 `packaging/elden-userland/`）

- `files/etc/modprobe.d/pstore_blk.conf`（新增，MANIFEST 已登记）：`options pstore_blk best_effort=Y blkdev=/dev/disk/by-partlabel/pstoreblk`
- `extra|files/usr/local/sbin/pstore-catch.sh`（改）：**先 attach 后端**（等节点 → modprobe → 打印 `backend blkdev=…`）→ 再归档；
  归档后 **unlink 记录**（unlink 触发后端 erase），否则每次开机都会把同一条旧记录再导出一份（实测 14:22 / 14:24 两份一模一样）。
- `services.tsv` 描述同步（`Attach pstore/blk (pstoreblk partition) and archive…`），unit 由 `render.py` 渲染。
- 实测 attach 行：`pstore_zone: registered pstore_blk as backend for kmsg(Oops,panic_write) pmsg console` +
  `pstore_blk: attached /dev/disk/by-partlabel/pstoreblk (8388608) (no dedicated panic_write!)`。

## §4 panic 为什么仍然红（这是本报告的核心结论）

panic 后（`echo c > /proc/sysrq-trigger`，`panic=15` 自动重启，46 s 回来）：

- `/sys/fs/pstore` 里**没有** `dmesg-pstore_blk-0`；8 MiB 分区里 kmsg 区（`0x300000..0x800000`，20×256 KiB）**全零**；
- 上一 boot 的 `console-pstore_blk-0` 止于 uptime **73.5 s**（panic 前的最后一条被接受的 console 写）。

机制（`fs/pstore/zone.c` + `blk.c`）：

```c
writeop = is_on_panic() ? info->panic_write : info->write;   /* 我们已把 panic_write 指向 generic write */
...
static ssize_t psblk_generic_blk_write(...) {
	if (in_interrupt() || irqs_disabled())   /* ← panic 路径 IRQs 是关的 */
		return -EBUSY;                   /* ⇒ psz_zone_write 走 dirty，不落盘 */
	return kernel_write(psblk_file, buf, bytes, &pos);
}
```

正常上下文里也实测到同样的拒绝（`irqs_disabled=1` 的 console 写），所以这不是「panic 特有」，
而是 **best-effort 块设备写天生不适配 IRQs-off 上下文**。上游文档也写明 `best_effort` = `no dedicated panic_write`。

⇒ 要真正拿到 panic 现场，只有两条路（都不在本轮范围）：
1. **kdump / kexec-on-panic**：panic → kexec 进 dump 内核 → dump 内核把 vmcore/日志写盘（不依赖 panic 上下文写 UFS）。
   本机 kexec 已验证可用（`scripts/kexec-boot.sh`），缺 `crashkernel=` 预留 + dump 内核 + 用户态落盘。
2. 给 UFS 做一条真正的 `panic_write`（轮询完成、不依赖中断）——上游没有，属自研工程量级。

## §5 事故复盘：我自己造的 printk 自激启动死循环（`PITFALLS #928`）

- 我为了查 EBUSY 原因，在 `psblk_generic_blk_write()` 的拒绝分支加了一行 `pr_err(...)`。
  该函数跑在 **pstore console 前端**（`printk: legacy console [pstore_blk-1]`）的写路径里 ⇒ 这行 pr_err 自己又是 console 输出
  ⇒ 自激：serial 日志同一时刻 `[20.679]` 起成千上万条 `psblk write refused …` + `1 printk messages dropped`，
  USB gadget 每 ~20–30 s 断一次，sshd 起不来，**boot 循环**。
- 恢复：远程全不可达（22 端口从未打开），由用户长按断电 + **音量下+电源** 进 fastboot，我用
  `fastboot boot out/kernel-r99/boot-elden-pstoreblk.img`（已 revert 诊断行的 `gecf6cff7cb06`）救回，再 `flash-b` 写回 boot_b。
- 判据：**任何时候都不要在 pstore console 前端 / printk 路径里 printk**；要诊断就用一次性 ratelimited 且只在
  `oops_in_progress` 时打（或者干脆用「写到分区里的记录」当证据）。
- 现场 = `/var/log/elden-serial/ttyACM0.log`（本轮已涨到 ~4.3 GB，含完整风暴；同项目另一会话已据此写
  `reports/pstore-blk-console-storm-20261214.md`）。

## §6 结论 / 下一步

1. **② 的可观测面已经推进一大步**：跨复位的 pmsg（实测逐字读回）+ console（218 KiB/次）都已落地在 UFS 上，
   且不再依赖宿主在线（这正是 ③ 的「宿主关机窗口」缺口）。`pstoreblk` 8 MiB 分区是干净的专用落点。
2. **panic 仍未落地**：`best_effort` 写入在 IRQs-off 时被拒（§4）。下一步二选一：kdump（推荐，本机 kexec 已验证）
   或自研 UFS panic_write。在做出决定前，panic 证据链仍只有「宿主在线时的串口 relay」+「ABL logfs/PON」。
3. console 前端目前**保留**（实测每 boot ~220 KiB 增量，成本可接受；且它是跨复位 console 的唯一来源）。
   若将来发现 I/O 放大不可接受，`CONFIG_PSTORE_BLK_CONSOLE_SIZE=0` 可一键关掉（但会丢掉 §0 里那条绿）。
4. 分区与设备侧件都已可复现：`PLAN.md` §3 的 S0–S7 逐步命令 + `out/kernel-r99/{build,make-boot-img,gate}.sh` +
   `packaging/elden-userland` 的 render/verify。

## §7 复现 / 回滚速查

```bash
# 分区（S0 备份已在 backup/HA2EXB0E-16+512/gpt-20261214/）
python3 scripts/gpt-surgery-tb322fc.py resize-mid --main <主表> --backup <备表> --out-prefix /tmp/new-gpt --new-mib 8
# 出件 / 门
bash out/kernel-r99/build.sh && bash out/kernel-r99/make-boot-img.sh && bash out/kernel-r99/gate.sh
# 上机
scripts/flash-b.sh out/kernel-r99/boot-elden-pstoreblk.img --reboot
# 设备侧（packaging 真源 → 设备）
bash packaging/elden-userland/tools/render.py && bash packaging/elden-userland/tools/verify.sh --offline
# 回滚 GPT：dd 回 S0 的两份 bin（主 = seek 0 / 备 = seek backup_lba-4），或 EDL 写 sector 0
# 回滚内核：scripts/flash-b.sh out/kernel-r98/boot-elden-ramoops.img
```
