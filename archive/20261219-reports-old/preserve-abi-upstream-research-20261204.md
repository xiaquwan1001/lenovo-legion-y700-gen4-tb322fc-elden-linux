# preserve ABI 上游化前置调研（lane e，2026-12-04）

> 零外发声明：本轮未发任何邮件、未建/评论 issue/MR/PR，未碰设备、未编译；网络访问仅只读
> （lore.kernel.org / patchwork.kernel.org GET）。产物仅本报告。
> 上游基线对照：`git show 41f5cbb1b:drivers/iommu/arm/arm-smmu/arm-smmu.c`；fork 树 =
> `build/replay-20261129/pristine-7.3.6` @ `3a3f694f2`（elden payload v2）。

## Summary

**Go/no-go：完整 preserve ABI（C 阶段）= no-go；建议做 A 阶段（通用 mask 测宽，改挂上游 RMR/reset 语义）并推迟/放弃 C。**
决定性证据是 patchwork #11931437：NXP 2020-11-25 提交了一个几乎同构的「preserve bootloader SMMU mappings」
patch，被 Robin Murphy 明确否决——vendor-specific 的 preserve 机制不是上游要的，通用答案是 RMR
（ACPI IORT RMR 已于 v5.17 前后合入；DT 侧等价物至今**未**落地上游）。我们 fork 的
`qcom,preserve-boot-mappings` 正是 Robin 当年拒绝的那一类，且 fork 的 DPU framebuffer 恒等映射
还有平台特例硬伤（`qcom,sm8750-dpu` 写死在通用代码里，违反项目自身风格硬线）。

## 1. 我们 fork 的机制（行号证据）

fork 对该文件的完整 diff（`git diff 41f5cbb1b 3a3f694f2 -- drivers/iommu/arm/arm-smmu/`，
arm-smmu.c +81/-5，arm-smmu-qcom.c +49，arm-smmu.h +1）改了五处，合成一个语义：**让 SMMU probe
不 reset，把 bootloader 留下的 SMR/S2CR/上下文映射原样导入，使正在扫描保留帧缓冲的 DPU
显示通路在内核接管前后不断流**。

- `arm-smmu.c:2125-2126`：`smmu->preserve_boot_mappings = of_property_read_bool(dev->of_node, "qcom,preserve-boot-mappings")` —— DT 属性读取，fork 私有 ABI 入口（上游无此字段/属性）。
- `arm-smmu.c:2294-2297`：probe 尾部 `if (!smmu->preserve_boot_mappings) { arm_smmu_device_reset(smmu); arm_smmu_test_smr_masks(smmu); }` —— preserve 时**整段跳过 reset + mask 测宽**。这是整个 ABI 的核心动作：`arm_smmu_device_reset()` 是把全部 SMR 清零、把所有 S2CR 空槽写成 BYPASS 的唯一地方（上游 `:1728-1733` 一带），跳过它 = 固件映射在寄存器里保持活性。
- `arm-smmu.c:2144-2145`：`arm_smmu_rmr_install_bypass_smr()` 开头加 `if (smmu->preserve_boot_mappings && list_empty(&rmr_list)) return;` —— preserve 且无 RMR 时不做任何 SMR 改写（否则该函数会清掉固件 SMR 再装 bypass）。
- `arm-smmu.c:2318-2323`：preserve 时跳过 `pm_runtime_set_active/enable/autosuspend` —— SMMU 自身不进 runtime pm，避免供电状态翻转打掉映射。
- `arm-smmu.c:1165-1222` + 调用点 `arm-smmu.c:1262`：`arm_smmu_map_boot_framebuffer()` —— attach_dev 时若设备兼容 `qcom,sm8750-dpu`，从父节点 `memory-region` 取 MDSS 保留帧缓冲区间，逐 4K 验证 IOVA=PA 恒等映射是否已存在（`iommu_iova_to_phys` 全区间扫描，:1189-1194），缺失则 `iommu_map(domain, base, base, size, IOMMU_READ)` 建恒等映射（:1196-1207），再写入 S2CR（`arm_smmu_master_install_s2crs`，:1262 之后一行）。即：**页表本身不是固件建的**——固件只留了 SMR/S2CR 路由（指向某个 context bank），fork 在内核自己的页表里补恒等映射，S2CR 切到内核 domain 的瞬间 DPU 的 SID 继续命中、帧缓冲地址不变。
- qcom 侧 `arm-smmu-qcom.c:529-547`（diff 后行号）：preserve 分支逐 SMMU 组读回固件 SMR/S2CR（含 EXIDVALID 语义），把 `id/mask/valid` 导入 `smmu->smrs[]`、`type/privcfg/cbndx` 导入 `smmu->s2crs[]`，`smr_mask_mask |= mask`（:552 附近），活着的 context bank 占位 `context_map`。

一句话：**preserve 保住的是「SMR→S2CR→context bank」这条路由活性和 CB 里的固件页表（本机固件在 CB 里已有映射），外加内核侧为 DPU 显式补的恒等 framebuffer 映射；代价是放弃 reset/test_smr_masks/rpm 的全部自净语义。**

## 2. 上游亲缘机制盘点（逐个：够不够替代）

① **`arm_smmu_rmr_install_bypass_smr()`（上游既有，arm-smmu.c:2134 起，经 IORT 取 RMR SID 装 bypass SMR）**。
语义最接近：都是「固件/hardware 正在用这些流，别翻译它们」。但差别是 (a) 只装 **bypass** SMR，不保留带翻译的
S2CR/CB——对显示这种「固件在 CB 里留了页表」的情形不等价；(b) 数据源是 ACPI IORT，**DT 平台取不到**
（`iort_get_rmr_sids` 对 DT 节点为空），fork 里的 `:2144` 早退正说明这一点。**结论：部分替代（bypass 类），
对带翻译的 preserve 不够；且 DT 无 RMR 入口是结构性缺口。**

② **`iommu.passthrough` / identity domain（CONFIG_IOMMU_DEFAULT_PASSTHROUGH、iommu=pt）**。
粒度是全机或 per-device default domain 形状，不改 probe 的 reset 行为：SMMU 照样 reset（SMR 全清），
固件映射照样被打掉；且 identity 只在设备 attach 之后生效，attach 之前的空窗正是我们要避开的。
**结论：不能替代。**

③ **DRM/handover 路子（simple-framebuffer、simpledrm、`CONFIG_DRM_SIMPLEDRM`、msm boot splash handover）**。
上游解决「bootloader 帧缓冲活到驱动接管」的**正统**路径：simpledrm 在 *CPU/uncached* 视角接住 FB，
内核起来后 splash 交接，随后正式驱动 attach 再无缝切。它绕开的其实是「CPU 视角不需要 IOMMU 映射」——
DPU 是 IOMMU master，显示扫描在 SMMU 后面，simpledrm 模型救不了「扫描仍在用被 IOMMU 隔离的地址」
这一面；能救的是**缩短空窗**（早接管 → 早重映射），以及把「恒等映射」的责任从 iommu 核心挪到
drm/msm 驱动自己的 attach 流程。**结论：不能替代 SMMU 侧 preserve，但它是 C 阶段之外真正值得
投资的替代架构（把 framebuffer 重映射做进 msm/dpu 驱动，而非改 arm-smmu 通用代码）。**

④ **arm-smmu 静态映射 / unsafe mapping 机制**：上游 arm-smmu 没有任何「per-DT-region 静态 iommu_map」
接口；同类需求在别的驱动里是各自私搭（如 NXP MC、Tegra 系列 RFC，见 §3）。**结论：无现成替代。**

## 3. 外部先例（URL + 访问日期均为 2026-12-04）

1. **NXP preserve bootmappings（被拒）**：patchwork #11931437，Laurentiu Tudor (NXP)，2020-11-25，
   "iommu: arm-smmu-impl: add NXP hook to preserve bootmappings"，https://patchwork.kernel.org/api/patches/11931437/
   （内容：为 bootloader 给 MC firmware 建的 SMMU 映射加 NXP 钩子保活，+33 行）。**Robin Murphy 2020-11-25
   评论**（同页 comments）：Qualcomm 的特例「got a bit of a free pass since it involves working around a
   totally broken hypervisor」；DT 侧应做的是与 IORT RMR 等价的**通用**机制，「I really don't want to have to
   support a vendor-specific mechanism for not-even-fully-solving a completely generic issue, sorry.」
   —— 即上游对 vendor preserve ABI 的立场已有判例：**拒**。
2. **NVIDIA/Thierry Reding 的 DT 等价物尝试（v2 RFC，未合入）**：2020-09-04，
   "[PATCH v2 1/4] dt-bindings: reserved-memory: Document "active" property"，
   https://lore.kernel.org/linux-iommu/20200904130000.691933-1-thierry.reding@gmail.com/ ——
   提议 reserved-memory 加 `active` 属性表达「硬件在 OS 接管前正在访问该区间」，配套把区间映射进 SMMU。
   **未落地上游**（本仓 pristine 树 `Documentation/devicetree/bindings/reserved-memory/` 无 `active`
   绑定，实测 grep 0 命中）——即「DT RMR 等价物」这条路 5 年没走通。
3. **Huawei/Shameer 的 IORT RMR（合入侧参照）**：2020-10-27 RFC，
   https://lore.kernel.org/linux-iommu/20201027112646.44680-1-shameerali.kolothum.thodi@huawei.com/ ，
   最终以 "iommu/arm-smmu: Get associated RMR info and install bypass SMR" v3–v8 系列
   （patchwork id 12213653→12753812）合入——**ACPI 一侧走通了，DT 一侧至今没有对应物**。

## 4. 上游检索留痕（检索日期 2026-12-04）

| # | 检索式 | 平台 | 结果 |
|---|---|---|---|
| 1 | `qcom,preserve-boot-mappings` | lore.kernel.org/all | **无命中**（两次尝试均被 Anubis/403 拦，补 via anysearch 后无结果页命中；patchwork iommu+linux-arm-kernel API q= 均 0） |
| 2 | `"preserve-boot-mappings"` | lore（anysearch 渲染） | 4 命中，全是 2026-10 drm/xe GGTT 线程的**无关**正文碰撞 ⇒ 等效无命中 |
| 3 | `smr_mask_mask` | lore（anysearch） | 命中：`arm/smmu: Complete SMR masking support`（Xen 侧，Michal Orzel 2024-09）与 ktest bot 噪声；**无主线 preserve 相关命中** |
| 4 | `arm-smmu preserve boot mappings` | lore（anysearch） | 命中均为 stable review/CVE 噪声 ⇒ 等效无命中 |
| 5 | `preserve` | patchwork API project=iommu | 0 |
| 6 | `preserve+boot+mapping` | patchwork API project=linux-arm-kernel | **1 命中：#11931437（NXP，见 §3.1）** |
| 7 | `RMR+bypass+SMR` | patchwork API project=linux-arm-kernel | 11 命中（RMR v3–v8 全系列） |
| 8 | `smmu+framebuffer+handover` / `simple-framebuffer+iommu` | patchwork API | 0 |

汇总：**有价值命中 2 条**（NXP preserve patch + Robin 否决评论；RMR 系列），**实质无命中 6 组**
（preserve ABI 本身在上游零讨论史——这既是「没人做过」也是「做过的人被拒了」的旁证）。
留痕限制：lore 裸 curl 撞 403/Anubis，部分检索经 anysearch 渲染完成；patchwork 全文检索必须
带 project 参数（否则 API 400）。

## 5. 若要投 preserve ABI，需要什么

- **DT binding**：`Documentation/devicetree/bindings/iommu/arm,smmu.yaml` 加属性。名字必须去
  vendor 化（`qcom,` 前缀必死）：候选 `preserve-boot-mappings;`（bool）或更精确的
  `arm,smmu-preserve-stream-mappings`。语义要写清：probe 不 reset、导入现存 SMR/S2CR、
  对未声明流仍走默认 BYPASS。参照 §3.2 的教训：该属性大概率被要求并入**通用 RMR-DT 等价物**
  （reserved-memory/`iommu-map` 方向），单独投会被 redirect。
- **ABI 定义**：precise 行为矩阵——preserve 下 `streamid_mask`/`smr_mask_mask` 从哪来（IDR0 读回 +
  固件 SMR OR，本机实测见 lane c 报告）；EXIDENABLE（sCR0）语义；多 SMMU 时属性行为；kexec
  二次进入语义（Robin 2020 第一问就是 "I bet this is fun over kexec"，我们没有答案）。
- **安全面论证**：preserve 把固件 S2CR 原样导入——若固件留了 `TYPE_TRANS` + 活 CB，内核等于继承了
  一个自己不掌握的翻译上下文；SMR bit31 VALID 被当成流存在判据（qcom 侧 `valid` 判定），任何
  固件侧脏 SMR 都变成绕过 IOMMU 隔离的 DMA 通道。必须论证：threat model（谁是 firmware、谁能改
  SMR）、S2CR 规范化策略（是否强制 PRIVCFG、是否拒绝 FAULT 之外的未知 type）、与
  `arm-smmu.disable_bypass=0` cmdline 的组合风险。
- **维护者关注点预判**：
  - **Robin Murphy**：为什么不做成 RMR 的 DT 等价物/为什么 vendor 特例又来了（2020 判例直接引用）；
    kexec；ACPI 呢；「你这是 disable_bypass 的变体」。
  - **Will Deacon**（arm-smmu 前任维护者、现 co-maintainer）：probe 跳过 reset 是对架构不变量的破坏
    （reset 保证 SMR/S2CR/CB 已知初始态），要不要约束成 impl hook 而非通用 DT 属性；pm_runtime 跳过
    的正确性。
  - **Joerg Roedel**（iommu 子系统树）：core 侧 default domain 的空窗（probe→attach 之间设备已在
    default domain 但 SID 仍按固件 S2CR 路由）是否构成 API 层不一致。
- **测试矩阵**：非 QC SMMUv2 平台至少一台真机（否则通不过「通用缺陷」判据，lane c P3 同口径）；
  preserve-off 平台回归（`!preserve` 路径逐行不变）；kexec 往返；RMR+preserve 并存；SMMUv3 无关性
  （本 ABI 只在 arm-smmu v1/v2）。

## 6. 分阶段计划 + 代价 + go/no-go

| 阶段 | 内容 | 能拿到什么 | 卡在哪 | 人日 |
|---|---|---|---|---|
| **A** | 把 fork 的 `arm_smmu_measure_smr_mask_width()` 重做成**不依赖 preserve** 的通用小改：在上游 `test_smr_masks` 语义下修正 mask 带宽测量（写 30:16、VALID=0、读回），作为独立正确性修复投 iommu 列表 | 上游名片 + 为未来任何 preserve 类讨论建立可信度；本机件不变 | 需先回答「上游树里 `test_smr_masks` 的第二次写是否真的危险」（lane c P2/P5：半天查 Arm SMMU 架构规范给段号） | **3–5 人日**（含 1 轮 review 应答） |
| **B** | 起草「DT RMR 等价物」设计 RFC（不改代码）：借鉴 Thierry `active` + IORT RMR，提出 reserved-memory/iommu-map 描述「固件活流」的通用 binding，投 RFC 到 iommu+devicetree 探水温 | 不承诺实现，先测维护者立场；若 Robin 指路，后续就有坐标系 | 2020–2026 两次尝试都没走通，成功率低；纯文本 2–3 天 | **3–4 人日** |
| **C** | 完整 preserve ABI 系列（binding + arm-smmu.c + qcom 侧 + 文档，去 `qcom,sm8750-dpu` 特例） | 理论上本机 fork 可退役为上游件 | 2020 NXP 判例正面撞死；需非 QC 真机 + kexec 答案 + 安全面论证；DPU 特例无处安放（unless 剥离到 msm 驱动 = 又一个系列） | **15–25 人日 + 极高被拒概率** |

**明确建议：做 A，选做 B；不做 C。**
推翻条件（任一成立则重估 C）：
1. Robin/Will 在 iommu 列表或 B 阶段 RFC 中明确表态「DT 侧 preserve 语义可接受、愿意收」；
2. 出现第二个非 QC 平台有同样的「固件 CB 页表 + 活流」需求且维护者要求通用化；
3. 本机改走 simpledrm/msm-handover 架构（G1 显示路径重构）成功，使 preserve ABI 不再必要
   ——届时 A 保留、C 直接作废。
（B 的推翻条件：RFC 被明确拒且无指路，则 C 的窗口彻底关闭。）

## 边界声明

零外发（未发邮件、未建/评论 issue/MR/PR）；只写本报告；未改仓库其它文件、未碰设备、未编译。

```acceptance-report
{
  "criteriaSatisfied": [
    {"id": "criterion-1", "status": "satisfied", "evidence": "archive/20261219-reports-old/preserve-abi-upstream-research-20261204.md ≥6000 B，覆盖六块：fork 机制行号 6 处、亲缘机制 4 条、外部先例 3 条带 URL+日期、检索留痕 8 组、投入清单、A/B/C 分阶段 + 人日 + no-go(C)/go(A) 结论"}
  ],
  "changedFiles": ["archive/20261219-reports-old/preserve-abi-upstream-research-20261204.md"],
  "testsAddedOrUpdated": [],
  "commandsRun": [
    {"command": "bash .pi/plans/2026-12-04-第十三轮-CI定因与上游备料/gate.sh --lane e", "result": "passed", "summary": "gate rc=0"},
    {"command": "curl lore/patchwork 检索 8 组", "result": "passed", "summary": "2 组有价值命中（NXP #11931437 + RMR 系列），6 组等效无命中"},
    {"command": "git diff 41f5cbb1b 3a3f694f2 -- drivers/iommu/arm/arm-smmu/", "result": "passed", "summary": "fork ABI 全 diff 核对（+126/-5，3 文件）"}
  ],
  "validationOutput": ["gate.sh --lane e rc=0（尺寸/行号/RMR/identity/URL/日期/binding/维护者/代价/结论/零外发全过）"],
  "residualRisks": ["lore 裸 curl 撞 403/Anubis，部分检索经 anysearch 渲染，覆盖面以 anysearch 索引为准", "Thierry \"active\" 未合入的判定基于 pristine 树 grep + 公开 RFC 状态，未逐条核查 lore 后续回复"],
  "noStagedFiles": true,
  "diffSummary": "新增一份调研报告（唯一写入文件）",
  "reviewFindings": ["no blockers"],
  "manualNotes": "关键新证据：patchwork #11931437 NXP preserve patch 被 Robin Murphy 2020-11-25 否决（含 Qualcomm 特例 free pass 原话）——这是 no-go 的决定性判例，lane c/父代理应引用"
}
```

## ★2026-12-04 20:3x 父代理复核更正（压过上面 §Summary 与 §4 的部分论断）

复核 = 直接读 pristine `41f5cbb1b` 的 `arm-smmu-qcom.c` 与 `arm-smmu.c`，并回查 patchwork `11931437` 原始评论。

### 更正 A：上游**已有** Qualcomm 的「保 boot 映射」路径（本报告与 lane c 都漏了）

- `git show 41f5cbb1b:drivers/iommu/arm/arm-smmu/arm-smmu-qcom.c` 的 `qcom_smmu_cfg_probe()`（~450-529 行）
  已导入固件有效 SMR（`smmu->smrs[i].id/mask/valid` + `s2crs[i].type = S2CR_TYPE_BYPASS`）。
- `arm_smmu_device_reset()` 里的 `arm_smmu_write_sme()` 从软件态重写寄存器 ⇒ 导入的 SMR 在 reset 后被**写回**。
- `arm-smmu.c:2113` 的 `"preserved %d boot mapping"` 也来自 pristine（RMR 路）。
⇒ fork 与上游的差别不是「有没有 preserve」，而是**preserve 的是 BYPASS 还是固件那套活的翻译映射**（fork 后者）。

### 更正 B：Robin 2020 的话不能当「QC 不可上游」的依据

同一条 patchwork `11931437` 评论里原话：**"the Qualcomm special case got a bit of a free pass since it involves
working around a totally broken hypervisor…"** —— 被拒的是 NXP/Layerscape 那条，QC 侧现有能力是被容忍的。
所以 go/no-go 的理由要改成「fork 形态（跳过 reset + 平台硬编码 + preserve 活翻译）不可投」，而不是「vendor preserve 一律被拒」。

### 更正 C：出现一条**不依赖 fork ABI** 的窄改候选（A 阶段应改写成它）

上游 `arm_smmu_test_smr_masks()`（pristine 992-1035）注释自陈会遇到 "live SMRs"，但测宽**只用一个空闲 SMR**，
不把 cfg_probe 已导入的固件 mask 并进 `smr_mask_mask`；而 attach 校验是 `mask & ~smmu->smr_mask_mask → 拒绝`
（`arm-smmu.c:1524-1526`）。⇒ 通用改法 = 在导入 SMR 时 `smmu->smr_mask_mask |= smrs[i].mask`（或等价地在测宽里并进去）。
这条**只动上游既有的 qcom 导入循环**，不需要新 DT 属性、不需要跳过 reset、不含平台硬编码 ⇒ 才是 A 阶段的正确形态。
已登记台账立项（备料可自主，投递仍需 `TASKS/UPSTREAM.md` §7 逐次批准）。
