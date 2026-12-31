# Y700 Gen4：vk216 下游差异与上游化优先级（2026-12-31 UTC）

> 后续按[反向对齐清单](vk216-align-20261231.md)选择主线回移和在途替换，不按下文旧优先级上报。板级供电/UFS 已见原系列，GT9764 改看 v3 回退方案。

**vk216 相对上游改动 133 个文件，新增 14,395 行、删除 595 行。相机、设备树和无线合计新增 9,582 行，占 66.6%。** 先给已有的 watchdog 和 CPU 变频线程补证据，再分批提交不依赖整套移植的板级节点和通用修复。长期减量的重点是复用上游相机、无线和 USB 实现，避免同一功能维护两套代码。

**以前判断「不能上游化」的决策可能已经过时。** 当时缺上游消费者、没有独立复现、维护者反对某种接口，或当时不值得投入，都不等于以后不能做。应重新核对当时的理由，而不是照搬「永久本地」的标签。反过来，有草稿、投过同名芯片或补丁能应用，也不等于可以删除日用实现。

## 一、维护量在哪里

按[实际构建清单](../../build/reports/artifacts/daily-elden-20261230T152154Z/B01/series.tsv)的序号分组，对最终 Git 树做差，不累加历史补丁。含基线内的本地 pstore v3，不含固件、用户态、构建配置或其他测试分支。行数包含注释、绑定和设备树，不代表工作量或可立即删除的行数。

| 功能（清单序号） | 文件 | 新增行 | 删除行 | 主要差异 |
|---|---:|---:|---:|---|
| [相机](../../build/reports/artifacts/daily-elden-20261230T044140Z/H06/decisions.tsv) 19–21 | 21 | 3,968 | 9 | 两颗传感器、对焦马达、媒体关联、CAMSS；不含 Iris |
| [设备树](../../build/reports/artifacts/daily-elden-20261230T044140Z/H08/decisions.tsv) 24–26 | 2 | 3,499 | 59 | 板文件 +3,256，SoC 文件 +243；含温控表与两项启动回退 |
| [无线](../../build/reports/artifacts/daily-elden-20261230T044140Z/H04/decisions.tsv) 8 | 23 | 2,115 | 33 | WCN7861、ath12k Peach、共享供电、PCIe |
| [触控与振动](../../build/reports/artifacts/daily-elden-20261230T044140Z/H02/decisions.tsv) 4–5 | 6 | 1,397 | 29 | NT36536 SPI、AW86937 |
| [显示、时钟](../../build/reports/artifacts/daily-elden-20261230T044140Z/H01/decisions.tsv)、SMMU、背光 1–3、12、14 | 36 | 1,388 | 88 | 双 DSI、DSC、面板、供电与启动映射；时钟件也含 PCIe 唤醒 |
| [USB 与 PHY](../../build/reports/artifacts/daily-elden-20261230T044140Z/H05/decisions.tsv) 9–10 | 15 | 564 | 86 | DWC3、UCSI、角色切换、PTN3222 |
| [闪光灯](../../build/reports/artifacts/daily-elden-20261230T044140Z/H05/result.md) 13、17–18 | 3 | 535 | 197 | 电池预算、低压与外置 NTC 保护 |
| [Iris 解码](../../display/drafts/iris-rc5-20261130/README.md) 22 | 12 | 339 | 42 | 动态分辨率切换、seek、默认色彩空间 |
| [开机原因](../../build/reports/artifacts/daily-elden-20261230T044140Z/H07/decisions.tsv) 23 | 1 | 239 | 0 | PON 取证缓存 |
| [pstore v3](../../reliability-next/pstore/reports/vk214-pstore-v3-20261230.md)（26 枚之外） | 3 | 162 | 13 | initrd 与 ramoops 页重叠保护 |
| [电池管理](../../power/patches/daily-elden-20261230T044140Z/H05/0003-sm8750-battmgr.patch) 11 | 2 | 123 | 5 | 电流方向、容量与限流 |
| [音频](../../build/reports/artifacts/daily-elden-20261230T044140Z/H03/decisions.tsv) 6–7 | 6 | 54 | 34 | Q6APM、DAI、声卡绑定 |
| PSCI、CoreSight 15–16 | 3 | 12 | 0 | 板级重启与两个模块别名 |
| **vk216 合计** | **133** | **14,395** | **595** | |
| **7.5 合并窗口试迁版合计** | **131** | **14,359** | **591** | 未上机、未部署 |

[试迁](../../build/reports/vk216-window-75-20261231.md)中 23 枚原样重放，第 15 枚 CoreSight 别名已被上游覆盖，第 9、11 枚分别因 USB 和[电池代码](../../power/patches/window-75-f69035c/0011-sm8750-battmgr.patch)变化而改写。**只有第 15 枚能在这个新基线上整枚撤下**，不能把其余 25 枚都算成从未投稿。AW88461 功放、WL2868C 稳压器、A830 的 5001 识别和 DSI PLL 首启补写在 vk216 已用上游实现，不再计一次减量。

## 二、哪些旧判断应当重审

**复核时先问：是功能不适合主线，还是当时的实现不适合主线？** 前者保留在本地并写明原因；后者优先拆出可复用的部分。每次升级基线、出现第二个使用者或取得新的真机对照时，都应重新检查原理由是否仍然成立。

[本地件台账](../../build/versions/kernel-local-ledger.tsv)记录的是早期内核和当时的分类，其中「在飞」还包括仅备料的件。以下是复核建议，不改历史裁决，不把重评当成恢复投递授权。

| 当时不投的理由 | 现在的证据 | 下一步与撤件条件 |
|---|---|---|
| WCN7861 PMU（M3-6）：上游没有配套节点，供电驱动也不能混进板级 DTS | [当时已更正](../../../device/archive/20261219-reports-old/upstream-backlog-audit-20261129.md#L223-L231)：本地一直有消费者。现在还能从 23 个文件追到共享供电、QMI 与蓝牙启动路径；[蓝牙 v6](../../wifi-bt/drafts/wcn7861-bt-v6-20261215/SENT.md)只改绑定，不能替代这些代码。 | 重新检查[原三条重开条件](../../../device/archive/20261219-reports-old/upstream-m-series-advance-20261129.md#L313-L318)：上游挂点、OS 必须控电的实测需求、他人 PMU 提案。先做供电对照，不能仅凭本地能运行就判定成立。若重开，分供电、ath12k、蓝牙、板级用户四部分，逐项验冷启、并发使用和休眠重连。 |
| Q6APM 源端口：旧实现依赖板级静态端口和全局变量 | [当前实现](../../build/reports/artifacts/daily-elden-20261230T044140Z/H03/result.md)在发送时取已注册服务的 `gdev->svc.id`，不再需要全局端口接口。 | 单独验证默认端口与非默认端口回包；把通用路由、错误处理、图生命周期与板级服务号拆开。不能把被否决的 widgets 写法搭车重投。 |
| AW99706 背光、闪光灯、时钟按目录归为本地件 | 背光只改[读 ID 前的使能顺序](../../display/patches/daily-elden-20261230T044140Z/H05/0006-backlight-and-clock-phy-bindings.patch)；时钟有通用的孤儿时钟认领路径；闪光灯有独立传感器和关断路径。 | 分别验证冷上电、时钟投票与回滚、传感器失效及过热关断。优先复用现有子系统；板级阈值、延时与寄存器表不能直接推广到其他设备。 |
| SMMU 测宽及启动画面交接：缺上游路径的独立复现 | [原测宽草稿](../../interconnect/drafts/arm-smmu-qcom-smr-mask-20261204/README.md)在本地分支有差异，但不能说明未改主线也能复现。 | 仍缺判别性证据。先拆开测宽、启动映射和显示接管，不能为过 schema 就删除现有保护或推广私有属性。 |

保留本地也要说明边界：Lenovo 专用 PSCI 重启参数、PON 调试缓存、特定散热曲线和超时规避不原样投递。若出现通用接口、其他板用户或独立复现，再按具体改动复核；不把整颗芯片或整个目录永久排除。

## 三、先跟进已有工作，避免重复投递

| 优先级 | 已有事实 | 建议动作 |
|---|---|---|
| P0 · APSS watchdog | [Sasha Levin 的 SM8750 补丁](https://lore.kernel.org/all/20261126150048.2221469-1-sashal@kernel.org/)针对 MTP 上的外部中止，将节点设为 `reserved`。我们[原件 0/1、仅禁用后 3/3 到 SSH](../../build/reports/vk215-apss-wdt-boot-20261230.md)，但没有本板异常栈。 | 先试对方原件，报告本板对照；`disabled` 不是对 `reserved` 的实测。维护者提及的 [Gunyah UID 识别](https://lore.kernel.org/all/20261109-qcom-scm-gunyah-uid-v1-1-2776343f9a3b@gmail.com/)已在窗口代码中，不等于节点已保留。未证实寄存器归属或复位原因。 |
| P0 · CPU 变频 | [上游 CPU 带宽表](https://github.com/torvalds/linux/commit/d3fca61fa36d)引入后，[vk215 三轮共 24 条首项 OPP 失败](../../build/reports/vk215-cpufreq-regression-20261230.md)；[vk216 首轮](../../build/reports/artifacts/daily-elden-20261230T152154Z/D01/result.md)撤回 OPP/ICC 后可见两簇 SCMI 策略。 | 固定 watchdog、内核和 ramdisk，补单变量对照、首个 errno 及实际频率和带宽读数，回报[原线程](https://lore.kernel.org/all/20261209-sm8750-ddr-bw-scaling-v2-1-809197124146@gmail.com/)。不把删除带宽投票当成长期修复。 |
| P0 · pstore | [v2 已投，v3 改为整块拒绝页重叠](../../reliability-next/pstore/reports/pstore-ram-initrd-overlap-v2-sashiko-triage-20261230.md)，已有 QEMU 正反例及 vk214 三种 DT 真机记录。 | 整理评审回复及 v3，区分已测场景与保留 initrd、晚探测等未证实项。v3 不是已投件。 |
| P1 · 双 USB-C | [v19](https://patchwork.kernel.org/series/1255816/)是独立 HS mux；[窗口日用移植](../../usb/patches/window-75-f69035c/0009-dual-role-ucsi.patch)仍改 DWC3、UCSI 和角色类。 | 对齐设备树与实现，复测两口主从、同角色换口、休眠拔插及[断开隔离](../../usb/reports/dwc3-v19-sashiko-20261229.md)。验证通过再逐项撤旧实现，另评 PTN3222 调参。 |
| P1 · 触控、振动、显示 | [触控 v5](https://patchwork.kernel.org/series/1229165/)扩展 nvt-ts，本地另有 926 行 SPI 文件；[振动 v5](https://patchwork.kernel.org/series/1235111/)不等于本板 RAM 波形全部受支持；[MDSS v9](https://patchwork.kernel.org/series/1254033/)聚焦复位。 | 用投稿版分别验固件下载、多点触控、双马达与灭亮屏，再比较剩余差异。165 Hz、双 DSI 同步、DSC 行宽/延迟、C-PHY 时序和 IOMMU 挂接仍须单独处理。 |
| P1 · 电池 | [已投 v3](../../power/drafts/battmgr-sdp-20261129-v17/SENT.md)针对错误的 POWER_NOW，不包含完整电流方向、容量及限流处理。[v4 备稿](../../power/drafts/battmgr-sdp-20261129-v17-rebase-20261224/README.md)仅重基；12 月 25 日已作最后一次催询。 | 复用[通用输入限流](https://github.com/torvalds/linux/commit/be5e7367bceb)，区分 SoC 与 OEM 固件行为。补跨设备证据，不因旧版冲突就重复催信。 |
| P2 · 相机与视频 | Qualcomm 已有 [SM8750 CAMSS v8](https://patchwork.kernel.org/series/1229265/)，不同于本地直连 PHY 拓扑；[Iris DRC/seek](https://patchwork.kernel.org/series/1222157/)由 Neil Armstrong 推进。 | 优先复用并提供实测。分别验前后摄出帧、对焦、视频 seek 和分辨率切换，不以枚举成功代替。已[确认重复的 CSID 修复](../../mainline-next/media/reports/camss-v3-duplicate-20261218.md)不再发。 |

## 四、尚缺独立投稿或完整覆盖的工作

1. **P0 · 先拆通用修复。** [Q6APM 错误处理草稿](../../audio/drafts/r80-q6apm-check-20261211/README.md)仍能应用，但要按当前并发和生命周期实现复审；另拆背光上电、DSC 行宽和 DPU 失败清理。公共时钟改动须提供跨平台回归。媒体关联清理需独立验证镜头与闪光灯卸载顺序。
2. **P0 · Iris 暖启动另列，不计入 26 枚。** [独立测试分支](../../reliability-next/iris-shutdown/reports/iris-kexec-quiesce-20261227.md)的三枚外部 IRQ 依赖加本地 `.shutdown`，冷到暖独立 10/10，旧生产核对照触发外部中止；连续多次暖启仍未解。只整理自己的增量，先核清依赖、署名与 DCO，不能把整组测试说成单枚验证。
3. **P1 · 板级 DTS 不必等所有驱动。** [上游板文件](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts)与本轮所查 qcom/for-next 均为 129 行、内容相同。[相机 PMIC 输入](../../dts/drafts/elden-dts-v10-delta-20261205/SENT.md)和 [Iris 使能](../../dts/drafts/elden-dts-v14-20261221/SENT.md)已投；供电、UFS 和回复在 [12 月 31 日排期](../versions/send-schedule.tsv)，截至 01:00 UTC [实发账](../versions/send-log.tsv)未见本次系列。接下来优先 GPU 与 Zap 固件、按键；GMU 沿用 SoC 默认。microSD 先排除高速写入损坏风险，ADSP/CDSP 先核固件命名和服务端口。温控表拆开硬件描述与本机调优，不整体提交。
4. **P2 · 补齐相机驱动和板级用户。** GC08A8、S5KJNS、GT9764 本地驱动各增 900、827、254 行。[我方 10 月系列](https://patchwork.kernel.org/series/1194271/)能核到后两者的绑定，不是三颗完整驱动的投递证明。GT9764 先验证[他人扩展 DW9768 的方案](https://patchwork.kernel.org/series/1184017/)，不另造重复驱动。传感器按绑定、驱动、板级用户及采帧证据组织。

5. **P2 · 无线与闪光灯分开推进。** 无线按第二节复查重开条件；闪光灯先区分芯片自身过温、电池预算和外部 NTC，用真实热源校验通道及失效保护，再决定哪些可作为通用功能提交。SMMU 启动映射等缺独立复现的项目列为 P3，取得新证据再调高优先级。

## 五、复核与撤件标准

- 根据[构建身份](../../build/reports/artifacts/daily-elden-20261230T152154Z/B01/identity.tsv)和[试迁记录](../../build/reports/artifacts/window-75-f69035c/host.txt)固定提交。将 `LINUX` 指向含下列提交的内核 Git 仓；只读，不依赖同名 VK 标签：

~~~sh
git -C "$LINUX" diff --shortstat 8e6c3adc3a61 69c52fc03802
git -C "$LINUX" diff --shortstat f69035c81d74 9766fd32f903
git -C "$LINUX" diff --numstat 8e6c3adc3a61 69c52fc03802
~~~

- 在 `f69035c81d74` 的临时文件副本上按系列分别试贴：watchdog 1/1、Q6APM 1/1、Iris 暖启动 4/4、启动 DTS 2/2、Iris 板级使能 1/1、USB v19 3/3、MDSS v9 3/3；电池 v3 首个 hunk 冲突，v4 1/1。**只验证文本可应用**，不是合并构建、上机或投递许可。线上核查限本次查到的 Patchwork 项目、线程和源码，lore 全文查询返回 403；未查到不等于无人做。
- 抬基线时先查目标树和维护者树，再对照实际投稿差异。上游有等效实现 → 去掉本地件构建并核对 DT/配置 → 过 QEMU 和对应真机回归 → 从日用清单撤件并更新台账。分别记录撤下的文件、增删行、剩余冲突和保留理由，不用发信数替代维护量。新投递仍须用户二次核对。
