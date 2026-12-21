# 平板夜间硬复位根因：ADSP remote heap 标 reusable 被 THP 清零触碰 → synchronous external abort（2026-12-16）

> 来源 = 平板侧 agent 会话（`/home/xuqianhui1001/.pi/agent/sessions/--home-xuqianhui1001--/2026-12-15T16-01-20-681Z_7986f268-d3d3-4bb2-b57c-4793b49507ee.jsonl`，
> 12-16 00:12 / 00:35 两轮输出，原文摘录 `out/abrupt-reset-thp-20261216/tablet-session-7986f268.txt`）。
> 主机侧本轮**只读复核 + 现场取证归档 + 准备修复件**（未刷机、未重启、未改设备配置）。
> 对象机：`root@192.168.7.1`（elden / TB322FC），在役内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06 #6`
> （= vk211，构建于 2026-12-14 14:01；boot `a5a6e974-6e39-4209-90b8-76e2b1ea8955`，btime 2026-12-15 23:58:24 CST）。
> 现场原始件：`out/abrupt-reset-thp-20261216/raw/`、设备态 `00-device-state.txt`。

## §0 一页结论

1. **两次深夜复位 = 内核 panic + kdump 落盘**，不是「APSS 零痕迹的固件/PS_HOLD 硬复位」。此前 `reports/reboot-investigation-20261215*.md` 写的
   「kdump 已装载但 `/var/crash` 无新件 / APSS 无 panic」是**漏读**：kdump 文件在盘上，但时间戳停在 **1970-01-29/30**（crash kernel 时钟未同步），
   按时间排序会排到最后，前几轮只看了旧件。
   - `/var/crash/dmesg-kdump-19700129T003925Z.txt`（296 750 B，sha `ea5b44c6…`）：uptime **20010.470265 s** ↔ 12-15 00:10:49 那次 boot（18:37:22 起 20 007 s）
   - `/var/crash/dmesg-kdump-19700130T002647Z.txt`（301 707 B，sha `07258ede…`）：uptime **5745.135671 s** ↔ 12-15 23:58:14 那次 boot（22:22 起）
   - vmcore 也在：`vmcore-kdump-19700129T003925Z`（41 311 806 B，sha `582b3b30…`）、`vmcore-kdump-19700130T002647Z`（59 944 740 B，sha `b02c9c1e…`）。
   - 两次 `panic=15` ⇒ 自动重启，外观与「硬复位」相同；且这两次发生在 kdump 部署（12-14 17:xx）之后，所以 12-15 前两次（E1–E3 族）无 kdump 件属时间窗问题，不代表不同机制。

2. **两次崩溃完全同栈**（机读原文见 `raw/*.txt`，见 §2）：
   ```
   Internal error: synchronous external abort: 0000000096000010 [#1]  SMP
   CPU: … UID: 1001 PID: … Comm: libuv-worker / C1 CompilerThre  Kdump: loaded Tainted: G M
   pc : __pi_memset_generic+0x16c/0x188
   lr : folio_zero_user+0x158/0x180
   Call trace: __pi_memset_generic ← folio_zero_user ← vma_alloc_anon_folio_pmd
               ← do_huge_pmd_anonymous_page ← __handle_mm_fault ← handle_mm_fault ← do_page_fault
   ```
   - 两个受害进程都是 **node/pi-agent 线程**（UID 1001）：12-15 00:10 = `C1 CompilerThre`（V8 JIT），23:58 = `libuv-worker`（node libuv）。
   - 崩点都在**给新分配的 2 MiB 匿名 THP 做首次清零**（`dc zva`，`x8` = 目标页首）。

3. **fault 物理地址落在 DT reserved-memory `adsp-rpc-remote-heap` 的 12 MiB 池里**
   - dmesg 第 11 行实测：`OF: reserved mem: 0x00000000f2c00000..0x00000000f37fffff (12288 KiB) map reusable adsp-rpc-remote-heap`
   - 崩溃 1：`x8 = ffff000073404000` → 物理 = `(0x73404000 + PHYS_OFFSET=0x80000000)` = **0xf3404000**（THP 基址 0xf3400000）
   - 崩溃 2：`x8 = ffff000073603000` → 物理 **0xf3603000**（THP 基址 0xf3600000）
   - 两个 2 MiB 页都在 `[0xf2c00000, 0xf3800000)` 内；`x2` 长度（`0x1fbfc0` / `0x1fcfc0`）与清零剩余量一致。

4. **根因 = 上游已修 bug：DT 把该池标成 `shared-dma-pool; reusable;`**
   - upstream 提交 **`730aae8cf388064ea5ff8df5293019f53a7422dc`**（Jianping Li，2026-11-07 进 torvalds）：
     `arm64: dts: qcom: sm8750: Make the ADSP remote heap no-map`（1 行：`reusable;` → `no-map;`）。
     Commit message 原文即写明：reusable 会让 HLOS 分配到已交给 DSP 的页，访问时触发同步外部中止（synchronous external abort）。
   - fastrpc 把整块区域 assign 给 LPASS/ADSP VM 后，HLOS 对该段页的访问权限已被撤销；但 `reusable` 让 CMA 页仍可被 page allocator 当 movable 页分配。
   - 夜间 pi agent 并发大内存分配 → 内存碎片化 → order-9 THP 回退到 CMA → 命中 ADSP heap → 第一次 CPU 访问 `dc zva` 即 external abort。
     **不是 pi/node 代码 bug，受害线程只是落在 pi 的 V8/libuv worker 上**；白天碎片形态/负载不同所以少。
   - 在机 DT 现态（`00-device-state.txt`）：`adsp-rpc-remote-heap/reusable` 存在、size = 0xc00000（12 MiB）；在役内核 `sm8750.dtsi:560-566` 仍是 `reusable;`
     （`~/elden-cache/wt/lts-74` 分支 `lts-74` @ `06781135f`；vk211 树提交 `ecf6cff7c` 同）。

5. **本仓早有线索但未落地**：`reports/kernel-delta-r96-20261213.md` §4 已列出该提交（3-way `rc=0, conflicts=0`），判定为「等（在飞/永久本地）」，
   没有 cherry-pick；`out/kernel-r96/up-next-20261211/arch/arm64/boot/dts/qcom/sm8750.dtsi:559-565` 的 next-20261211 快照已是 `no-map;`。

6. **临时缓解（平板侧已做，不持久）**：当前 boot 运行时 `echo never > /sys/kernel/mm/transparent_hugepage/enabled`
   （实测 `always madvise [never]`），仅降低 THP fallback 概率、不修根因，重启回 `always`。
   根治 = 打上 `730aae8cf388`（`reusable;` → `no-map;`）新出 DTB/boot.img 上机。

7. **另一种独立失败模式（勿混；用户裁定不追，仅记录）**：12-15 22:21 那次没有 kdump 件，日志先有 239 条 `qcom-prm/gprsvc CMD timeout`，随后 `msm_dpu: hangcheck detected gpu lockup` / recovery，
   显示 GPU 先卡约 10 min 后复位；与 ADSP heap/THP 这两次无关。**2026-12-16 用户裁定**：可能和当时做的 phoc 插件工作有关，目前无复现条件，不追；除非将来再自然复现，否则不另案。

## §1 两次复位与 kdump 件对账

| 项 | 12-15 00:10 那次 | 12-15 23:58 那次 |
|---|---|---|
| boot（死去） | `a4874506…`（18:37:22 → 00:10:49，20 007 s） | `ca67c9a0…`（22:22 → 23:58:09/14） |
| kdump dmesg | `dmesg-kdump-19700129T003925Z.txt`（296 750 B；sha `ea5b44c6…`） | `dmesg-kdump-19700130T002647Z.txt`（301 707 B；sha `07258ede…`） |
| dmesg 内 uptime | 20010.470265 s | 5745.135671 s |
| vmcore | 41 311 806 B；sha `582b3b30…` | 59 944 740 B；sha `b02c9c1e…` |
| crash meta | `dmesg_rc=0`、`vmcore_rc=135`（`Bus error` 在二次 `-c -d 31` 重试，前段 dmesg 已落盘）、`free_mb=25869` | 同形态、`free_mb=25794` |
| 受害线程 | `Comm: C1 CompilerThre`（V8 JIT），CPU 2，PID 474271 | `Comm: libuv-worker`，CPU 0，PID 119417 |
| 崩点 VA（x8） | `ffff000073404000` → PA `0xf3404000` | `ffff000073603000` → PA `0xf3603000` |
| 清零长度 x2 | `0x001fbfc0` | `0x001fcfc0` |

> `vmcoreinfo` 侧 `CRASHTIME`（12-15 00:10 = `1797264652` = 00:10:52；23:58 = `1797350294` = 23:58:14）与上述 boot 首尾吻合（平板会话读数）。
> 原始 `dmesg-kdump-*.txt` 与 `.dumpkernel-dmesg-*.txt` 已回传主机：`out/abrupt-reset-thp-20261216/raw/`（sha 见上；vmcore 100 MB 不复制，保留设备路径+sha）。

## §2 崩溃现场（两份 pdump 原文共同段）

```
[ 5745.135671] [ T119417] Internal error: synchronous external abort: 0000000096000010 [#1]  SMP
[ 5745.135683] [ T119417] Modules linked in: … pstore_blk … fastrpc …
[ 5745.135721] [ T119417] CPU: 0 UID: 1001 PID: 119417 Comm: libuv-worker Kdump: loaded Tainted: G   M  7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06 #6 PREEMPT
[ 5745.135724] [ T119417] Tainted: [M]=MACHINE_CHECK
[ 5745.135730] [ T119417] pc : __pi_memset_generic+0x16c/0x188
[ 5745.135736] [ T119417] lr : folio_zero_user+0x158/0x180
[ 5745.135762] [ T119417] x8 : ffff000073603000 x7 : 0000000000000000 …
[ 5745.135768] [ T119417] x2 : 00000000001fcfc0 x1 : 0000000000000000 x0 : ffff000073603000
[ 5745.135771] [ T119417] Call trace:
[ 5745.135773] [ T119417]  __pi_memset_generic+0x16c/0x188 (P)
[ 5745.135776] [ T119417]  vma_alloc_anon_folio_pmd+0x98/0x2a0
[ 5745.135779] [ T119417]  do_huge_pmd_anonymous_page+0xb4/0x5b8
[ 5745.135781] [ T119417]  __handle_mm_fault+0x708/0x19c0
[ 5745.135784] [ T119417]  handle_mm_fault+0x90/0x2c0
[ 5745.135787] [ T119417]  do_page_fault+0x184/0x7c0
```

同一段在 `dmesg-kdump-19700129T003925Z.txt` 以 `[20010.470265]`、`Comm: C1 CompilerThre`、`x8 : ffff000073404000`、`x2 : 00000000001fbfc0` 逐字重现
（`pc`/`lr`/调用栈/异常码完全相同）。线性映射换算：`PA = (VA − PAGE_OFFSET 0xffff000000000000) + PHYS_OFFSET 0x80000000`。

## §3 根因链（DT → fastrpc → CMA → THP）

1. `arch/arm64/boot/dts/qcom/sm8750.dtsi`：`adsp-rpc-remote-heap` 标 `compatible = "shared-dma-pool"; … reusable;`（应 `no-map;`）。
2. `qcom,fastrpc`（adsp 节点，`memory-region = <&adsp_rpc_remote_heap_mem>`）把整块 12 MiB assign 给 ADSP/LPASS VM；HLOS 页表/权限对该段撤销。
3. 但 `reusable` 语义允许 CMA 回收并把该池页交回 page allocator 作 movable 页。
4. 夜间 pi agent 多路会话并发分配大块匿名内存 → 高 order 分配（order-9 = 2 MiB THP）在碎片化后 fallback 到 CMA → 拿到该 12 MiB 里的页。
5. `do_huge_pmd_anonymous_page` → `vma_alloc_anon_folio_pmd` → `folio_zero_user` → `memset` 首条 `dc zva` 访问无权限页 → `synchronous external abort` → panic → `panic=15` 自动重启。
6. 上游修复 `730aae8cf388` 把 `reusable;` 改 `no-map;`，使该池完全不进内核线性映射/CMA 分配面（仍由 fastrpc remap 给 DSP 用）。

- 提交原文链接：`https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/commit/?id=730aae8cf388`
- `Fixes: 0bcf9ca23a873 ("arm64: dts: qcom: sm8750: add memory node for adsp fastrpc")`；作者 Jianping Li；Reviewer Konrad Dybcio / Ekansh Gupta。
- 同系列另有 sm8250 等平台报告（同机制），主线已合入。

## §4 与旧报告冲突的订正

| 旧说法（`reports/reboot-investigation-20261215*.md` 等） | 订正（本轮实测） |
|---|---|
| 12-15 00:10 那次「kdump 已装载但 `/var/crash` 无新 dump」 | kdump 件存在（`dmesg-kdump-19700129T003925Z.*` + vmcore），只是 mtime = 1970 被排序漏看 |
| 「APSS 无 panic/oops、无痕迹硬复位」 | 两次都有 kdump dmesg + vmcore，panic 点与栈完全相同 |
| 「触发者候选全反对/无区分力，只能怀疑固件/PS_HOLD」 | 对 E1–E3 族（kdump 部署前）仍无法回溯；但 12-15 两次已钉到内核 THP/CMA bug，且 `panic=15` 解释了外观 |
| 拆除 fstrim / 宿主电源 / agent 活动等假设 | 这些对「能抓到的两次」都不再需要：直接原因是外部中止，与宿主电源/USB 无关 |

> 12-13 夜 E1/E2/E3 的 ABL `PM: Reset by PSHOLD` + `Hard Reset` 与 `panic=15` 自动重启同形（计划重启也产同样标记），**不矛盾**：
> panic 后 `reboot -f` 由固件硬复位，ABL 仍写 PSHOLD。`powerlog` 无 `CLEAN-STOP` 只证「非用户态干净关机」，不能排除内核 panic。

## §5 主机侧修复（本轮已出件，待上机）

1. **补丁**：worktree `out/kernel-r102/wt`（detach 自 `ecf6cff7cb06`，主树 `~/elden-cache/wt/lts-74` 未动），
   提交 `0c176e8fd5eb6304e975854607310126b944803b`（1 文件 1 行：`arch/arm64/boot/dts/qcom/sm8750.dtsi` `reusable;` → `no-map;`，
   `Fixes:` + lkml link + `(cherry picked from commit 730aae8cf388…)`）；
   补丁 = `patches/local/adsp-heap-nomap-20261216/0001-arm64-dts-qcom-sm8750-make-the-ADSP-remote-heap-no-map.patch`（38 行）。
2. **出件**：`out/kernel-r102/build.sh`（`kbuild O=out/kernel-r102/obj Image.gz dtbs modules`）
   - 构建 rc=0 / errors=0 / warnings=0；config delta 0 行；UTS = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`
   - `out/kernel-r102/boot-elden-adsp-heap-nomap.img` = **86 257 664 B**，O_DIRECT sha256 **`1718a8fe202389c42ed19ecc3f5e8bb9663610b33d1379980cdba519c697d1f4`**
   - Image.gz sha `fe91baff…c48c09`；dtb sha `0a4452ac…fff53d`（153 467 B）；cmdline 与 vk211 相同（`crashkernel=640M`）
   - 模块 bundle：`out/kernel-r102/bundle/modules-7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb.tar.gz`（**1520** 个 `.ko*`，与 vk211 同数；UTS 变了，上机前必须整套部署）
3. **门**（`out/kernel-r102/gate.sh`，rc=0）：
   - G1 新 DTB：`adsp-rpc-remote-heap` 有 `no-map`、无 `reusable` — PASS
   - G1b 阴性对照（从 vk211 boot.img 抽出的 `out/kernel-r102/old-vk211.dtb`）：仍 `reusable`、无 `no-map` — PASS
   - G1c 解编 DTB 逐行 diff：仅 `reusable;` → `no-map;`（±各 1 行）— PASS
   - G2 manifest commit/UTS/kernel_sha/dtb_sha/image_sha/cmdline 全一致 — PASS；G3 `assert-kernel-sane` + `build-kernel.sh --selftest` — PASS（总 PASS=6 FAIL=0 SKIP=0）
   - 附：`dtbs_check`（sm8750-lenovo-elden.dtb）rc=0，仅有与本改动无关的既有 `tn@109ab000 (qcom,coresight-tnoc)` schema 告警 1 条、`Warning (` = 0。
4. **上机验收（已完成，见 §8；2026-12-16 vk212）**：先备份 boot_b，部署整套新 UTS 模块（设备无法跑 depmod 时改为主机预生成 modules.dep 整目录部署，见 §8），
   再 `flash-b`（或先 `fastboot boot` 零写盘试）；判据 =
   - `/proc/device-tree/reserved-memory/adsp-rpc-remote-heap/no-map` 存在、`reusable` 不存在；
   - `fastrpc` / `elden-sensorspd` / 传感器采样正常（ADSP 仍能用该池）；
   - `systemctl --failed`=0、droidloom ready、相机/音频/GPU 冒烟；
   - 跨夜观察：THP 可保持 `always`，夜间 pi agent 并发工作不复发。
   - 回滚 = vk211 `out/boot-elden-vk211.img`（sha `fd5f724f…7fc12db7`）+ 旧 UTS 模块仍在设备 `/lib/modules/…gecf6cff7cb06`（新 UTS 是独立目录，互不覆盖）。
5. **临时缓解（保留）**：上机前若继续用当前 vk211 内核，重启后需重新 `echo never > /sys/kernel/mm/transparent_hugepage/enabled`
   （当前 boot 已是 `[never]`；建议直接尽快上机修复内核）。

## §6 复现 / 回查命令

```sh
# 1) 设备态（只读）
ssh root@192.168.7.1 'uname -r; cat /sys/kernel/mm/transparent_hugepage/enabled; \
  ls -la /var/crash/; \
  grep -a -m1 "OF: reserved mem:.*adsp-rpc-remote-heap" /var/crash/dmesg-kdump-19700130T002647Z.txt; \
  grep -a -m1 -A20 "Internal error" /var/crash/dmesg-kdump-19700130T002647Z.txt'

# 2) 主机取证原件
ls -la out/abrupt-reset-thp-20261216/raw/
sha256sum out/abrupt-reset-thp-20261216/raw/dmesg-kdump-*.txt

# 3) 上游提交（如需原文）
curl -sL 'https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/patch/?id=730aae8cf388' | head -60

# 4) 本地树现状（应见 reusable = 待修）
grep -n -A8 'adsp_rpc_remote_heap_mem:' ~/elden-cache/wt/lts-74/arch/arm64/boot/dts/qcom/sm8750.dtsi
```

## §7 指针

- 平板会话原文：`out/abrupt-reset-thp-20261216/tablet-session-7986f268.txt`（设备侧路径见文首）
- 现场归档：`out/abrupt-reset-thp-20261216/raw/`、`out/abrupt-reset-thp-20261216/00-device-state.txt`
- 旧报告：`reports/reboot-investigation-20261214.md`、`-20261215.md`、`-b.md`、`-hub-20261215.md`、`reports/reboot-r108-correlation-20261215.md`
- 上游 delta 线索：`reports/kernel-delta-r96-20261213.md` §4（`730aae8cf388`，1/1，rc=0）
- 任务：`TASKS/next/T134.md`（观测链）、`TASKS/next/T137.md`（本根因修复，已上机 vk212）

## §8 上机结果与部署期间新增样本（2026-12-16）

### 8.1 部署中再次命中同一根因（强证据）

- 12-16 12:44:04，在旧 vk211 内核上部署新 UTS 模块并运行设备侧 `depmod -a <UTS>` 时再次 panic：
  `/var/crash/dmesg-kdump-19700130T131237Z.txt`（704 873 B，sha `35516a98…4028d9`，已归档 `out/abrupt-reset-thp-20261216/raw/`）。
- 现场：`uptime 45940.655 s`、`Comm: depmod`（UID 0）、`Internal error: synchronous external abort: 0000000096000010`；
  `pc: __pi_memset_generic+0x16c`，`lr: get_page_from_freelist+0x1cfc`，栈 `__alloc_frozen_pages_noprof ← alloc_pages_mpol ← vma_alloc_folio_noprof ← vma_alloc_zeroed_movable_folio ← __handle_mm_fault`；
  `x8 = ffff000073400000` → PA **`0xf3400000`**（同样在 adsp heap `[0xf2c00000,0xf3800000)` 内），`x2=0xfc0`（单页清零）。
- 关键点：**当时运行时 THP = `[never]` 仍是 `always madvise [never]`（旧 boot 上设的）** ⇒ 即使关 THP，普通 order-0 movable 页分配（匿名页故障）也可能从标 `reusable` 的 ADSP heap 拿到页并崩。
  ⇒ THP=never 仅是降概率，不是修复；根因仍是 `reusable` → `no-map`。
- 该次复位导致 `/lib/modules/<新 UTS>` 的 `mv`/`depmod` 事务未落盘（ext4 回滚到旧目录），设备回到旧内核重启。
  ⇒ 后续部署改为：**主机侧 `depmod -b modstage -a <UTS>` 预生成 modules.dep，整目录 tar 推设备、解包 + sync + 原子 mv + sync，设备侧不跑 depmod**（避免在旧内核上触发高内存活动）；上机后不再需要任何 THP 临时设置。

### 8.2 上机读数（vk212 = `out/boot-elden-vk212.img`）

- 写盘：先备份 boot_b 到 `out/kernel-r102/rollback/boot_b-pre-r102-20261216.img`（100 663 296 B，sha `ef62f790…c59d03e6` = vk211 签名件）；
  `scripts/flash-b.sh out/kernel-r102/boot-elden-adsp-heap-nomap.img --reboot` 写 boot_b，签名件 sha **`d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`**，读回 sha 一致（96 MiB）。
- 启动：`uname -r = 7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（boot_id `a095cd8a-5b95-49b6-b708-af2a266e7a36`，uptime 正常增长）。
- DT / dmesg：
  - `/proc/device-tree/reserved-memory/adsp-rpc-remote-heap/` = `no-map`（有）、无 `reusable`；
  - `OF: reserved mem: 0x00000000f2c00000..0x00000000f37fffff (12288 KiB) nomap non-reusable adsp-rpc-remote-heap`；
  - `qcom,fastrpc 6800000.remoteproc:glink-edge.fastrpcglink-apps-dsp.-1.-1: assigned reserved memory node adsp-rpc-remote-heap`（ADSP 仍可用该池）；
- 功能：`/dev/fastrpc-adsp` 在、`elden-sensorspd.service` active、`systemctl --failed`=0、`modules` 1520、
  `phoc=1 / phosh=1 / phosh-osk-stevia=1`、`droidloomd` active + `/dev/binderfs`、音频卡 `sm8750 - Lenovo-Y700-Gen4`、`/dev/dri/renderD128`、`/dev/video*` 19 个、THP=`[always]`、`tainted=0`；
  `scripts/device-regression.sh --quick` = **8 PASS / 0 FAIL / 2 SKIP**（windows/lock-state 正常 SKIP；截图 82 019 B、topbar 像素、a11y 203 节点、Speaker Sink 均在）。
- 回滚件：`out/boot-elden-vk211.img`（sha `fd5f724f…7fc12db7`，签名件 `ef62f790…` 已有备份）；旧 UTS 模块仍在设备 `/lib/modules/…gecf6cff7cb06`，新 UTS 为独立目录。
- 后续观察：跨夜（或至少下一个夜间 agent 工作窗）若不再出现 new kdump / 复位即验收闭合；THP 保持默认 `always`。

### 8.3 主机侧门/预检读数（本轮）

- QEMU full-chain（新 `out/kernel-r102/Image` + `out/initramfs-slim.cpio.gz`）：J1–J4 **4/4 PASS**（13 s）。
- 离线 gate：`out/kernel-r102/gate.sh` PASS=6 FAIL=0 SKIP=0（G1 新 DTB / G1b vk211 DTB 阴性 / G1c 解编 diff 仅 ±1 行 / G2 manifest sha+UTS / G3 内核身份+selftest）。
- `dtbs_check` rc=0（仅既有 `tn@109ab000 (qcom,coresight-tnoc)` schema 告警）。

### 8.4 跨夜复核（2026-12-17 09:01 CST，只读）

- **设备现态**：`uname -r` = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212）；`boot_id` = `c9325821-6552-4f76-9c3f-8cac0b171469`；
  `uptime -s` = `2026-12-16 20:53:46`（跨夜运行 ~12.1 h，uptime 43 643 s）。
- **重启归属（不是复发）**：`journalctl -b -1` 尾为 `Finished systemd-reboot.service - System Reboot.` → `Shutting down.`
  （2026-12-16 20:50:57 CST，`elden-powerlog` clean-shutdown marker 已落），`journalctl` 无 panic/oops；`/sys/fs/pstore` 空。
  （当日还发生过 18:07 与 20:50 两次干净 reboot，分别有 r116 报告与 ath12k 报告记录；均非硬复位。）
- **无新故障**：`/var/crash` 最新 kdump 仍是既有 `19700130T131237Z`（12-16 12:44，vk212 前的旧内核样本），无新 `dmesg-kdump-*`/`vmcore-*`；
  `dmesg | grep -c "synchronous external abort"` = **0**；`/proc/sys/kernel/tainted` = **0**；`systemctl --failed` = **0**。
- **缓解已生效**：DT `adsp-rpc-remote-heap/no-map` = 有、`reusable` = 无；`/dev/fastrpc-adsp` 在；`elden-sensorspd` = active；`droidloomd` = active；
  `phoc=1 / phosh=1`；THP = `[always] madvise never`。
- **结论**：vk212（`reusable`→`no-map`）跨夜无 `synchronous external abort`/panic/硬复位，THP 保持 `[always]`，T137 **验收闭合**。
