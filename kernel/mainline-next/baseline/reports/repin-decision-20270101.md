# Elden 新基线：先重现窗口，再逐项撤件（2027-01-01）

**26 = 1 整撤 + 2 替换 + 23 原样重放；六组复核新增整撤 0。** 固定 `f69035c81d74` 为可复核的上游对照，不把移植树当主线，也不据此切日用。按[最终树差异](../../../upstream/reports/vk216-downstream-review-20261231.md)，原来 133 文件、+14,395/−595，窗口 131 文件、+14,359/−591：新增行仅少 36（0.25%），净增从 13,800 到 13,768。相机、DTS、无线占原新增行 66.6%，拆分收益可能大，但不适合捆成一次换核试验。

本次按[路线 C.4](../../../upstream/reports/elden-kernel-roadmap-20261231.md)离线核仓内文本与输入摘要。以下试迁、编译、QEMU、板测数字均为所链原件的历史证据；本次没有重建内核、追远端或外发，新组合未上机、未部署。

## 固定谁，比较谁

| 角色 | Linux commit（非本资料仓的提交） | 用法和边界 |
|---|---|---|
| 原上游 A | `8e6c3adc3a617e5bc13163945af4cbece30ee0f3` | [H00](../../../build/reports/artifacts/daily-elden-20261230T152154Z/H00/source.tsv) 的 PARENT。加清单外 pstore v3 才是 BASE `38d060ca77529cafec597c5858bb937b4a774b27`，从 BASE 起不要再贴 v3。 |
| 日用对照 D | `69c52fc0380212b626d5ee5d3fe4b1ee96a75790` | [vk216 身份](../../../build/reports/artifacts/daily-elden-20261230T152154Z/B01/identity.tsv)，BASE + [26 枚](../../../build/reports/artifacts/daily-elden-20261230T152154Z/B01/series.tsv)，tree `69e5f40251b022c0060cef410361104953c17bb1`；不是生产核。 |
| 7.5 合并窗口 T | `f69035c81d74357401522b7e4275fa6d7f482a85` | [2026-12-31 00:22–00:39 UTC 查证](../../../build/reports/vk216-window-75-20261231.md)时最新正式标签 v7.4，尚无 `v7.5*`，T 仍生成 `7.4.0`。A→T 前进 3,271 提交。v7.4 反例 `87b69755cfd30f028f8f8822a7f1ea88036f7d88` 在 #2 停止。 |
| 窗口产物 W | `9766fd32f9030364d00c436628d95874263870c5` | [T + v3 + 23 原件 + 2 替换件](../../../build/reports/artifacts/window-75-f69035c/host.txt)，tree `4f8a1addca9ea51435575daea93e4567894b89ed`。当时 1,530 模块、[QEMU 10 组](../../../build/reports/artifacts/window-75-f69035c/qemu.tsv)含撤 v3 的预期失败；不证明 ABL 或 SM8750 外设可用。 |

[维护树对照](../../../upstream/reports/vk216-align-20261231.md)：linux-next 20261229 `7fb701e686ca2395cb196a473617499557d0e56c` 与 T 在上述 133 路径中有 5 处不同；qcom/for-next `fe13a9e3e62e03e2d6daa2754c77a6377b1b12da` 的 `sm8750*.dts*` 与 T 相同，但快照更早。两者仅供查重，不是候选标签。**下个目标 N 的标签、SHA 和维护树现态未证实**。有新目标时记录来源、时间、标签解引用后的完整 commit、tree、各子系统维护分支尖端和系列版本；逐处比最终代码、DT 与撤销记录，不按祖先关系或邮件状态推断覆盖。在 N 上重新计算 `A→D` 与 `A→N` 的交叉路径，按 `N→新移植树` 统计剩余维护量；若 N 不再包含 A，先重建共同基点与双方差异，不能沿用本表的交叉集。

## 先准备哪些系列

这是证据准备顺序，不是发信队列。先处理启动与不可逆后果，再做能单独判定的替换，最后换拓扑。以[反向对齐及试贴](../../../upstream/reports/vk216-align-20261231.md)和[六组后续修正](../../../upstream/reports/vk216-p12-20261231.md)更新早期优先级；[原 diff 摘要](../../../upstream/reports/artifacts/vk216-align-20261231/manifest.tsv)与[四树矩阵](../../../upstream/reports/artifacts/vk216-align-20261231/matrix.tsv)用于定位同题和冲突，不宣称查全。

1. **先保启动和恢复。** #25 跟 `reserved` 原线程，只回报解除覆盖后的对照；#26 按已合入 CPU 带宽表的回归取证，先分清探测与投票，不投稿板级删表。清单外 pstore 先修订 v3 评审材料。#11、#13/#17/#18 先在下游证明限流和关断读回，不能把下游特有的重放、预算代码当作主线故障。#24 先核供电、UFS 和 GPU 冷却边界。
2. **先复用，不重复投。** 若还维护 D，依次单验 [GCC `a884b889eed9`、CAMCC `c37408bf3c84`](../../../upstream/reports/artifacts/vk216-align-20261231/picks.txt)：两口挂盘真挂起后查 xHCI/SMMU、回设备模式及 NCM；双摄循环出帧后查 RPMh `-110` 和 MMNOC 投票释放。T 已有，N 有则跳过，不能整文件覆盖 #1。供电/UFS 原系列只补缺的 PMIH0108 两路输入，待供电件引入 PON 和 GPIO 后单验三键。AW99706 在 v2 原线程核 errno，GT9764 优先复用现成驱动。
3. **独立通用修复优先于整包。** [P0 反例](../../../upstream/reports/vk216-p0-20261231.md)中 [DPU 初始化失败](../../../display/drafts/dpu-global-state-b2-20261231/README.md)可单独验证；其次补 [MC 拆链](../../../camera/drafts/mc-ancillary-b2-20261231/README.md)、[Q6APM 图回滚](../../../audio/drafts/q6apm-errors-b1-20261231/README.md)及服务号。先在 N 原实现重现，再给最小修改和合法路径不退化对照。readiness 已有 RFC，不捆绑；DSC 行宽要有带 padding 的真实模式。触控、振动先补行为，面板、双复位、MDP、lane 分开试。
4. **最后拆结构性系列。** 双口先约定抢占、静默、失败读回再换图；无线按 PMU → PCIe → Peach → BT 分验；CAMSS 等独立 PHY 拆分可用后逐路迁，传感器分别取证。Iris 解码和暖启分两条。板专用重启、PON 取证、热曲线及无独立复现的启动映射先留本地，有通用消费者或可复现差异再重评。

## 26 枚逐件决定

编号只取 D 的 B01，目标默认 **T**，保留行为以 **D/W** 为对照。表中版本或 PW 编号是另外要比较的方案，不是 W 已含的代码。**整撤、替换**指本窗口的构树动作；23 枚原样重放再按下一步分为**保留 13**（暂不换实现）与**待证 10**（有指定的局部替代对照，仍保留原件）。这是本表分工，不是另一次试迁。最右列是未来需补的反例或恢复读回，不是本次实测；遇到缺证或退化即保留对应差异。

| # | 分组 | 目标与实际差异、保留理由 | 判别反例与恢复读回 |
|---|---|---|---|
| 1 | 保留 | [时钟](../../../upstream/reports/artifacts/vk216-p12-20261231/p1-b/README.md)：MDP 15057435 只改初始化停车，不能替孤儿时钟认领、`HW_CTRL_SKIP_DIS`、PCIe 唤醒。 | 禁用再启不是首次注册；对照交接频率、欠载、失败后时钟投票释放及唤醒后 PCIe 链路。 |
| 2 | 保留 | [MDSS/DPU 绑定](../../../display/patches/daily-elden-20261230T044140Z/H01/0002-mdss-bindings.patch)允许 SM8750 将 SID 放在子节点；MDSS v9 双复位不解决归属。 | 两端都填或都缺须拒；反解真实 owner，核接管、恢复后映射及 SMMU fault。 |
| 3 | 待证 | [面板 v3、MDSS v9、lane v3](../../../upstream/reports/artifacts/vk216-p12-20261231/p1-b/README.md)：首选 120 而非 165 Hz，发起读口不等于广播主口；lane 值不代替时序。 | 固定 manager 单换面板，验读写、首亮、双半屏、切档及失败回滚；双 reset 必须驱动与 DT 成对。DPU 注入 `-ENOMEM` 后查 PM 未进、解绑重绑；DSC 本屏新旧均 254 pclk/口，不能证明收益。 |
| 4 | 待证 | [nvt-ts v5](../../../upstream/reports/artifacts/vk216-p12-20261231/p1-b/README.md)接受 `panel` 却无跟屏重传；整叠 W 第 2 枚冲突。 | 单驱动持开灭亮，注入下载失败，查重试后 IRQ、十指释放、越界坐标与压力，另验系统恢复。 |
| 5 | 待证 | [AW86937 v5](../../../upstream/reports/artifacts/vk216-p12-20261231/p1-b/README.md)：本地注册验外置 RAM，非零 FF 却走连续模式；v5 为内置正弦。 | 坏 RAM 与正常播放分验，双侧单独/并发强度、停止、关闭、解绑和唤醒后复播。 |
| 6 | 保留 | [Q6APM DAI 与声卡](../../../build/reports/artifacts/daily-elden-20261230T044140Z/H03/decisions.tsv)：四 SID、重复 Speaker 路由；上游 AW88461 不覆盖它们，不原样重投 widgets。 | 五 SID 仍应拒，核两路路由、静音、关闭重开与恢复后的实际输出。 |
| 7 | 保留 | [Q6APM](../../../upstream/reports/vk216-align-20261231.md)：RFC 14875459 不等于发送时按 `gdev->svc.id` 路由；SPF 直发会绕过覆写。 | 默认 1 与本板 3 分验真实回包；注入开图失败、并发最后关闭再重开，核 IDR、锁和残留回包。 |
| 8 | 待证 | [WCN7861](../../../upstream/reports/artifacts/vk216-p12-20261231/p2-e/README.md)：MTP 已有板级挂点；BT v6 双固件示例 3.2 Mbaud 在本地分支被拒，需 8 Mbaud。7850 不代动态 PDC、110e 或 Peach。 | 固定固件与重试，区分冷启首探和重绑；核轨压、PCIe 枚举、Wi-Fi/BT 并发、单边 rfkill、配对与挂起重连。OS 必须控电未证实。 |
| 9 | 替换 | [窗口 USB 件](../../../usb/patches/window-75-f69035c/0009-dual-role-ucsi.patch)保留 T 的异步角色通知、eUSB2 和本地停机、UCSI；不是 [HS mux v19](../../../upstream/reports/artifacts/vk216-p12-20261231/p1-a/README.md)。 | 双 HOST 短先长后再拔短，目标口 W `1→0→0`，v19 `1→1→0`。独立控制链核同角色换口、旧口 halt、GPIO/角色实际值、失败隔离和休眠拔插恢复；返回 0 不证明静默。 |
| 10 | 保留 | [PTN3222](../../../upstream/reports/artifacts/vk216-p12-20261231/p1-a/README.md)：C1 序列写共享 repeater，T 无此初始化，换口不重写。 | 两边分别比无覆盖与等效初始化，查枚举、误码、写失败复位断供、再启恢复。 |
| 11 | 替换 | [窗口电池件](../../../power/patches/window-75-f69035c/0011-sm8750-battmgr.patch)沿用 T 通用 setter，另留 SM8750 源型、应答、方向与容量处理；`POWER_NOW` v3 不覆盖限流。 | [主机桩](../../../reliability-next/charge-limit/reports/icl-replay-decision-20261231.md)：500 mA 成功后断服，100 被拒，D/W 恢复重发 500，T 不重发。逐连接记意图、换源、超时/迟到 ACK 与 GET；缓存不是电流。 |
| 12 | 保留 | [SMMU](../../../build/reports/artifacts/daily-elden-20261230T044140Z/H05/decisions.tsv)：空闲 SMR 测宽与固件活动映射导入是两件事；缺纯主线独立复现。 | 测宽不得破坏启动流；分查 mask 还原、CB/SID、帧缓冲接管与恢复后 DMA/fault，不靠删属性消诊断。 |
| 13 | 保留 | [闪光灯预算](../../../upstream/reports/artifacts/vk216-p12-20261231/p2-f/README.md)：四路仅 OTST bit5 且无更低限制的模型，T 1000、D/W 200 mA；非实测。 | 三入口核单位、方向、内阻、降额和 LMH；开写与回滚双失败后须读通道清零、只退一次预算并证实熄灯。 |
| 14 | 待证 | [AW99706 v2 3/6](../../display-input/reports/aw99706-probe-decision-20261231.md)先使能、失败拉低，但吞读 ID 负 errno；未替 [GCC/PHY 绑定](../../../display/patches/daily-elden-20261230T044140Z/H05/0006-backlight-and-clock-phy-bindings.patch)。 | 冷启首读、已亮交接与延时分验；失败读 HWEN、errno 及重探亮度。即使通过也只拆背光。 |
| 15 | 整撤 | [CTCU OF 与 TPDA AMBA](../../../general/patches/daily-elden-20261230T044140Z/H05/0007-coresight-aliases.patch)两个表导出 T 均有，反贴成立；不是 #24 traceNoC。 | N 若只剩一处不能跳过；核两条 alias、实际总线匹配和模块自动加载、重绑。未据此从日用撤件。 |
| 16 | 保留 | [PSCI](../../../power/patches/daily-elden-20261230T044140Z/H05/0008-elden-psci-bootloader.patch)：Elden 专用 `bootloader` RESET2 参数，不推广到其他机器。 | 普通重启、固件拒绝回落与目标模式分验，核回生产槽、启动身份及复位原因。 |
| 17 | 保留 | [NTC 绑定](../../../upstream/reports/artifacts/vk216-p12-20261231/p2-f/README.md)约束成对 IIO 输入，不等于 #13 预算或 #18 执行。 | 缺对、错通道作反例；核 DT 实际 provider、量纲、重绑后同一通道可读。 |
| 18 | 保留 | [关断保护](../../../reliability-next/flash/reports/flash-stop-decision-20261231.md)：与 thermal 共用传感链，不能互证温标；首次开写与回滚双错可能无重试。 | 有独立断电和测光的台架核断短路、实温、降温复归、总线恢复与卸载；`enabled=false` 不证明物理关断。 |
| 19 | 待证 | [GT9764 v3](../../../upstream/reports/artifacts/vk216-p12-20261231/p2-d/README.md)以 GT9769 回退匹配 `dw9768`，普通写即返，日用则等待 7 ms。近名驱动 ID 不符，保留 GC08A8、S5KJNS。 | 单驱动比远近首帧/稳定帧、停车、断电后 ≥100 ms 再上电与恢复；两摄各核 ID、模式和连续出帧，只拆镜头。 |
| 20 | 保留 | [MC ancillary 拆链](../../../upstream/reports/vk216-p0-20261231.md)：sink 无反链，QEMU 注入 24 种顺序残留 19→0，非真实释放后访问证明。 | 镜头、灯和主设备逆序卸载重绑，读拓扑、计数、并发锁与大图耗时；普通 data/interface 链不能误删。 |
| 21 | 待证 | [CAMSS v8](../../../upstream/reports/artifacts/vk216-p12-20261231/p2-d/README.md)独立 PHY 非 W 直连；在 T 顺贴系列第 5 枚冲突，单取第 6 枚也冲突。 | 旧 `0–3` 在新接收端被拒，仅 CAMSS 端改 `1–4`；验双向端点、notifier、两路 RAW、切换、恢复后复流。 |
| 22 | 待证 | [Iris Dmitry v2 第 17 枚](../../../upstream/reports/artifacts/vk216-p12-20261231/p2-d/README.md)先比 DRC_LAST；11/12 有 Gen1 前提，不能与 W 的 Neil 回移混叠。 | 未 stopped 时 W 可能误报 EOS；实跑 seek、变分辨率零 EOS、真实 drain 仅一次、色彩往返和异常重开。 |
| 23 | 保留 | [PON 缓存](../../../build/reports/artifacts/daily-elden-20261230T044140Z/H07/decisions.tsv)限本板指定子型，读清原因不是实时键值。 | 防重复消费及无关板误读；核首错、重复读缓存一致、最后解绑清理及下次启动原因。 |
| 24 | 待证 | [板级](../../../upstream/reports/artifacts/vk216-p12-20261231/p1-c/README.md)：供电/UFS 15137115–16、Iris 15129269、相机 PMIC 15058937 仅局部覆盖；W 叠 Iris 会重复写 `&iris` 而 DTB 不变。 | 逐路解引用 VIN、读回 UFS/USB 供电与恢复、三键唤醒；GPU/Zap 核跨 bin 绑定及温升。TNOC 必须只落 `tn@109ab000`。GMU 沿用默认，microSD 高速、DSP 固件/端口另证。 |
| 25 | 待证 | [APSS 15026471](../../../upstream/reports/artifacts/vk216-align-20261231/dt-check.tsv)改 SoC 为 `reserved`，#25 会遮成 `disabled`；[原 0/1、禁用 3/3](../../../build/reports/vk215-apss-wdt-boot-20261230.md)不能代签。 | 仅在独立对照撤板级覆盖，三板反解后再验多轮启动、归属、复位原因和恢复；Gunyah UID 支持不等于接管。 |
| 26 | 保留 | [CPU OPP/ICC](../../../reliability-next/cpu-opp/reports/scmi-decision-20270101.md)：`d3fca61fa36d` 在 A/T，D/W 撤表保 SCMI。QEMU 可恢复策略但 30/30 调频时 ICC 写 0 次。 | 固定 watchdog 与 Image 对照有无表，取每簇首错而非末端 `-19`；读两簇实频、boost、带宽投票与失败回退。真机 `-517` 未证实。 |

## 换目标时另算的增量

- **日用线**：D 的两次 D01 分别停在[蓝牙补给提前退出](../../../build/reports/artifacts/daily-elden-20261230T152154Z/D01/result.md)和[两条 vblank 超时](../../../build/reports/artifacts/daily-elden-20261231T004626Z/D01/result.md)，不要归成同一个原因。[vk218 清单](../../../build/reports/artifacts/daily-elden-20261231T090126Z/B01/series.tsv)前 26 枚与 D 相同。另列 [vk217 `304cfe78173c`](../../../build/reports/artifacts/daily-elden-20261231T020934Z/D01/result.md) 的共享 CTL 单触发和 [vk218 `5cedc06ef711`](../../../build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) 的 PERI 诊断，分别复核 vblank/触发计数和超时阶段。后者[只加超时打印](../../../wifi-bt/reports/vk218-bt-peri-20261231.md)，不是修复。[早一轮 2/3](../../../build/reports/artifacts/daily-elden-20261231T050528Z/D01/result.md)与[后一个 RUN 的 D01 3/3](../../../build/reports/artifacts/daily-elden-20261231T090126Z/D01/result.md)不能拼接；后者带临时用户态、仍见 MHI 首探超时后重绑，不替 N 签收。
- **保护线**：[pstore B2](../../../reliability-next/pstore/reports/pstore-b2-20270101.md)在 T + v3 上仅改首次 `end <= start` 为 `end < start`，纯 bootconfig 空载荷反例与真正空范围分开；内建和晚探测各有 4 个拒绝、2 个正常注册对照。保留原 v3 复现 W；N 另比 B2、保留 initrd、尾页和溢出边界，不能撤整个保护。
- **硬件保护**：[关断重试](../../../reliability-next/flash/reports/flash-stop-decision-20261231.md)是主机 0/24→24/24，非实灯；限流、SCMI 预查不随换核引入。[供电增量](../../../reliability-next/board-power/reports/rails-decision-20270101.md)只补投稿组合的 PMIH0108 两路，W 已有，数据路径走 PTN3222；S4G 父输入未解，不猜接。[生产 GPU](../../../reliability-next/gpu-thermal/reports/gpu-bindings-20261231.md)实读上限 13，不能代签模型上限 12/10 的其他 bin。
- **暖启不属 #22**：[Iris IRQ 对齐](../../../upstream/reports/vk216-align-20261231.md)中 15068364 两段都在 resume，不因链接成功采用。15107095 与另一套 v4 互斥；另核在途响应排空、PM/PAS、连续暖启和署名。[旧组合 10/10](../../../reliability-next/iris-shutdown/reports/iris-kexec-quiesce-20261227.md)不移用，不启用草稿。

## 重放、拒绝与撤回

1. **先复现 D、W，再建 N 对照。** [探针](../../../build/scripts/probe-vk216-window.py)从上游 commit 开始，先验 v3、清单及原件 SHA；原件能正贴就优先正贴，仅 #15 反贴成立才跳过，#9/#11 正贴失败才尝试固定窗口替换件。替换件不能追加，N 上正贴成功也不能免审；脚本只对 T 强制匹配预期 tree，不对任意新目标背书。出现新冲突、输入漂移或未解释差异就停在该件，记录双方 hunk 与最终消费者，不强贴。
2. **不以贴上或编过放行。** [双向保留门](../../../build/scripts/replay-stable-merge-gate.py)在 W 无豁免交叉 17 文件，11 保行、6 缺行，**rc=1**：DWC3 `core.c/.h`、`drd.c`、`dwc3-qcom.c`、`roles/class.c` 及 `qcom_battmgr.c`。分别复核停机/排队/锁/错误传播和通用 setter/应答；旧人工说明不是新目标豁免。保行也不判位置：[三板反解](../../../upstream/reports/artifacts/vk216-align-20261231/dt-check.tsv)中同值补丁能误落 TPDA；[纯 T 与 W](../../../build/reports/artifacts/window-75-f69035c/dt.tsv)启用 compatible 节点 148 对 275，纯 T 连 UFS、DWC3 都未启用，不拿它上机作反例。
3. **同一基线一次只换一项。** 先冻结 N 上保留本地能力的对照，再另建去件/替换组；固定其余补丁、配置、固件、用户态和夹具。记录实际 diff、反例、恢复读回与保留理由，先查最终节点、对象与失败回滚，再用[构建入口](../../../build/scripts/build-kernel.sh)在独立租约树按新 VK/UTS 重建整核、DTB、全套模块，核成品、ABI、依赖和阴性样本。跑[全链 QEMU](../../../../device/scripts/qemu-full-chain-smoke.sh)及同版 pstore 正反、crashkernel 对照。旧 W 包、模块和串口不可复用。
4. **需上机，另开授权窗口。** 按[日用原表](../../../build/drafts/vk214-daily-acceptance.md)独占租约、D00 核生产与恢复，D01 核整套新 UTS 模块后从 b 槽经槽闸 RAM 启动，同 RUN 3/3 独立启动及回生产；失败即止，不拼样。每次撤临时条件，读新 boot_id、原 UTS、根设备、b 槽、boot_b/GRUB 摘要及失败单元。恢复不符即隔离。再做 D02–D07、D08 真挂起 5/5 和 R00 独立复核，D09 另计。反例失败或读回不足，弃该试验组合，从固定输入重建保留组，不在新树反贴旧替换件、不覆盖生产。
5. **按实际撤下的差异记账。** 对每一项记录目标 SHA、维护树实况、系列版本、正反与恢复证据、剩余交叉文件及净增行，再决定是否另改日用清单。投稿、合入、行为等价、日用撤除独立记录。外发前再查重，父会话核作者与 DCO，经[样式检查](../../../upstream/scripts/msg-style-check.py)、用户二次核对和[发送门](../../../upstream/scripts/send-gate.sh)；本表不改变排期。

## 仓根复核

本次执行第一段离线核验，不调用探针的 `probe()`。先核清单、分类和两篇正文的相对链接，再读[逐节点表](../../../upstream/reports/artifacts/vk216-p12-20261231/schema.tsv)按列取错误、未匹配、非零去重节点，结果 **35/9/26 → 32/5/24 → 31/5/24**（T 绑定对 W → 再加七份绑定 → 再改双复位）。触控和 BT 不再报错也不能证明运行等价。

```bash
set -eu
python3 -B - <<'PY'
import csv, re, runpy
from pathlib import Path
k = Path('kernel')
leaf = k/'mainline-next/baseline'
report = leaf/'reports/repin-decision-20270101.md'
assert not (leaf/'.gitkeep').exists()
links = []
for f in (leaf/'README.md', report):
    body = f.read_text().split('`' * 3, 1)[0]  # 两文全部链接均在命令块前
    for ref in re.findall(r'\[[^\]\n]+\]\(([^)]+)\)', body):
        target = (f.parent/ref).resolve().relative_to(Path.cwd())
        assert not Path(ref).is_absolute() and target.is_file(), (f, ref)
        links.append(target)
assert report in links
items = re.findall(r'^\| (\d+) \| (\S+) \|', report.read_text(), re.M)
assert [int(n) for n, _ in items] == list(range(1, 27))
assert [n for n, c in items if c == '整撤'] == ['15']
assert [n for n, c in items if c == '替换'] == ['9','11']
assert [sum(c == kind for _, c in items) for kind in ('保留','待证')] == [13,10]
print('rows', len(items), 'links', len(links), 'unique', len(set(links)))
a = k/'build/reports/artifacts'
p = runpy.run_path(str(k/'build/scripts/probe-vk216-window.py'))
patches, checked = p['patches'], p['checked']
assert [n for n, _ in patches()] == list(range(27))
assert set(p['PORTS']) == {9, 11}
for port in p['PORTS'].values(): checked(*port)
d = (a/'daily-elden-20261230T152154Z/B01/series.tsv').read_bytes()
v = (a/'daily-elden-20261231T090126Z/B01/series.tsv').read_bytes()
assert v.startswith(d)
extra = [r.split('\t') for r in v[len(d):].decode().splitlines()]
assert [r[0] for r in extra] == ['27', '28']
for _, _, path, sha, _ in extra: checked(path, sha)
host = (a/'window-75-f69035c/host.txt').read_text()
w = host.split('base=' + p['WINDOW'] + '\n')[1].split('base=')[0]
assert 'tree=' + p['EXPECTED'] + '\nseries_direct=23\n' in w
assert re.findall(r'^(\d+) (port|upstream) ', w, re.M) == [('09','port'),('11','port'),('15','upstream')]
assert (host.count('[ok]'), host.count('[FAIL]')) == (11, 6)
f = k/'upstream/reports/artifacts/vk216-p12-20261231/schema.tsv'
rows = list(csv.DictReader(f.read_text().splitlines(), delimiter='\t'))
for col, expected in zip(('T_W','C_W','C_V'), ((35,9,26),(32,5,24),(31,5,24))):
    totals = tuple(sum(int(r[col]) for r in rows if r['kind'] == kind) for kind in ('validation','unmatched'))
    assert totals + (len({r['node'] for r in rows if int(r[col])}),) == expected
    print(col, *expected)
print('SHA: v3 + 26 + 2 ports + 2 deltas; W: 23/2/1; retention: 11/6')
PY
git diff --check -- kernel/mainline-next/baseline
```

以下是**另备隔离 Linux Git 副本后**的历史重放命令，本次未执行。`LINUX` 须有 A、D、T、W 对象；探针用临时 index，但会写该副本的对象库。核对输出 tree 与上表；最后一条预期报告 6 文件缺行并返回 1，不能吞错视作放行。

```bash
: "${LINUX:?需独立且对象齐备的 Linux 仓库}"
export GIT_NO_LAZY_FETCH=1 GIT_NO_REPLACE_OBJECTS=1
A=8e6c3adc3a617e5bc13163945af4cbece30ee0f3
D=69c52fc0380212b626d5ee5d3fe4b1ee96a75790
T=f69035c81d74357401522b7e4275fa6d7f482a85
W=9766fd32f9030364d00c436628d95874263870c5
python3 -B kernel/build/scripts/probe-vk216-window.py "$LINUX" "$A" &&
python3 -B kernel/build/scripts/probe-vk216-window.py "$LINUX" "$T" &&
git -C "$LINUX" diff --shortstat "$A" "$D" &&
git -C "$LINUX" diff --shortstat "$T" "$W" &&
python3 -B kernel/build/scripts/replay-stable-merge-gate.py --tree "$LINUX" \
  --our-base "$A" --our-head "$D" --new-base "$T" --merged "$W"
```
