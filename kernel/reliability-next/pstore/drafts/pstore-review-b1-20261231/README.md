# B1-C · pstore/ram v2 评审与 v3 离线草稿（2026-12-31）

**16/16 项复核，2 封英文回稿，2 枚顺序补丁；3 个文件与原 v3 和日用树逐字节相同。1 个共因未解：纯 bootconfig 的 initrd 可漏检；该漏检已在 QEMU 复现，一行条件候选 `end < start` 可拦截（旧两枚补丁未改）。** 两枚均缺本人 DCO，不能直接外发。此处仅校核和等价拆分，不把旧树运行记录算作新基线验证。

- [回复 1/2](reply-v2-1-initrd.txt) → `sashiko-outbox-292224@kernel.org`（v2 1/2，5 项）；[回复 2/2](reply-v2-2-ramoops.txt) → `sashiko-outbox-292225@kernel.org`（v2 2/2，11 项）。直接回复评审而非原补丁；Subject、In-Reply-To、完整 References 和 4 段引文逐一核对[仓内原信归档](../../../../general/drafts/pstore-ram-initrd-overlap-v3-20261230/logs/02-mail-chain.txt)，引用只重排换行。
- [英文 v3 变更说明](v3-changes.txt)；按 [1/2 initrd](../../../../general/drafts/pstore-review-b1-20261231/0001-initrd-save-page-range.patch) → [2/2 ramoops](../../../../general/drafts/pstore-review-b1-20261231/0002-ramoops-refuse-overlap.patch) 应用。草稿无作者、签署、收件配置或实发入口。正文及检查由 AI 辅助，未代替作者复核或作责任声明。

## 基线及查重范围

[日用差异盘点](../../../../upstream/reports/vk216-downstream-review-20261231.md)中的独立 pstore 项。只读 `elden-75-window` 的指定对象，目标 `f69035c81d74357401522b7e4275fa6d7f482a85`，日用对照 `69c52fc0380212b626d5ee5d3fe4b1ee96a75790`，未用工作树 HEAD。对照 [v2 1/2](../../../../general/drafts/pstore-ram-initrd-overlap-v2-20261226/0001-init-initrd-add-initrd_phys_range.patch)、[v2 2/2](../../../../general/drafts/pstore-ram-initrd-overlap-v2-20261226/0002-pstore-ram-skip-zones-overlapping-the-initrd.patch)、[原 v3](../../../../general/drafts/pstore-ram-initrd-overlap-v3-20261230/0001-local-hardening-v3.patch)、[原处置表](../../reports/pstore-ram-initrd-overlap-v2-sashiko-triage-20261230.md)、本地同题草稿和[历史记录](../../../../upstream/versions/send-log.tsv)。v2 清单 4/4 相符。

目标的 `include/linux/initrd.h`、`init/initramfs.c`、`fs/pstore/ram.c` 与旧测试基线 `8e6c3adc3a61` 无差异；这三处未见该 helper 或等效的 probe 页检查。日用树已经包含同一实现，不应重复叠加。另核对启动、OF 和映射路径，未查网络、邮箱、其他维护者树或未合入系列；不能推出上游无人处理。

## 未解：先判空会漏掉原尾址（1/2 #3、2/2 #4）

`init/main.c:307–334` 允许 `raw_size == hdr - initrd_start`。若校验通过且只有 bootconfig，`data` 可以等于 `initrd_start`；原尾址保存在 `initrd_mem_end`，而 `initrd_end` 被裁至起点。[1/2 的首次判空](../../../../general/drafts/pstore-review-b1-20261231/0001-initrd-save-page-range.patch#L89) 在读取原尾址**之前**返回 false。早期 probe 和解包前主动保存都可能因此拿不到范围。普通 payload 加尾部的正例不覆盖此情形；这是静态推导，未证实运行表现。

若另行修订，应保留无起址的拒绝，先选完整尾址再检查非空，且不能把失效的 initrd 恢复成有效项。需对照纯 bootconfig、有 payload 的尾部、无 initrd 和无效地址，在早探测及清指针后的首次模块探测分别取证。这里不悄改旧候选的语义。

**2026-12-31 最终复核更新：** 已在独立 QEMU arm64 树对上述路径取得运行对照（[证据](../../../../upstream/reports/artifacts/vk216-p0-review-20261231/README.md)，`qemu-pstore/`）：旧条件 `!start || end <= start` 下，纯 bootconfig（36 B，无 cpio）让 `ramoops@0x50000000` 注册成功，早探测与清指针后的首次模块探测均漏检；仅把首次判空改成 `!start || end < start` 后，同场景拒绝并打印 overlap initrd pages，带 cpio 尾部、`retain_initrd`、非重叠、无 initrd 的对照保持预期。旧两枚补丁、旧字节等价件与日用树未改；该一行修订尚未另成新稿，真机/溢出边界仍未验证。

## 按原信摘要顺序复核（静态，编号各自从 1 起）

行号除注明外指目标基线；“拆后”指依次应用两枚后的文件。只说代码能推得的结果，不把风险描述当作已复现的故障。

| 1/2 | v2 问题与 v3 依据 |
|---|---|
| 1 保留 | `init/initramfs.c:587–603,767–776`：`retain_initrd` / 有条件的 `keepinitrd` 令 sysfs 持有缓冲区，仍清两指针。非 init 段缓存保留首次有效区间，并不额外保留内存。 |
| 2 异步清理 | 拆后 `init/initramfs.c:593–645,810,825–830,848–851`：查询或解包前先到者保存；同一 raw spinlock 保护缓存、恢复尾址及清零。不是 `READ_ONCE` 单独保证成对一致，也不在锁内解包或释放。 |
| 3 尾部 | `init/main.c:448–456,518–524` 两种配置都可裁尾。非空 payload 取较大尾址，`initrd_mem_end` 去掉 `__initdata`；纯尾部例外见上。 |
| 4 末址 | `__pa(end - 1)` 转最后一个有效字节，而非线性映射之外可能无效的排他上界。 |
| 5 页界 | `reserve_initrd_mem()` 以页预留。拆后起点向下，末字节按页尾闭合并限制在 `PHYS_ADDR_MAX`；`range_overlaps()` 比较闭区间。`CONFIG_BLK_DEV_INITRD=n` 有 false 桩。 |

| 2/2 | v2 问题与 v3 依据 |
|---|---|
| 1 晚探测 | `fs/pstore/ram.c:989` 是注册驱动，不保证同时 probe；`drivers/of/platform.c:490–498,566–572,604` 可在 `arch_initcall_sync` 创建设备。释放后页面可能另有主人，永久快照让晚 probe 仍避开旧页，不证明其他 RAM 可用。 |
| 2 no-map | `arch/arm64/mm/init.c:267–301` 先预留 initrd；`drivers/of/of_reserved_mem.c:90–105,139–146` 中部分交叠可使整段 `-EBUSY`。余区未必被保留。拆后 `ram.c:824–835` 在首个 zone 初始化前拒绝整块（`-ENODEV`）。代价是连不相交的 console、dmesg、pmsg、ftrace 都不能经该区域读写，哪怕仅空隙共页；不是清空旧日志，也不检查所有预留失败原因。 |
| 3 共页 | `fs/pstore/ram_core.c:422–423,455,514–518` 对有效 PFN 按页 vmap。两端均按整页比较，字节不相交也能拒绝。 |
| 4 尾部 | 同 1/2 #3。仅覆盖有 payload 的追加尾部，不声称所有 bootconfig 布局。 |
| 5 零记录大小 | `ramoops_init_przs()` 在大小或记录长度为 0 时清计数且不推进 `paddr`；不再执行 v2 手工跳过。 |
| 6 下溢及回绕 | 拆后 `ram.c:488–495,563,630,824–845`：先检非空及 `size - 1 <= PHYS_ADDR_MAX - base`，各区按剩余量逐项减，先确认起点不低于基址及大小可容纳再比偏移。非全路径溢出证明。 |
| 7 实占跨度 | `ram.c:485–582` 实际推进 `cnt * ALIGN_DOWN(mem_sz / cnt, 2)`，未必是原始 `dump_mem_sz`。取消跳区后保留原几何及正长度但记录数为零的报错。 |
| 8 可用区 | 拆后 `ram.c:851,875–879,928`：没有 dump 记录时清 `record_size`，用 `max_dump_cnt`、`max_ftrace_cnt` 和两个单区大小判断有无前端；成功注册后用 context 回报参数。 |
| 9 竞态 | 同 1/2 #2，查询与 teardown 串行化，未跑并发压力。 |
| 10 保留 | 同 1/2 #1，不能以全局指针清零推断 sysfs 缓冲区已释放。 |
| 11 排他末址 | 同 1/2 #4，未跑线性映射末端或 `DEBUG_VIRTUAL` 对照。 |

## 旧实测与本次检查分开

- [7.4 QEMU 对照](../../../../general/reports/artifacts/pstore-initrd-v3-qemu-20261230/summary.md)：root 节点重叠时无保护核注册后解包失败（旧摘要的 `registered=0` 与[串口原文摘录](checks.log#L109)不符，以原文为准），候选拒绝且到 `/init`；no-map 对照同时有整段 2 MiB 预留失败和拒绝，非重叠注册。没有跟踪剩余页的实际分配。`0x50104b00` 在字节尾 `0x50104a83` 之后但共尾页，候选拒绝。40 B 尾部只测 `CONFIG_BOOT_CONFIG=n`；`retain_initrd` 串口摘录显示拒绝早于解包，不是晚模块或 sysfs 内容验证。
- [vk214 三种 DT](../../reports/vk214-pstore-v3-20261230.md)（旧核 `38d060ca7752`）：禁用、重叠、非重叠均到 SSH；[重叠](../../../../general/reports/artifacts/vk214-ondevice-20261230/overlap-dtb/candidate-dmesg.txt)拒绝 `0xb3000000–0xb7ffffff`，[非重叠](../../../../general/reports/artifacts/vk214-ondevice-20261230/nonoverlap-dtb/candidate-dmesg.txt)注册 `4 MiB @ 0xc2000000`。显示、音频、桌面回归未解。真机保留、尾部、晚模块未证实；无完整 bootconfig 解析、头页单独对照、溢出或零记录专测证据。
- 本次仅离线，[检查输出和 SHA256](checks.log)。在自有临时目录用 `git archive` 导出明确对象和必要文件，两份干净目标分别对原 v3 和顺序拆件逐枚 `git apply --check --verbose`、`git apply --whitespace=error`，相对临时独立基线索引逐步 `git diff --check` 均无输出；`cmp` 三方 3/3 相同，合计 `+162/-13`。未编译、未上机、未部署，未更改共享索引。
- 目标 `scripts/checkpatch.pl --no-tree`：原裸 diff 0 错 0 警告；拆件各 rc=1，仅 `Missing Signed-off-by`。加 `--no-signoff` 分离代码检查时各 0 错 0 警告，不等于通过签署门。再加 `--strict` 分别有 1 条 CHECK（头文件 `extern`、续行对齐）；本轮保留原 v3 的字节一致性。[正文检查](../../../../upstream/scripts/msg-style-check.py) 对两枚及英文变更说明、`--reply` 对两封回复分别 rc=0。未访问邮箱，未外发或代签。实际投递前需处理上述边界、复核署名来源及披露，并经用户二次核对。
