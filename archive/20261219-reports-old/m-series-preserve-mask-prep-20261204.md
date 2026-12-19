# M 系列 · arm-smmu preserve-mask 上游化备料（lane c，2026-12-04）

> lane c（worker，只备料不外发）。基线树 = `build/replay-20261129/pristine-7.3.6`
> （HEAD `3a3f694f2`，pristine 根提交 `41f5cbb1b`「pristine linux-7.3.6, USTC mirror」）。
> 被评估件 = `patches-userland/arm-smmu-preserve-mask-20261204/0001-iommu-arm-smmu-measure-smr-mask-width.patch`
> （+38 行，1 文件；在机已实测：`SMR mask … out of range` 22→0、iommu group 26→35、fastrpc cb 0→15）。
> **零外发声明：本轮未发任何邮件/issue/MR/PR，未建备件目录，未碰设备、未编译内核。**

## 1. 该不该上游化 —— 判断：**不投（fork-local，无上游等价路径）**

结论一句话：**「preserve 路径漏测 `smr_mask_mask`」不是上游也存在的通用缺陷——`qcom,preserve-boot-mappings`
及整条 preserve 分支都是本机 fork 私有 ABI，上游 probe 无条件跑 `arm_smmu_test_smr_masks()`，所以该缺陷
只在本机 fork 树上成立，补丁按现状（挂在自己的 `preserve_boot_mappings` 分支上）不可上游化。**

### 1.1 行号证据（fork 树 `build/replay-20261129/pristine-7.3.6`，HEAD `3a3f694f2`）

- `drivers/iommu/arm/arm-smmu/arm-smmu.c:2125-2126`：`smmu->preserve_boot_mappings =
  of_property_read_bool(dev->of_node, "qcom,preserve-boot-mappings")` —— 属性读取，fork 私有 ABI。
- `arm-smmu.c:2294-2297`（fork probe）：`if (!smmu->preserve_boot_mappings) { arm_smmu_device_reset(smmu);
  arm_smmu_test_smr_masks(smmu); }` —— 只有 preserve 时才跳过测宽；补丁的 `else
  arm_smmu_measure_smr_mask_width(smmu)` 就挂在这。同一判据还出现在 `:2144`（RMR 早退）与 `:2318`（rpm 不使能）。
- `arm-smmu.c:1165` / `:1262`：`arm_smmu_map_boot_framebuffer()` 及其调用点 —— 也是 fork 加的
  （`qcom,sm8750-dpu` 专用，本板 DPU 继续抓 MDSS 保留帧缓冲）。
- `arm-smmu.c:1524-1526`：`if (mask & ~smmu->smr_mask_mask)` ⇒ `SMR mask … out of range` 拒绝点，
  即在机 22→0 那个报错的出处。

### 1.2 行号证据（上游基线 `41f5cbb1b` 同文件）

对 pristine 根提交 `41f5cbb1b:drivers/iommu/arm/arm-smmu/arm-smmu.c` 逐项核对：

- **无** `preserve_boot_mappings`、**无** `qcom,preserve-boot-mappings`、**无** `arm_smmu_map_boot_framebuffer`
  （`grep` 全文 0 命中；`smr_mask_mask` 仅在 `test_smr_masks` 写入与 `arm_smmu_master` 校验两处出现）。
- probe 尾部无条件执行（相对行号 ~108-111）：`arm_smmu_rmr_install_bypass_smr(smmu)` →
  `arm_smmu_device_reset(smmu)` → `arm_smmu_test_smr_masks(smmu)` —— 上游**任何配置下都测宽**，
  不存在「跳过 `test_smr_masks`」的路径。上游确有 RMR 保留映射这条「固件留映射」的亲缘路径
  （`arm_smmu_rmr_install_bypass_smr`），但它在测宽**之前**、且之后照常 reset+test，`smr_mask_mask`
  不会被 RMR 的 SMR 掩膜欠估。
- `git diff 41f5cbb1b 3a3f694f2 -- drivers/iommu/arm/arm-smmu/arm-smmu.c` 证实 preserve/framebuffer
  全部来自 fork 提交 `3a3f694f2`（elden payload v2），pristine 侧 0 行涉及。

### 1.3 判定逻辑

上游化的一票否决：补丁的两个 hunk 分别依赖 (a) fork 的 `preserve_boot_mappings` 字段与 probe 分支
（上游无此字段），(b) `smmu->smrs[]` 在未 reset 时仍持有固件 SMR 的前提（上游 probe 已 reset，
free-SMR 语义不同）。把补丁改写成上游形态等于要先上游化整个 `qcom,preserve-boot-mappings` ABI
（一个改写 SMMU probe/供电/RMR 全链路的 DT 行为属性）——那是另一个量级的系列，且有明确的
「firmware 依赖 + 安全面（bit31 VALID）」审阅负担，不属于本轮「备料」可代言的范围。
故按任务书第 3 条的分支逻辑走「不投」：**不建 `patches/upstream/arm-smmu-preserve-mask-v0-20261204/`**。

## 2. 上游是否已有人做同一件事（只查树内；未发任何检索外联）

- `git log --oneline -20 -- drivers/iommu/arm/arm-smmu/arm-smmu.c`（树内）只有 2 条：
  `3a3f694f2`（fork payload）与 `41f5cbb1b`（pristine 根提交）——本树是压缩 payload，**树内 log
  无法回答上游史**，需 lore/patchwork 检索（本轮未做外联）。
- `git log --all --grep='smr_mask' -- drivers/iommu/arm/arm-smmu/`：0 命中。
- 建议检索式（后续轮次执行，**不在本轮发信/建 issue**）：
  - lore.kernel.org 全文：`smr_mask_mask`；`"SMR mask" "out of range"`；
    `arm-smmu "test_smr_masks" preserve`；
  - patchwork（lore.busybox / lkml iommu 列表）：`subject:"arm-smmu" AND subject:"mask" AND
    ct:iommu`，时间窗 ≥ v5.4（RMR 支持合入后）；
  - 定向作者线索：RMR 引入系列（`iommu/arm-smmu: Add support for IORT RMR`，David Zucker /
    Nate Watterson 系）与其后续 fix，看是否讨论过「RMR 场景下 mask 欠估」。
- 即便有人做过同主题，形态也必然不同（上游没有 preserve ABI），最多作为「上游是否关心
  `ARM_SMMU_SMR_MASK` 覆盖 bit31」的佐证。

## 3. Punch list —— 若未来要投，还缺哪些证据/口径（逐条给代价）

| # | 缺口 | 为什么需要 | 代价 |
|---|---|---|---|
| P1 | 先上游化 `qcom,preserve-boot-mappings` 本体（或给出上游可接受的等价 DT 语义） | 本补丁两处 hunk 都挂在该分支上；没有它补丁无处可落 | **大**：probe/ rpm / RMR / S2CR 全链路系列，估 1–2 周写 + 多轮 review |
| P2 | mask 上界来源分析：bit31=SMR.VALID 与 `ARM_SMMU_SMR_MASK=GENMASK(31,16)` 的冲突在 SMMU v1/v2 架构规范里的定位（Arm SMMU architecture spec §SMR） | reviewer 第一问：你凭什么能写 30:16、且断言 test_smr_masks 的第二次写是危险的 | 中：半天查规范 + 引用段落号 |
| P3 | 非 QC 平台对照：至少一个非 Qualcomm 的 SMMUv2 平台（如一层 RPi4/Arm dev board 类）复现「固件留 SMR + mask 欠估」 | 证明是通用缺陷而非 QC 固件特例（项目风格硬线：通用代码不得有平台特例） | 中–大：需另一台真机；无真机则此件基本投不动 |
| P4 | 硬件行为证据：写 30:16 到 free SMR 在各实现上是否 RAZ/WI 安全（哪些实现 mask 位只读） | 读回法测宽依赖「未实现的位 RAZ」这一假设，需架构文档背书 | 中：半天 |
| P5 | 复用 vs 不复用 `arm_smmu_test_smr_masks()` 的论证要能过 Robin Murphy：把 bit31-VALID 危险写成补丁注释/commit 论据，最好附一个反例 trace | 现有 README/commit 已有该论证，但要预判 reviewer 问「为什么不先修 test_smr_masks 再复用」 | 小：文本工作，1 小时 |
| P6 | Reviewed-by / Cc：iommu 列表 + Robin Murphy + Will Deacon；补丁须重做成基于上游树的干净系列（去 fork-local 措辞） | §7 流程与 msg-style-check | 小（机械），但排在 P1 后 |

## 4. 边界与合规声明

- **未发**：零外发——未发邮件、未建/评论 issue、未建 MR/PR、未跑 `send-approval.sh`；外发需 `TASKS/UPSTREAM.md` §7 逐次批准。
- 未改 `scripts/`、未改 `out/`、未改 `versions/`、未碰设备、未编译内核、未跑构建。
- 因判定「不投」，**未建** `patches/upstream/arm-smmu-preserve-mask-v0-20261204/`（gate 对该路径的
  要求 = 本节报告写死理由，见 §1.3）。
- 本轮产物仅此一份报告；fork-local 补丁与其实测证据保持原位：
  `patches-userland/arm-smmu-preserve-mask-20261204/`（README 明示「不进 `patches/upstream/`」）。

## ★2026-12-04 20:3x 父代理复核更正（本节压过上面「不投」的理由部分；**结论「不投」仍成立，但理由要改**）

复核方法：直接读 pristine `41f5cbb1b` 的两文件，而不是只看 `arm-smmu.c` 一处；并回查 NXP 先例的原始评论。

### 更正 1（事实错误）：上游**有** Qualcomm 侧的「保 boot 映射」机制

- `git show 41f5cbb1b:drivers/iommu/arm/arm-smmu/arm-smmu-qcom.c` 的 `qcom_smmu_cfg_probe()`（行 ~450-529）
  **已经**在 probe 时导入固件留下的有效 SMR：`smr = arm_smmu_gr0_read(...); if (FIELD_GET(ARM_SMMU_SMR_VALID, smr)) { smmu->smrs[i].id/mask/valid = …; smmu->s2crs[i].type = S2CR_TYPE_BYPASS; }`。
- `arm-smmu.c:2113` 的 `dev_notice(smmu->dev, "\tpreserved %d boot mapping%s\n", …)` 也来自 pristine（RMR 路径）。
- 机制上为什么「导入 SMR 后还能活」：`arm_smmu_device_reset()` 里的 `arm_smmu_write_sme()` 是从**软件态**
  （`smmu->smrs[]`/`s2crs[]`）重写寄存器 ⇒ cfg_probe 导入的固件 SMR 在 reset 后**被原样写回**（类型 BYPASS）。
- 因此「上游无 preserve 路径、整条 preserve 分支都是 fork 私有」这句**只在「保留固件的翻译映射（非 BYPASS）」这层成立**：
  上游保的是 **SMR 命中即 BYPASS**（不翻译），fork 保的是 **固件那套带 CB/页表的活翻译**（DPU 继续抓保留帧缓冲），两者目标不同。

### 更正 2（引用口径）：Robin 2020 那次不是「一律否决 vendor preserve」

patchwork `11931437`（NXP `Laurentiu Tudor`，2020-11-25，`iommu: arm-smmu-impl: add NXP hook to preserve bootmappings`）
里 Robin Murphy 的原话包含一段常被漏引的话：

> "Note that the **Qualcomm special case got a bit of a free pass** since it involves working around a totally
> broken hypervisor, plus gets to play the 'nobody sane will run an enterprise distro on their phone' card to an
> extent; I don't think the likes of Layerscape kit get it quite so easy ;)"

即：被拒的是 **NXP/Layerscape 那种奇怪路径**；Qualcomm 侧已有类似能力被容忍（且已在上游）。拿这条去论证
「QC 的 preserve 不可能上游」是过度引用。

### 更正 3（新候选，见 `archive/20261219-reports-old/preserve-abi-upstream-research-20261204.md` 的更正节）

上游 `arm_smmu_test_smr_masks()`（pristine 行 992-1035）自己就承认会撞上「live SMRs」：注释写着
"If we've had to accommodate firmware memory regions, we may have live SMRs by now; tread carefully..."，
但它**只用一个空闲 SMR 去测宽**，并不把**已导入的固件 mask 位**并进 `smr_mask_mask`。而 attach 时的校验是
`if (mask & ~smmu->smr_mask_mask) → 拒绝`（`arm-smmu.c:1524-1526`）⇒ **上游自己也可能拒绝掉固件已经在用的合法 mask**。
这给了一条**不依赖 fork ABI** 的窄改候选（把导入的 mask 并进 `smr_mask_mask`），已在台账立项。

### 「不投」为什么不改

vk200 那枚 `measure_smr_mask_width()` 补丁的实现位置（`preserve_boot_mappings` 分支）与 `map_boot_framebuffer()`
平台硬编码（`qcom,sm8750-dpu` 写进通用代码）确实不可投；要投就得照窄改候选重写，不是把这枚直接发出去。
