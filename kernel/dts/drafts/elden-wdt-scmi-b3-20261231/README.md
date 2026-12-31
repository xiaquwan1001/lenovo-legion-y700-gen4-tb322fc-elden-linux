# elden / SM8750：APSS watchdog 与 CPU 带宽表（B3-G，2026-12-31）

**vk215 到候选 SSH：原件 0/1，仅禁用 APSS 3/3。后者每次 8 条首项 OPP 失败，共 24 条。** 这是同一块板上的两种观察，不是两项修复验证。复位原因和首个 OPP errno 未解。

- [APSS 英文正文](apss-wdt-reply.txt) → [Sasha Levin 将 SM8750 watchdog 标为 `reserved` 的原帖](https://lore.kernel.org/all/20261126150048.2221469-1-sashal@kernel.org/)。
- [CPU 英文正文](cpu-bw-reply.txt) → [SM8750 DDR bandwidth scaling v2 第 1 枚原帖](https://lore.kernel.org/all/20261209-sm8750-ddr-bw-scaling-v2-1-809197124146@gmail.com/)。
- [SCMI perf 本地诊断差分](local-scmi-perf-errno.patch)仅供隔离，不是修复，不随回复发送。两封均无邮件头、引文、署名或测试标签；未查邮箱、未发信。发送前须另核原帖、最新版本与收件人，按项目披露及用户二次核对门处理。

## 版本与查重边界

既有查重见[下游审查 P0 两行](../../../upstream/reports/vk216-downstream-review-20261231.md#L50-L51)。沿用其 Patchwork、线程及源码核查范围；此前 lore 全文查询受限。本次仅离线查项目报告、纳管摘录和固定 Git 快照，未重新检索线上版本。引入提交 `6554c11efd6d`、`d3fca61fa36d` 取自下列两份回归报告；本地窗口库不能解析这两个短号，核的是快照内容，不声称查遍历史或没有后续修订。

- [vk215](../../../build/reports/artifacts/daily-elden-20261230T044140Z/B01/identity.tsv) `e0b91505a034` 和[日用候选 vk216](../../../build/reports/artifacts/daily-elden-20261230T152154Z/B01/identity.tsv) `69c52fc03802` 都是 `8e6c3adc3a61` 加本地 pstore v3 等改动。两提交直接 `git diff --stat` 仅 elden 板 DTS +56 行（[系列](../../../build/reports/artifacts/daily-elden-20261230T152154Z/B01/series.tsv)第 25、26 枚），但 UTS、Image、模块包与 DTB 摘要均不同；生产核读回是 `g0c176e8fd5eb`。
- 诊断目标固定为[窗口快照](../../../build/reports/vk216-window-75-20261231.md) `f69035c81d74357401522b7e4275fa6d7f482a85`，不是工作树 HEAD 或实测内核。[纯上游 / 移植 DT](../../../build/reports/artifacts/window-75-f69035c/dt.tsv) 的启用 APSS 为 1/0、CPU OPP 和 ICC 均为 8/0、perf 均为 8；纯上游还缺启用的 UFS、DWC3 等，不能整包替换作单变量对照。三个快照的 `perf.c` 字节相同；`8e6c` 到窗口的 `drivers/interconnect/qcom/icc-rpmh.c` 有变化（`qcom_icc_set()` 开始返回 voter commit 结果），不能外推 ICC 行为相同，也不是 vk215/216 间的变化。

## 分母复核

### APSS：SSH 可达不等于候选启动

按[原件事件](../../../build/reports/artifacts/vk215-nowdt-ondevice-20261230/d01-failed-first-boot-events.tsv)只计一次完成的 `021-ram`。约 50 s 后 SSH 返回 0，但[身份](../../../build/reports/artifacts/vk215-nowdt-ondevice-20261230/d01-failed-first-boot-identity.txt)是生产核、boot_id `7d5f87f6…`，门报 65，候选为 **0/1**。不把恢复阶段再计一轮。

[完整镜像对照](../../../build/reports/artifacts/vk215-regressions-20261230/image-comparison.txt)：`c0ed1c0d…` → `6f544c07…`，Image.gz `412c36cb…`、ramdisk `3282ae6c…`、header 相同，仅[将 DTB 节点设为 disabled](../../../build/reports/artifacts/vk215-nowdt-ondevice-20261230/watchdog-fix.txt)，不是重新构建。[逐轮表](../../../build/reports/artifacts/vk215-regressions-20261230/rounds.tsv)只取 `attempt1/attempt2/last`，核同一完整镜像 SHA，去掉 observed boot_id 连字符后和[按启动统计的 journal](../../../build/reports/artifacts/vk215-regressions-20261230/journal.tsv)一对一连接。`679aaa12… / 307cd366… / 9112e615…` 均为 `ge0b91505a034`，故 **3/3**；生产哈希匹配 3/3，`safe_end` 2/3，quick 0/3。

另五行是诊断 initrd，不计 SSH。只比 `947bc7f0…` 与 `bff8f52e…`（相同 Image.gz、`7c3d77f3…` ramdisk 和 header），**删节点**后日志 0 → 71,063 B，含[运行 /init 的记录](../../../build/reports/artifacts/vk215-regressions-20261230/cpufreq-excerpts.txt)。0 B 不能定位到 `/init` 之前。`disabled`、删节点都不是 `reserved`。见[启动分析](../../../build/reports/vk215-apss-wdt-boot-20261230.md)：窗口 `sm8750.dtsi:6211` 默认可用，内建 qcom-wdt 可匹配 KPSS 并读状态；无本板异常栈或复位来源，不能推断 MTP 的 external abort、寄存器归属或 watchdog bite。Gunyah UID 识别也不等于节点已保留。

### CPU：每次八条，不是 24 次启动

上述三个匹配行每行有一次两域初始化。按 `opp0_384M` 和 `opp0_1017.6M` 两列求和：CPU0–5 为 3×6，CPU6–7 为 3×2，**18 + 6 = 24**。这是添加失败的目标频率，不是实际运行频率。未重复加计[末轮摘录](../../../build/reports/artifacts/vk215-nowdt-ondevice-20261230/candidate-dmesg-excerpt.txt)或删节点诊断日志。生产对照一行两列均 0，[另次读回](../../../build/reports/artifacts/vk215-regressions-20261230/production.txt)为两簇 SCMI。复算依据是已归档计数，不是重抓三份原始 journal。

每轮 SCMI 和 cpufreq-dt 注册各一次 `-19`，后一路另有 8 条 `clk` `-2`。按[变频分析](../../../build/reports/vk215-cpufreq-regression-20261230.md)及窗口源码，`scmi-cpufreq.c:253` 仅在可用 OPP 数 ≤0 时请求添加；`perf.c:894` 首次失败即清动态项并返回，原警告不带 ret。`cpufreq.c:3055` 无 policy 时返回 `-ENODEV`，不是首项 errno。`opp/of.c:476` 经 `dev_err_probe()` 报路径错误，defer 可只打 debug；`Unable_to_get_path` 为 0 既不排除也不证明 `-517`。不能判定重复 OPP 或以屏蔽通用驱动代替修复。

[vk216 D01](../../../build/reports/artifacts/daily-elden-20261230T152154Z/D01/result.md) 仅一次候选 `d35119e2…`：APSS disabled，撤 CPU OPP/ICC，[两次采样](../../../build/reports/artifacts/daily-elden-20261230T152154Z/D01/dmesg.tsv) `opp_cpufreq=0`，[策略](../../../build/reports/artifacts/daily-elden-20261230T152154Z/D01/round-1/candidate/health.txt)为 scmi 0–5 / 6–7。蓝牙单元失败，健康 rc=72、恢复 0，整套 0/3，后两轮未上机。不是三次阴性，也没有实频或带宽投票证据。

## 两组独立对照（未上机）

每组内部固定同一 Image、配置、整套匹配模块、ramdisk、cmdline、header、其余 DT 和启动路径；先核摘要与反解差异，过成品门及 QEMU 全链对照。virt 不模拟本板 APSS/SCMI/ICC，需上机。每臂目标三轮独立 RAM 启动，按身份和恢复门逐轮记录；异常即停，不为凑数重试。保留 UTS、boot_id、实载 DT、候选与回生产的时间线和哈希。

1. **只变 APSS**：固定 CPU 回退，两臂都去掉板级 `disabled` 覆盖；一臂用 Sasha 原件 `reserved`，另一臂为未改默认节点。先核原件与最终 DT，绝不把板级覆盖叠在原件上。已知风险的默认臂须先具备独立早期取证和恢复条件，否则缺对照。采 probe 前后串口、异常 PC/ESR/FAR、固件复位原因、`/init` 和 SSH 身份；不盲读 MMIO。禁用不提供该硬件保护。
2. **只变 CPU 带宽描述**：两臂固定同一板级 APSS disabled，不引入 reserved；共用带本地诊断差分的内核。保留 vs 撤下八核 `operating-points-v2`、`interconnects` 和两张共享表，保留 SCMI perf 域。只隔离整组描述，不分摊到某一属性。两臂同开 `dyndbg="func __dev_probe_failed +p"`，按时序记录 CPU、域、OPP 索引、Hz、首个 ret、ICC path 编号、provider 就绪与重试、两驱动注册。对比空闲、相同负载和唤醒后的 policy 掩码、实际频率、温控及 CPU→LLCC→DDR 的请求与实际带宽读数；缺读数就标未证实。撤表丢失新增投票，不是长期方案。

## 离线检查

仅取目标 `drivers/firmware/arm/scmi/perf.c` 和目标 `scripts/` 下的 `checkpatch.pl`、`type_macros.checkpatch`、`spelling.txt`、`const_structs.checkpatch` 到独立临时目录。差分只给现有 `dev_warn` 追加十进制 ret，清理和返回路径不变。重新解出目标原文件核无差异，再依次 `git apply --check`、`git apply`、`git diff --check` 均 rc=0，1 文件 +2/−2。`scripts/checkpatch.pl --no-tree --strict --no-signoff` 为 0 errors / 0 warnings / 0 checks。未署名，未过签字门，未编译、未部署。

[正文门](../../../upstream/scripts/msg-style-check.py)对诊断说明与两封 `--reply` 均 rc=0。无头回复在临时副本前加一个空行作头部边界，避免漏检第一段；各 11 行正文、0 行引文，最长 66 / 70 列。风格检查不代替原帖核对或投递授权。
