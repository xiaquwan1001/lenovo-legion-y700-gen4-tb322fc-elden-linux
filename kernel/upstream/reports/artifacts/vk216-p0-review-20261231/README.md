# vk216 P0 最终复核证据（2026-12-31 UTC）

本轮只在 `/tmp/elden-p0.cWEOBT` 独立临时树操作，未碰设备、日用树、他人工作树或发信账本。目标为 `f69035c81d74357401522b7e4275fa6d7f482a85`；对照 linux-next `7fb701e686ca2395cb196a473617499557d0e56c`（20261229，14 个比对文件与目标逐字节相同）。以下脚本是 QEMU 取证记录，含临时路径，不是可复用的产品脚本。

## 1. 目标 arm64 编译对照

在独立临时树 `linux/`（初始文件由目标对象 `git archive` 提取，只读对象库未改）用项目入口 `kernel/build/scripts/build-kernel.sh` 的 arm64 配置编译 11 个受影响 C 对象与 `sm8750-lenovo-elden.dtb`：

- 基线：`build-baseline.txt`，11 个 `.o` 和 DTB 均产出，无 error/warning。
- 叠稿：依次 `git apply --check` + `git apply --whitespace=error` 应用 3 枚 Iris 本地依赖、Q6APM 两枚、Q6APM src_port、MC、AW99706、DPU、DSC、SCMI perf 诊断差分（仅本地诊断）、pstore 两枚，合计 14 个 patch 文件（`patch-stack.diff`，15 文件 +301/-88；`build-patch-stack.txt`）。重编同一批对象均成功，无 error/warning。
- 11 个目标文件的 `readelf -h` 均为 `Machine: AArch64`。
- 未链接完整内核、未启动该内核、未上机；不代表全回归或修复有效。

## 2. QEMU：pstore 纯 bootconfig 漏检

目标 + 草稿 pstore 两枚补丁的 `virt` QEMU arm64 树；旧 = 草稿原条件 `!start || end <= start`，新 = 仅该条件改成 `!start || end < start`（其余不变），见 `qemu-guard.diff` 以外的临时树改动与报告说明。DTB 注入 `ramoops@0x50000000/0x50001000/0x52000000`（末者不重叠），载荷分空 cpio + bootconfig、4096 B cpio + bootconfig、无 initrd；保留/不保留 initrd 与早期/晚模块探测（`late-*` = 新条件，`prelate-*` = 旧条件）分别取证。

| 场景日志前缀 | 旧条件 | 新条件 |
|---|---|---|
| `*-only` 纯 bootconfig（无 cpio，36 B） | **注册** `ramoops@0x50000000`（漏检） | **拒绝** overlap initrd pages `0x50000000-0x50000fff` |
| `*-tail` / `*-tail-keep` 4096 B cpio + 尾部 | 拒绝 | 拒绝 |
| `*-away` 不重叠 | 注册 `@0x52000000` | 注册 `@0x52000000` |
| `*-none` 无 initrd | 注册 `@0x50000000` | 注册 `@0x50000000` |
| `late-only` 晚模块探测（清指针后） | 仍拒绝（保存发生在解包前） | 拒绝 |
| `prelate-only` 晚模块探测（旧条件） | **注册**（漏检） | — |

`*-only-keep` 的 `sysfs retained=0` 与 `*-tail-keep` 的 `retained=4096` 一并记录。结论：草稿 0001 在纯 bootconfig 路径确实漏掉原尾址，QEMU 已复现旧条件漏检、新条件拦截；旧两枚补丁未改，日用/实发件未动。

## 3. QEMU：DPU 初始化错误与 MC 拆链

`virt` 树加 `qemu-guard.diff`（QEMU-only 故障注入与进程内测试，不进上游草稿）：

- DPU（`control-none.txt`）：`p0_fault=1/2/3` 抛出名字失败、初态失败时，基线忽略返回值后进入 `dpu_kms_hw_init()`，`pm_calls=1`，返回 PM 注入的 `-EAGAIN` (rc=-11)；对象链表 `empty=1` 不能掩盖初始化失败。
- DPU（`check-none.txt`，加 DPU 草稿）：`fault=1/2` 返回 `-ENOMEM` (rc=-12)，`pm_calls=0`，`empty=1`；`fault=3`（后续 PM 失败）`rc=-11, pm_calls=1, empty=1`。证明草稿把错误码传回且未多取 PM 引用。
- MC（`control-none.txt`）：`P0 MC orders=24 mismatch=19 steps=96 accounting_errors=0`。
- MC（`check-none.txt`，加 MC 草稿）：`P0 MC orders=24 mismatch=0 steps=96 accounting_errors=0`。
- 均为 QEMU 内核内真实 C 路径，不是 KUnit/硬件验证；MC 的 O(VE)、并发建链未验证；DPU 真机绑定/错误注入未验证。

## 4. 上游查重与模型复跑

`upstream-check-20261231.tsv` 记录 10 项对应的 Patchwork ID、状态、链接与裁决。Patchwork 查询为 2026-10-01 起 linux-arm-msm / linux-media / linux-fbdev / dri-devel / linux-mm 等项目；lore 全文接口本轮受 403/限流限制，仅用 Patchwork 与公开代码树。模型复跑：

- `python3 -B kernel/audio/drafts/q6apm-src-port-b3-20261231/route-check.py` → `6/6 APM cases; PRM, graph and AMDB namespace checks passed`
- `python3 -B kernel/camera/drafts/mc-ancillary-b2-20261231/check-orders.py` → `incoming sweep=False: stale in 19/24 orders; True: 0/24; links-only...`
- `python3 -B kernel/display/drafts/dsc-width-b3-20261231/rounding.py` → `10 examples; 9696 synthetic cases; 2186 changed`

## 5. 边界

未发上游邮件、未代签、未部署、未上机、未改日用系列或排期。所有草稿仍为无作者/无 DCO 的离线件；Iris 仍不能独立启用，pstore 仍待把验证过的条件并入修订稿，其余见主报告下一步。
