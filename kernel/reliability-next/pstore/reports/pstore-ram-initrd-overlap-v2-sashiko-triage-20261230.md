# pstore/ram initrd overlap v2：Sashiko 归属核实与 5+11 项逐条处置

日期：2026-12-30（CST）  状态：**本地候选已修订，完整 Image 构建、QEMU 对照及 vk214 真机零写盘 3 发通过；未写 `boot_b`、未外发、未改历史投出件；候选硬件功能回归未解**

## 1. 数字结论

- **2/2 封 Sashiko 回信均明确属于本人的 v2 系列**，不是 mm/filemap 线程：INBOX `17639` 对应 1/2，`17641` 对应 2/2；合计 **5 + 11 = 16** 条。
- 归属链已由邮件头和实际发件日志双重核对：发件人均为 `Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>`，发件系列 Message-ID 前缀为 `<20261230010704.522760-...>`；Sashiko `In-Reply-To` 精确指向 `...-2-...` 和 `...-3-...`。
- 旧 v2 投出件 SHA256 **未改变，4/4 OK**。
- 在独立 worktree `/tmp/pstore-initrd-v3-work` 形成了本地候选：不再逐个跳过 ramoops zone，而是发现 ramoops 总页范围与 initrd 相交时拒绝整块 ramoops；initrd 物理范围改为启动期快照、永久可查询、覆盖 bootconfig 尾部和边界页。
- 候选 `git apply --check`、`git diff --check`、`checkpatch.pl --no-tree` 均通过；`build-kernel.sh Image` 完整构建通过（候选 Image sha256 `81a2e22d...`），QEMU 正负对照、reserved-memory/no-map、bootconfig 尾部、边界页、retain_initrd 与 UEFI/GRUB full-chain 4/4 均通过。**仍是主机 QEMU 证据，不能写“已修复”，未上机。**

证据文件：

- 本地候选：[0001-local-hardening-v3.patch](../../../general/drafts/pstore-ram-initrd-overlap-v3-20261230/0001-local-hardening-v3.patch)
- 构建：[01-object-build.log](../../../general/drafts/pstore-ram-initrd-overlap-v3-20261230/logs/01-object-build.log)
- Sashiko 链：[02-mail-chain.txt](../../../general/drafts/pstore-ram-initrd-overlap-v3-20261230/logs/02-mail-chain.txt)
- v2 SHA：[03-v2-sha256.log](../../../general/drafts/pstore-ram-initrd-overlap-v3-20261230/logs/03-v2-sha256.log)
- checkpatch：[00-checkpatch.log](../../../general/drafts/pstore-ram-initrd-overlap-v3-20261230/logs/00-checkpatch.log)
- 完整构建日志：[04-image-build.log](../../../general/drafts/pstore-ram-initrd-overlap-v3-20261230/logs/04-image-build.log)
- QEMU 证据与逐发结果：[QEMU 摘要](../../../general/reports/artifacts/pstore-initrd-v3-qemu-20261230/summary.md)；脚本：[qemu-ab.sh](../../../general/scripts/pstore-ram-initrd-v3/qemu-ab.sh)

## 2. 邮件归属

### 1/2：INBOX 17639

- From: `sashiko-bot@kernel.org`
- Subject: `Re: [PATCH v2 1/2] init: initrd: add initrd_phys_range()`
- Message-ID: `<sashiko-outbox-292224@kernel.org>`
- In-Reply-To: `<20261230010704.522760-2-xiaqinghuan@mail.ustc.edu.cn>`
- References: cover `...-1-...` + 1/2 `...-2-...`
- 正文列出 5 条：retained initrd、teardown race、bootconfig tail、`__pa()` exclusive end、page alignment。

### 2/2：INBOX 17641

- From: `sashiko-bot@kernel.org`
- Subject: `Re: [PATCH v2 2/2] pstore/ram: skip zones overlapping the initrd`
- Message-ID: `<sashiko-outbox-292225@kernel.org>`
- In-Reply-To: `<20261230010704.522760-3-xiaqinghuan@mail.ustc.edu.cn>`
- References: cover `...-1-...` + 2/2 `...-3-...`
- 正文完整列出 11 条：4 High（transient post-rootfs、unreserved buddy RAM、shared boundary pages、bootconfig tail）+ 7 Medium（record_size=0、dump_mem_sz underflow/wrap、unaligned span、record_size/max_dump_cnt、race、retained initrd、exclusive end）。

实际发件证据：[v2 发件日志](../../../../device/reports/artifacts/send-gate/logs/pstore-ram-initrd-overlap-v2-20261226-sent-20261230T010704Z.txt)；[台账第 102 行](../../../upstream/versions/send-log.tsv#L102)。发件 1/2 的 In-Reply-To 也在发件日志中精确指向 cover。

之前混入的 `[PATCH v2 0/3] mm/filemap...` 是 Qiliang Yuan 的另一封线程，不能据此推断邮箱投递串线；本次两封 Sashiko 回信没有该主题的 Message-ID、作者或 References。

## 3. 逐项处理

### 1/2 的 5 项

| # | Sashiko 意见 | 判定与代码依据 | 本地候选处理 |
|---|---|---|---|
| 1 | retain/keepinitrd 时 `initrd_phys_range()` 错误返回 false | **有效**。基线 `init/initramfs.c:769-776` 保留 initrd 到 sysfs 后仍清 `initrd_start/end`。 | 引入非 `__initdata` 的缓存 `initrd_range`；首次成功快照后永久返回 true，故 retained initrd 仍被保护。 |
| 2 | teardown 与读取无同步 | **有效**。基线 `do_populate_rootfs()` 异步执行并清指针，原 helper 两次读取。 | `READ_ONCE()` 取一致快照；raw spinlock 保护缓存初始化和 teardown 指针清零。`do_populate_rootfs()` 进入时先保存完整范围。 |
| 3 | 忽略 `initrd_mem_end` 的 bootconfig 尾部 | **有效**。基线 `init/main.c:get_boot_config_from_initrd()` 将完整尾部存入 `initrd_mem_end` 并截短 `initrd_end`。 | helper 读取 `initrd_mem_end` 并取更大的 end；`initrd_mem_end` 不再是 `__initdata`。 |
| 4 | 对 exclusive `initrd_end` 直接 `__pa()` | **有效**。边界处 end 可能不再是合法线性映射地址。 | 使用 `__pa(end - 1)`，得到 inclusive 物理尾地址。 |
| 5 | byte bounds 漏掉共享 head/tail 页 | **有效**。`reserve_initrd_mem()` 和部分架构的 `free_initrd_mem()` 以页为单位。 | 物理范围按 `round_down(start, PAGE_SIZE)` 和向外扩展 end，输出整页闭区间；end 扩展溢出时饱和到 `PHYS_ADDR_MAX`。 |

### 2/2 的 11 项

| # | Sashiko 意见 | 判定与代码依据 | 本地候选处理 |
|---|---|---|---|
| 6 | transient check 让 post-rootfs probe 改写 buddy RAM | **有效**。基线 helper 在 teardown 后因指针清零返回 false；`persistent_ram_vmap()` 会映射并写页。 | initrd 范围是 immutable boot-time snapshot，释放后仍返回 true；候选对整块 ramoops 做 overlap refusal，late module 也不会注册。 |
| 7 | no-map 节点部分重叠时剩余页可能已进 buddy | **有效**。`early_init_dt_reserve_memory()` 对整个 node 失败，v2 只跳重叠 zone 可能使用其余页。 | 不再保留“跳单 zone”策略；ramoops 总页范围一旦与 initrd 相交，整块 `ramoops_probe()` 返回 `-ENODEV`。 |
| 8 | 共享 `PAGE_SIZE` 边界页漏检 | **有效**。`persistent_ram_vmap()` 按整页建立映射。 | ramoops 总范围和 initrd 范围都按页向外闭合后用 `range_overlaps()`。 |
| 9 | `initrd_mem_end` bootconfig tail | **有效，和 #3 同一根因**。 | 同 #3：helper 快照使用 `max(initrd_end, initrd_mem_end)`；在 `do_populate_rootfs()` teardown 前建立永久快照。 |
| 10 | `record_size == 0` 时 v2 仍推进 paddr | **有效**。基线 `ramoops_init_przs()` 在 `record_size == 0` 时不推进 paddr；v2 的 `paddr += dump_mem_sz` 会改变后续 zone 地址。 | 取消逐 zone skip/推进；整块 refusal 直接避免地址重排。 |
| 11 | `dump_mem_sz` 下溢、区间回绕 | **有效**。基线 `size_t` 连减以及 `start + size - 1` 可回绕。 | probe 先用单调减法检查 console/ftrace/pmsg 不超过总 size；`ramoops_range_in_context()` 用差值比较而非地址加法；总物理区间也检查 `PHYS_ADDR_MAX` 边界。 |
| 12 | raw `dump_mem_sz` 不等于 `ramoops_init_przs()` 实际 span | **有效**。实际是 `count * ALIGN_DOWN(mem_sz/count, 2)`，v2 raw advance 会偏移后续区。 | 整块 refusal 不再推进被跳过的 dmesg span，也不改变 console/pmsg/ftrace 的既有几何。 |
| 13 | 应检查 `max_dump_cnt` 而非 `record_size` | **有效**。`dump_mem_sz == 0` 时 count 可为 0 而 record_size 仍非零。 | dmesg init 后若 `max_dump_cnt == 0` 清 `cxt->record_size`；最终“无 usable zones”检查使用 `max_dump_cnt`、single-zone sizes 和 `max_ftrace_cnt`。 |
| 14 | `initrd_start/end` data race | **有效，和 #2 同一根因**。 | 同 #2：READ_ONCE + lock + teardown 受保护，且永久缓存避免清零后的 false negative。 |
| 15 | retained initrd | **有效，和 #1 同一根因**。 | 同 #1：永久缓存不依赖清零后的全局指针。 |
| 16 | exclusive end `__pa()` | **有效，和 #4 同一根因**。 | 同 #4：只转换 `end - 1`。 |

## 4. 本地候选的关键设计变化

v2 的“逐个 zone 跳过并继续注册”无法安全处理 no-map 整体 reserve 失败、页粒度映射以及 dmesg 实际 span 不等于 raw `dump_mem_sz` 三类问题。候选采用更保守且几何稳定的规则：

1. `initrd_phys_range()` 返回启动期间保存的、页对齐的物理 footprint；initrd 释放后仍返回该范围。
2. `ramoops_probe()` 在初始化任何 PRZ 前检查整个 ramoops region；有任何页重叠就整块拒绝。
3. 对 ramoops 内部的地址/size 关系做无回绕检查，并把 `max_dump_cnt` 作为 dmesg 是否有效的事实字段。
4. 保留有效 zone 时不改变正常启动的 paddr 布局；不再执行 v2 的人工 `paddr += dump_mem_sz`。

## 5. 已运行验证与边界

已运行：

```text
python3 kernel/upstream/scripts/mailctl.py show 17639/17641 + email parser  -> 头部、References、完整正文已核对
cd kernel/general/drafts/pstore-ram-initrd-overlap-v2-20261226
sha256sum -c SHA256SUMS                                      -> 4/4 OK
baseline git apply --check 0001-local-hardening-v3.patch     -> PASS
git diff --check                                             -> PASS
scripts/checkpatch.pl --no-tree                              -> 0 errors, 0 warnings
KDIR=/tmp/pstore-initrd-v3-work JOBS=4 BUILD_SLOT_OWNER=pstore-initrd-v3 \
  kernel/build/scripts/build-kernel.sh Image                  -> RC=0，symbol guard PASS，Image 生成
KDIR=/tmp/pstore-initrd-v3-base JOBS=8 BUILD_SLOT_OWNER=pstore-initrd-v3-base \
  kernel/build/scripts/build-kernel.sh Image                  -> RC=0，对照 Image 生成
```

v3 QEMU 结果（见 [QEMU 摘要](../../../general/reports/artifacts/pstore-initrd-v3-qemu-20261230/summary.md)）：

- **重叠正对照（root 与 /reserved-memory + no-map 两种 DTB）**：候选输出 `refusing ramoops ... overlaps initrd pages`，`registered=0`、`Run /init=2`、`unpack-failed=0`、`panic/oops=0`；基线同 DTB 为 `unpack-failed=30`、`panic/oops=90`（expect-fail PASS）。
- **非重叠对照**：ramoops@0x4fc00000（reserved-memory no-map）在候选正常注册（`registered=1`），initrd 完整解包并到 `/init`。
- **共享边界页**：ramoops 起点 `0x50104b00` 晚于 initrd byte end `0x50104a83`，但与 initrd 共页；候选按页扩展后拒绝 `0x50104000-0x50304fff`，`Run /init=2`。
- **bootconfig 尾部**：页对齐 initrd 追加 40 字节 bootconfig 后，候选报告 initrd pages 到 `0x50105fff` 并拒绝位于 `0x50105000` 的 ramoops；基线接受该区域（`registered=2`）。当前配置 `CONFIG_BOOT_CONFIG=n`，但 `setup_boot_config()` 仍走 `get_boot_config_from_initrd()` 设置 `initrd_mem_end` 并 trim；`CONFIG_BOOT_CONFIG=y` 的完整解析路径未单独构建验证。
- **retain_initrd**：cmdline 加 `retain_initrd` 后仍拒绝重叠 ramoops 且正常到 `/init`；保留 initrd 后由可加载模块在 rootfs 后首次调用 `initrd_phys_range()` 的路径未单独上机验证，仅源码静态依据。
- **full-chain smoke**：`device/scripts/qemu-full-chain-smoke.sh --keep 候选Image device/out/initramfs-slim.cpio.gz` 4/4 PASS（Linux version、EFI v2、Run /init、ramfb fbcon）。

既有 v2 QEMU A/B 只证明 v2 守卫版的原始因果链，见 [vk213 报告](vk213-pstore-guard-20261226.md)（原记录另列的 `device/reports/artifacts/qemu-pstore-ab-v2-20261226/run.log` 不在本次迁移基线中）；**没有把它冒充 v3 验证**。

尚未完成：

- 未新增 KUnit/自测覆盖 overflow 与 retained 的 rootfs 后首次调用路径；
- 未上真机；
- 未生成可外发的 v3 邮件，也未发送、未代签。

后续 vk214 真机验证（2026-12-30）：已用 `fastboot boot` 零写盘在 HA2EXB0E 跑生产 DTB / ramoops 重叠 DTB / 非重叠 DTB 三发；重叠发输出 `refusing ramoops 0xb3000000-0xb7ffffff: it overlaps initrd pages 0xb4264000-0xb7ffefff` 且 `Unpacking initramfs...` → `Run /init` → SSH，非重叠发正常 `ramoops: using 0x400000@0xc2000000`，三发均自动重启回生产 vk212 且 `boot_b` sha 未变。详见 [vk214 报告](vk214-pstore-v3-20261230.md)。该候选基于 pristine 上游 7.4.0，缺少 vk212 本地硬件补丁栈，真机 renderD128/音频/phosh 回归未绿，不能当日常核；真机 retain/bootconfig 尾部/晚 probe 与 overflow KUnit 仍未证实，未外发、未代签。
