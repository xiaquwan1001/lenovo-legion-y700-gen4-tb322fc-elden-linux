# T82 最后一块：fix-dts 逐条「设备窗最小动作」或「能不能改成机判」

> 轮次：2026-12-01。输入 = `versions/dt-conformance-ledger.tsv`（`修法=fix-dts` 行，现查）+ `archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md` §2.2 + `archive/20261219-reports-old/t82-dt-conformance-batch2-20261201.md` §5 + `archive/20261219-reports-old/t82-dt-conformance-ledger-20261201.md` §4。
> 硬约束遵守：只读 + 只写本文件；未建 worktree（取证用 `git show` / `git log -S` 于 `build/replay-20261129/pristine-7.3.6`）；不 commit、不碰设备、不改 `TASKS/`/`INDEX.md`/`scripts/`；未派二级代理。

## 0. 范围核对（先纠正任务口径）

任务写「8 条 fix-dts（D03,D15,D16,D28,D29,D37,D41 等）」。现查台账 `修法` 列（`awk -F'\t' '$7=="fix-dts"'`）：

**实际 = 7 条：D03, D15, D16, D28, D29, D37, D41**（D28/D29 是两条独立诊断，展开成一个合并节）。无第 8 条——任务示例的 D09/D10/D30–33 现查为 `wontfix-binding`（见 batch2 §3），D17/18/20/21/34/35/36/38/40 为 `fix-binding`（已有草案或在飞承载）。本报告按 7 条逐条出四段。

**通用 QEMU 判据（适用全部 7 条，先立总论，各节不再重复）**：
`-M virt` 机器用 QEMU 自产的 DT（`Machine model: linux,dummy-virt`），**不会加载 sm8750 的 DTB**，本板全部 SoC 节点（mdss/apps_smmu/gcc/pmics/q6/apss）在 QEMU 拓扑里不存在 ⇒ 本批 7 条的**硬件行为半边 QEMU 一条都判不了**（`archive/20261219-reports-old/qemu-usage-survey-20261112.md` §3：能搬的只有「启动链上非硬件相关的判断」；真外设/电源域/本平台内存图显式判不了）。可机判的只有**合规半边**：每条改法都能用 `make CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb` + `dtbs_check` 验证诊断消失（已有流程，run C 日志可复用），但这不构成「硬件正确」证据，**不把它冒充上机验收**。`scripts/qemu-full-chain-smoke.sh`（单轮 ~35 s，四判据）对本批 7 条无判据面，故各节不引用它作为探针。因此：**7 条全部 = 需上机设备窗**，各节第 3 段给「上机探针 + 为何 QEMU 判不了」。

---

### D03 — gcc `power-domains` 给了 CX+MX 两条（binding 只许 1 条）

**1.1 诊断原文 + 为何不能纯 binding 修**
诊断：`clock-controller@100000 (qcom,sm8750-gcc): power-domains [[CX],[MX]] is too long (binding 只允许 1 个)`。
证据：`git show 41f5cbb1b:.../bindings/clock/qcom,sm8750-gcc.yaml` — `power-domains: items: - description: CX power domain`（单条）；pristine `sm8750.dtsi:666-681` 的 gcc **根本没有 power-domains**；CX+MX 是本地 payload 提交 `3a3f694f2`（"elden payload v2: downstream vk64 tree state"）加进 `sm8750.dtsi:670-671` 的 dtsi 级 delta（+552 行系列，非板文件）。
不能纯 binding 修的原因：驱动侧 `drivers/clk/qcom/gcc-sm8750.c`（pristine 现查 `grep rpmhpd|power_domain` = 0 命中）**不消费 PD**——把 binding 放宽到 2 条只是给文档化一个上游没有的投票；反向删 DT 侧 MX 则要回答「下游为什么投了 MX」——MX 挂着显示/GPU 级电压轨，GDSC 硬件控制（HW_CTRL）链路是否依赖这枚投票，只能实测，属设备窗。

**1.2 改法（DT 行）**
最小动作二选一（先做 A，B 备选）：
- **A**：`arch/arm64/boot/dts/qcom/sm8750.dtsi:670` 裁成 `power-domains = <&rpmhpd RPMHPD_CX>;`（回上游 binding 形状，pristine dtsi 甚至无此属性，最终形态可能是整行删）。
- **B**：若实测证明 MX 投票必需 → 走 `clk/qcom` 系列（binding + dtsi + 必要时驱动说明），性质 = SoC dtsi 层面改动，需先在 lore 上问 maintainer（gcc binding 现值是 maintainer 的裁决对象）。

**1.3 能不能机判**
合规半边可机判：`dtbs_check` 后 D03 行消失（run C 流程已证）。硬件半边**需上机**：QEMU `-M virt` 无 gcc/rpmhpd 节点。设备窗探针：改 A 后冷起，`dmesg | grep -Ei 'gcc|clk.*(fail|err)|pcie|ufs'`——GCC probe 失败会级联打挂 pcie/ufs/DispCC 的 parent 时钟；同时看 UFS 是否还挂载（无盘 = MX 裁多了）。

**1.4 风险**
裁错（MX 实际必需）：表现为 UFS/PCIE/GPU 时钟链 probe 失败，dmesg 关键字 `clk: failed to enable`、`ufs` timeout、极端时 **无根文件系统卡 boot**；显示侧 GDSC 失控（`mdss_gdsc` 相关）。回滚 = 还原 dtsi 一行。

---

### D15/D16 — `q6apm`/`q6apm-dais` 的 `iommus` 4 条（binding ≤2）——同一因，合并出节

**1.1 诊断原文 + 为何不能纯 binding 修**
诊断：`service@3 (qcom,q6apm): dais:iommus is too long` + `dais (qcom,q6apm-dais): iommus is too long`。
证据：板 `sm8750-lenovo-elden.dts:2705-2708` `&q6apmdai { iommus = <&apps_smmu 0x1001 0>, <&apps_smmu 0x1081 0>, <&apps_smmu 0x1041 0>, <&apps_smmu 0x1061 0>; }`，注释自述「Exact IDs avoid probing mask widths while preserving boot mappings」；上游 dtsi（pristine `sm8750.dtsi:2362-2366`）只给 2 条（`0x1001 0x80`, `0x1041 0x20`）；binding `qcom,q6apm-dai.yaml`（pristine）`maxItems: 2`。
不能纯 binding 修的原因：消费方不是 ASoC 驱动代码而是 **SMMU stream mapping**（`of_iommu_configure` → apps_smmu 侧建映射）；4 条是本地为绕 ADSP 音频 probe mask 宽度/保留固件流而写的。把 binding 放到 4 = 掩盖「这 4 条流到底哪几条真在用」的未证事实；裁到 2 = 可能砍掉 ADSP 音频仍在用的 stream ⇒ 只能实测定裁法。

**1.2 改法（DT 行）**
最小动作：板 `:2705-2708` 的 4 条覆盖**删掉**（回 dtsi 原生 2 条 `0x1001 0x80`/`0x1041 0x20`）上机验 ADSP 音频；若实机证明第 3/4 条流（`0x1081`/`0x1061`）必需 → 走 `sound/soc/qcom` 系列（binding `maxItems` 放宽 + dtsi 改 + 附实测 stream 证据），同时**删掉本地 `qcom,q6apm-dai.yaml` 的放宽补丁**（batch2 §1 D16 行已记 local-binding 掩盖）。

**1.3 能不能机判**
合规半边可机判（dtbs_check）。硬件半边**需上机**：ADSP 音频 SMMU 映射是 QEMU 无的拓扑（无 ADSP、无 apps_smmu）。设备窗探针：冷起后 `dmesg | grep -Ei 'q6apm|qcom,adsp|arm-smmu.*(fault|context)'`；然后放一段音频，`dmesg -w` 盯 `Unhandled context fault`（stream id 应落在 0x1001/0x1041 内）；音频出声 = 2 条够。

**1.4 风险**
裁错：音频播放/录音静音或 `q6apm` probe defer/fail；dmesg `qcom,q6apm-dais` 注册失败、`arm-smmu` context fault 打屏。不炸系统，可回滚。

---

### D28/D29 — mdss `/delete-property/ iommus` + 把 SMMU 附件挪到 DPU 子节点（重点展开）

**3.1 诊断原文 + 为何不能纯 binding 修**
诊断（两条）：`display-subsystem@ae00000 (mdss): 'iommus' is a required property（板 /delete-property/ 删掉）` + `display-controller@ae01000 (dpu): 'iommus' Unevaluated not allowed`。
证据链：
- 板 `sm8750-lenovo-elden.dts:2349-2358`：`&mdss { /delete-property/ iommus; }` + `&mdss_mdp { iommus = <&apps_smmu 0x800 0x2>; }`，注释自述「Keep the SMMU attachment on the DPU child **as in the authoritative DTB**」。
- 上游 binding（pristine 41f5cbb1b `mdss-common.yaml`）：`iommus` 在 mdss **required**（required 列表 :103）；DPU 侧 binding `unevaluatedProperties:false` 不收 `iommus`。
- **谁改的 / 证据在哪**：`git log -S 'Keep the SMMU attachment' -- .../sm8750-lenovo-elden.dts` → 唯一命中 `3a3f694f2`（"elden payload v2: downstream vk64 tree state + cambist upstream parity"）——即**从下游 vk64/作者工作 DT 整体搬运**的形态，m1-73 血统报告 `archive/20261219-reports-old/m1-73-dts-fix-catchup-20261013.md` §2.2 引用的 clean/base 同块代码已带该 `/delete-property/`，可证**不是本项目某轮有意论证后的决定，而是下游 DT 的既有形状随 payload 进来**。`PITFALLS/README.md` 现查**无**对应条目；`archive/20261219-reports-old/t82-dt-conformance-ledger-20261201.md` §4 是首个把它立为议题的报告。
- 为何不能纯 binding 修：消费面是 `of_dma_configure` 给 mdss master 设备建的 DMA/SMMU 附件（`drivers/gpu/drm/msm/msm_mdss.c` 现查无显式 iommu 调用，附件由 of/platform 层按 DT 的 `iommus` 建）。本地已把 `mdss-common.yaml` 改成「mdss 可不填 iommus、改 DPU 子节点 required」来消音（conformance 报告 §2.2/§6 C9）——这是 **local-binding 与上游 binding 直接对立**：上游 schema 认为 SMMU 附件属于 display-subsystem 父节点（master 的 DMA 映射、panel 之外所有 mdss 子设备的故障域归属），DPU 子节点不允许该属性。
- **上游看到这枚 patch 会被要求什么**（引 ledger 报告 §4，实查在飞系列无背书：`m8-mdss-v5` 是驱动面）：两条路都被挡——(a) 板文件带 `/delete-property/` + 与 binding 相反的注释，reviewer 直接要求「`iommus` 放回 mdss」或给出 SoC 级论证；(b) 想改 binding 让 DPU 持有 `iommus`，要动 `mdss-common.yaml` + DPU 多个 schema，并回答「为什么这颗 SoC 与 mdss 全家族相反」，且需附上机证据（SMMU 流 ID 命中/故障寄存器）。没有在飞系列替这枚板级决定背书。

**3.2 改法（DT 行；「两全写法」查证结果）**
- 最小动作（上游形状）：`&mdss` 删 `/delete-property/ iommus`、恢复/保留 `iommus = <&apps_smmu 0x800 0x2>`（dtsi `:3342` 原生就有，板文件可不写覆盖）；`&mdss_mdp` 删 `iommus` 覆盖与那行注释；**同时删本地 `mdss-common.yaml`/`sm8650-dpu.yaml` 两处放宽**（这半边是纯本地回退，可机判）。
- **「两全」写法是否存在——查证结论**：
  - 「两个节点都声明」：schema 上**必然仍违**——mdss required `iommus` 可满足，但 DPU 侧 `unevaluatedProperties:false` 下多一条照样报 unevaluated（正是 D29 本身）；driver 侧父子各挂一次 SMMU 附件的语义无先例支撑。**未证不可行**（schema 反证成立，驱动语义未验）。
  - 「用 `iommus` + `interconnects` 区分」：`interconnects` 是带宽投票面，与 SMMU 附件（`iommus`）在 binding 语义里正交，不构成区分手段。本轮 `grep` 上游 mdss/dpu binding 与 lore 检索**未见任何**「同一附件父子双声明」或「以 interconnects 替代 iommus」的先例/讨论 → **未证，不编**。
  - 结论：短中期唯一成立形状 = **改回上游形状 + 上机复验**；长期若实测证明 vendor DTB 的「挂 DPU」才是硬件事实（例如 master 挂附件反而在亮屏路径引入多余 SMMU 映射），那是独立 SoC dtsi+binding 系列议题，须拿流 ID 实测证据与 msm 维护者谈，不属于板文件补丁。

**3.3 能不能机判**
合规半边可机判：回退本地 binding 放宽 + DT 改回后 `dtbs_check` → D28/D29 两条消失。硬件半边**需上机**：SMMU 附件挪动改 attach 时机与故障域，QEMU 无 mdss/apps_smmu。设备窗探针：改后**冷起**（warm 复位会粘 Q28 坏态，`PITFALLS #166`），`dmesg | grep -Ei 'msm|dpu|mdss|arm-smmu'`——判据 = DRM 绑定成功（`[drm] msm_dpu`/panel probe 完成、fbcon 出字）、**无** `arm-smmu ... Unhandled context fault`（尤其 stream 0x800）、无 `msm-mdss` probe 失败；另验 DP（板注释里 DP0 依赖 msm_drm_bind 成功）。

**3.4 风险**
改错（附件挂回 mdss 后显示链断）：**黑屏**/`msm_drm_bind` 失败 dmesg `-517` defer 打环、`arm-smmu` context fault stream 0x800、或 ABL splash 交接后 fbcon 绑死 fb（m1-73 §2.1 记录的同族故障）。属「不亮屏可回滚」级，但复验必须含 ABL→kernel 全链，不只是 warm kexec。

---

### D37 — `apps_smmu` 的 `qcom,preserve-boot-mappings`

**1.1 诊断原文 + 为何不能纯 binding 修**
诊断：`iommu@15000000 (apps_smmu): 'qcom,preserve-boot-mappings' 不匹配任何 regex`。
证据：板 `sm8750-lenovo-elden.dts:3133`；pristine 现查 **binding（`arm,smmu.yaml`）与驱动（`arm-smmu.c`）双 0 命中**——属性定义与读取逻辑（`of_property_read_bool(..., "qcom,preserve-boot-mappings")`，本地 `arm-smmu.c:2126`）都是本地 payload `3a3f694f2` 带入的私有 ABI。
不能纯 binding 修的原因：这不是「binding 落后于驱动」型（上游有驱动读、缺声明），而是**上游根本没有这个语义**——主线 arm-smmu 驱动 probe 时按自己的规则建 stream mapping，不保留固件已建映射。给属性补 binding = 文档化一个上游没有的架构行为，reviewer 第一问就是「驱动在哪读」→ 答案「只有我们树里的补丁」，必被拒；正确路径是先论证「固件已建映射必须保留（WiFi/modem 在 ABL 阶段已用 DMA）」这条架构主张，属 arm-smmu 维护者的架构讨论，不是 binding 行。

**1.2 改法（DT 行）**
不删（删了改 runtime 行为，见风险）。两条并行：① 台账维持 `fix-dts + 需设备窗`；② 若要上游化，先起 **`iommu/arm-smmu` 驱动+binding 联合系列**（驱动补丁 + `arm,smmu.yaml` 声明 + 「固件映射保留」论证，可参照历史上类似 vendor 语义进 `arm,smmu.yaml` 的先例再查），DT 侧行本身不动。设备窗最小动作 = 只观测不动：确认现状下 WiFi/modem 存活确实依赖该行为（给未来系列攒证据）。

**1.3 能不能机判**
合规半边可机判（dtbs_check 报该行）。行为半边**需上机**：QEMU 无 apps_smmu、无 WiFi/modem。设备窗探针（对照实验，一次改动两轮冷起）：改后看 `dmesg | grep -Ei 'ath12k|mhi|modem|arm-smmu.*(fault|global)'`——预期故障面 = WiFi 固件加载后首个 DMA 即 global fault、`mhi` 通道超时；并存两轮（有/无属性）各取 dmesg diff 即机判化该属性的**存活面**。

**1.4 风险**
删除后的可观测故障：WiFi 不起（`ath12k` probe fail / firmware crash）、modem 死（`mhi` `EE` 状态机卡、`qcom,q6v5` 超时），dmesg 关键字 `arm-smmu 15000000.iommu: Global fault`。不炸系统，可回滚一行。

---

### D41 — `pmic-glink` 的 `qcom,battery-current-inverted`

**1.1 诊断原文 + 为何不能纯 binding 修**
诊断：`pmic-glink: 'qcom,battery-current-inverted' 不匹配任何 regex`。
证据：板 `sm8750-lenovo-elden.dts:1294`；pristine 现查 binding（`qcom,pmic-glink.yaml`）与驱动（`qcom_battmgr.c`）双 0 命中；属性定义与读取（本地 `drivers/power/supply/qcom_battmgr.c:1772`）同为本地 payload 带入。
不能纯 binding 修的原因：上游 battmgr ABI 里没有「电流符号反转」这个概念——这枚板（或其 battmgr 固件版本）上报的电流符号与上游解析约定相反，本地用属性翻转。补 binding = 给上游文档化一个「我们固件和你们约定相反」的 per-board 开关，需要先回答「为什么同 compatible（`qcom,sm8550-pmic-glink` 兼容串）下别的板不用翻转」——大概率答案是「上游 battmgr 解析按某代 ABI 写死，本板固件是另一代」，那是要和 `soc/qcom` 维护者谈 battmgr ABI 的事，且主张必须附上机电流实测。

**1.2 改法（DT 行）**
不删。设备窗最小动作 = 一次性取证：上机记录充电/放电两态 `cat /sys/class/power_supply/battery/current_now`（与 `pmic-glink` 侧对账），坐实「符号确实反」；上游化路径 = **`power/supply` 驱动+binding 联合系列**（`qcom_battmgr.c` 补丁 + `qcom,pmic-glink.yaml` 声明 + 固件 ABI 差异论证），DT 侧行不动。

**1.3 能不能机判**
合规半边可机判。行为半边**需上机**：QEMU 无 pmic-glink/电量计。设备窗探针：插/拔线各测一次 `current_now` 符号 + GUI 电量方向是否与实际一致；删属性后的故障形态 = **电量百分比对充电方向显示反了**（越充越少），dmesg 本身可能安静——所以探针必须看 sysfs/用户态，不是只看 dmesg。

**1.4 风险**
删除后的故障是**静默错读**：电流符号反 → 电量估算/充电策略错（可能过充保护不触发方向搞反）。比 D37 更「不炸但错」，回滚同样一行。

---

## 6. 总表

| id | 改法 | 可机判? | 探针命令或设备窗动作 | 预估 |
|---|---|---|---|---|
| D03 | dtsi `:670` 裁 `power-domains` 到仅 CX（或整行删，回 pristine 形状） | 合规半边可（dtbs_check）；行为需上机 | 冷起 `dmesg \| grep -Ei 'gcc\|clk.*(fail\|err)\|pcie\|ufs'`；UFS 挂载成功 = 裁对 | 0.5 d（改动 5 min + 上机 1 轮） |
| D15/D16 | 板 `:2705-2708` 4 条 iommus 删覆盖（回 dtsi 2 条）；必要时另立 sound 系列 | 合规半边可；行为需上机 | 冷起 + 放音频，`dmesg -w` 盯 `arm-smmu.*context fault` 与 q6apm probe | 0.5 d |
| D28/D29 | 板 `:2349-2358` 改回上游形状（iommus 归 mdss，删 DPU 覆盖与注释）+ **删本地 mdss-common/sm8650-dpu 放宽** | 合规半边可；行为需上机（SMMU/显示面 QEMU 判不了） | **冷起**（非 warm）：`dmesg \| grep -Ei 'msm\|dpu\|mdss\|arm-smmu'`，判据 = fbcon 出字 + 无 stream 0x800 fault；含 ABL 全链 | 1 d（含 DP 复验） |
| D37 | DT 行不动；台账挂起；上游化需先立 arm-smmu 驱动+binding 联合系列 | 合规半边可；行为需上机 | 两轮冷起对照（有/无属性）diff `dmesg \| grep -Ei 'ath12k\|mhi\|arm-smmu.*Global'` | 0.5 d 观测 + 系列另计 |
| D41 | DT 行不动；上机取证电流符号；上游化走 power/supply 联合系列 | 合规半边可；行为需上机 | 插/拔线测 `current_now` 符号 + GUI 电量方向 | 0.3 d 取证 |
| （合计） | 7 条 fix-dts | 均无 QEMU 判据面（`-M virt` 自产 DT，无本板 SoC 节点） | 上机窗 ≈ 3–4 冷起轮 | ≈ 2.5–3 人日 |

## 7. 收尾状态与残留风险

- 自证：`grep -c '^### D'` 本文件 = 5 个条目节（D03 / D15+D16 / D28+D29 / D37 / D41），覆盖台账全部 7 条 fix-dts，每节含四段（诊断+binding 不可修因 / 改法 / 机判性 / 风险）。
- 唯一写入 = 本文件；`git status --porcelain` 本轮只应新增本报告（另有一条 `.pi/plans/2026-12-01-…md` 的 M 为本轮开工前已存在的脏态，非本报告所改，未动）。未 commit；build-slot 未占用（纯只读取证，无构建）。
- 残留风险：
  1. D28/D29 的「两全写法不存在」结论中，`interconnects` 替代路径标**未证**——若 reviewer/后续轮找到先例，改法要重写。
  2. D03 的「pristine dtsi 无 power-domains 但 pristine binding required」这一表观矛盾未深挖（可能是主线 dtsi 与 binding 版本错位），裁法 A 落地前应先在主线 latest next 复核 gcc binding 现值。
  3. 任务口径的「8 条」与台账现值「7 条」的差异已在 §0 记录；若上游后续把某条 wontfix/upstream-dep 改判 fix-dts，本报告需增补。
