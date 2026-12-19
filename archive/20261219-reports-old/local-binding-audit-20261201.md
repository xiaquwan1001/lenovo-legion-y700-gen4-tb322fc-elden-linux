# 本地 binding 改动/新增逐文件「能不能丢」审计（elden / 2026-12-01）

> 轮次：2026-12-01 · 只读审计（唯一写入 = 本文件）。不改日常线树、不改脚本、不 commit、不碰设备。
> 权威清单 = `scripts/gate-board-dts-pure-upstream.sh` 的两个数组：`LOCAL_MODIFIED_BINDINGS` **18 个** + `LOCAL_ADDED_BINDINGS` **6 个** = **24 个文件**。
> （任务背景写的「23 改 + 6 增」沿用了 `archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md` §0 的旧口径；gate 脚本注释已指出该报告的 23 与实测不符，本树实测 = `git diff --name-status 41f5cbb1b HEAD -- Documentation/devicetree/bindings` = **6 A + 18 M**，以 gate 数组的 24 个为准。）
>
> 诊断台账 id：本文用 **C01–C45**，按 run C 日志（`/tmp/dtcon/dtbs-check-C.log`，`grep -c '^arch/.*\.dtb: '` = 45）出现顺序编号，逐条全文见附录 A。
> 驱动依赖判定 = 在日常线树 `build/replay-20261129/pristine-7.3.6` 内 `git grep` 现查（附录 B）。
> 一个通用事实（影响所有第 5 点）：binding YAML **只参与 dtbs_check / dt_binding_check 校验，不参与内核构建产物，也不被运行时读取**。所以「丢」任何一个文件：构建照常成功、上机行为零变化、唯一影响是纯上游 schema 诊断数从 1 涨回去。功能风险只存在于「丢了之后没人再催我们把对应 DT/驱动上游化」这一条。

## 0. 总表

| # | 文件（bindings/ 下） | 改动类型 | 结论 | 丢后回诊断（id × 条） | 重开条件 |
|---|---|---|---|---|---|
| 1 | `arm/qcom.yaml` | M +1 行 | **upstream-now** | C01,C02 ×2 | 无（v10 已投，`elden-dts-v10-20261126`） |
| 2 | `clock/qcom,sm8750-gcc.yaml` | M +2 | **with-driver** | C03 ×1 | sm8750 SoC dtsi/clock 系列（gcc 双 PD 是硬件事实） |
| 3 | `display/msm/mdss-common.yaml` | M +12/−1 | **keep-local** | C28,C29 ×2 | `m8-mdss-v5-20261114` 评审结局（iommus 挂 DPU 要么上游接受、要么板级改回） |
| 4 | `display/msm/qcom,sm8650-dpu.yaml` | M +3 | **keep-local**（与 #3 同进退） | C29（与 #3 共担，计 1 次不可重复） | 同 #3 |
| 5 | `input/awinic,aw86927.yaml` | M +22/−3 | **with-driver** | C11,C12,C13,C14 ×4 | `aw86927-20261027` / `haptics-v3-20261118` 合入 |
| 6 | `iommu/arm,smmu.yaml` | M +8 | **keep-local** | C37 ×1 | arm-smmu `preserve-boot-mappings` 驱动+binding 系列立项（现在没有在飞系列） |
| 7 | `leds/qcom,spmi-flash-led.yaml` | M +29 | **keep-local** | C34,C35 ×2 | leds-qcom-flash 电池约束三属性系列立项 |
| 8 | `net/bluetooth/qcom,wcn7850-bt.yaml` | M +2/−1 | **keep-local** | C07 ×1 | WCN7861 BT 驱动系列立项（m3-6 只覆盖 PMU，BT 无系列） |
| 9 | `net/wireless/qcom,ath12k.yaml` | M +9 | **keep-local** | C39 ×1 | ath12k `pci17cb,110e` + `qcom,msi-iova` 系列立项（无系列；且注意 `msi-iova` 现无驱动读取，见 §1.9 风险） |
| 10 | `pci/qcom,pcie-sm8550.yaml` | M +3 | **drop** | C38 ×1 | 无需重开：改 DT 用 binding 允许的供电名（§5 A P0 已列） |
| 11 | `phy/nxp,ptn3222.yaml` | M +13 | **keep-local** | C09,C10 ×2 | 与 phy 维护者论证 `qcom,param-override-seq-c1` 通用性；论证失败则降级为驱动内置表再删 |
| 12 | `phy/qcom,dsi-phy-7nm.yaml` | M +9 | **with-driver** | C30,C31,C32,C33 ×4 | `m6-dsi-phy-v3-20261126` 结局；若上游拒收转「不可上游化」候选 |
| 13 | `regulator/qcom,qca6390-pmu.yaml` | M +50 | **with-driver** | C42,C43,C44,C45 ×4 | `m3-6-2026-10-13`（PMU binding+驱动）合入 |
| 14 | `soc/qcom/qcom,pmic-glink.yaml` | M +6 | **keep-local** | C41 ×1 | qcom_battmgr 电流符号反转系列立项（或裁决改固件侧语义后删属性） |
| 15 | `sound/awinic,aw88395.yaml` | M +11 | **with-driver** | C04,C05 ×2 | `aw88461-20261201-v3`（已投，patchwork 15039558/15039559） |
| 16 | `sound/qcom,q6apm-dai.yaml` | M +1/−1 | **with-driver** | C15,C16 ×2 | sm8750 音频/SoC dtsi 系列（dais 4 个 iommus 是 DT 事实，binding 太窄） |
| 17 | `sound/qcom,sm8250.yaml` | M +4 | **with-driver** | C40 ×1 | sndcard `widgets` 键随 sm8750 声卡系列投（`sound/soc/qcom/common.c` 在解析它） |
| 18 | `usb/snps,dwc3-common.yaml` | M +63/−1 | **with-driver** | C17,C18,C19,C20,C21 ×5 | `dwc3-v17-20261130`（usb-psy-name）+ 双连接器 `port-select-gpios` 框架需另投 |
| 19 | `input/touchscreen/novatek,nt36536-ts.yaml` | A +69 | **keep-local**（系列合入即删，否则与上游 `nvt-ts.yaml` 双 schema 冲突） | C08 ×1 | `nt36536-ts-20261201`（6 枚）合入 |
| 20 | `media/i2c/galaxycore,gc08a8.yaml` | A +117 | **with-driver** | C26 ×1 | `m4-camss-*` 系列 |
| 21 | `media/i2c/giantec,gt9764.yaml` | A +71 | **with-driver** | C22,C23,C24 ×3 | `m4-camss-*` 系列（含 `giantec,aac-*` 裸字节属性定类型） |
| 22 | `media/i2c/samsung,s5kjns.yaml` | A +120 | **with-driver** | C25 ×1 | `m4-camss-*` 系列 |
| 23 | `media/qcom,sm8750-camss.yaml` | A +435 | **with-driver** | C27 ×1 | `m4-camss-*` 系列 |
| 24 | `regulator/willsemi,wl2868c.yaml` | A +67 | **keep-local**（7.5 基线后换上游原件，即转 drop） | C06 ×1 | 主线 `next-20261125` 已收 ⇒ 7.5 合并窗口；rebase 到 7.5 即删本地件 |

结论分布：upstream-now 1 / with-driver 10 / keep-local 8 / drop 1（#4 计入 keep-local）。
**若 24 个全丢：run C 从 1 回到 45** —— 其中 44 条（C01–C45 除 C36）由这 24 个文件在 run A 里兜住（逐条归属见各小节与总表），**C36（tnoc `arm,primecell-periphid`）不属于任何一个文件**，它本来就在 run A 里（run A 唯一那条），即「全丢」后 = C36 原有 + 44 条回归 = 45。此数为台账逐条计数，不是拍。

---

## 1. 逐文件小节

### 1. `Documentation/devicetree/bindings/arm/qcom.yaml` — upstream-now
- **改了什么**：1 个 hunk——sm8750 板 compatible enum 加 `lenovo,elden` 一行。
- **为什么改**：真缺口——上游 qcom.yaml 只有 `sm8750-mtp/qrd`，本板 `lenovo,elden` 无法过根节点校验。
- **丢了会怎样**：C01（根 compatible `'oneOf' conditional failed`）+ C02（`failed to match any schema`）共 2 条回归。无功能风险（根节点不受驱动 schema 约束）。
- **丢后日常线**：构建/上机无影响；仅纯上游门红 +2。
- **结论**：upstream-now。binding 行已随 `elden-dts-v10-20261126` 2/2 投出，等合入后本地 delta 自然消失。

### 2. `Documentation/devicetree/bindings/clock/qcom,sm8750-gcc.yaml` — with-driver
- **改了什么**：1 个 hunk——`power-domains` 加 `minItems:1` 并补第二个 item（MX power domain）。
- **为什么改**：真缺陷——本板 gcc 节点按硬件事实给 2 个 PD（CX+MX），上游 binding 只允许 1。
- **丢了会怎样**：C03（`power-domains … is too long`）1 条回归。无功能风险（纯 schema）。
- **丢后日常线**：无构建/上机影响。
- **结论**：with-driver——binding 放宽正确，但要随 sm8750 SoC（clock/dtsi）系列投，单投 binding 没有意义。

### 3. `Documentation/devicetree/bindings/display/msm/mdss-common.yaml` — keep-local
- **改了什么**：2 个 hunk——① 新增 allOf「mdss 无 iommus ⇒ `display-controller@` 必须有 iommus」；② 把 `iommus` 从 mdss 必填表删掉。
- **为什么改**：板级硬件/固件事实与上游 binding 直接对立——本板 SMMU 挂在 DPU 子节点（板 L2349-2358 有注释），上游要求挂 mdss。
- **丢了会怎样**：C28（`mdss: 'iommus' is a required property`）+ C29（`dpu: Unevaluated … 'iommus'`）2 条回归。功能风险为零（schema 层），但**策略风险真实**：这是 §5 C 列的「需实测证据与 msm 维护者讨论」项。
- **丢后日常线**：无构建/上机影响；display 驱动运行不读 binding。
- **结论**：keep-local。重开条件 = `m8-mdss-v5-20261114` 评审结局：上游接受挂 DPU 则转 with-driver 投出；拒绝则板级改回 mdss 并上机复验，本 delta 删除。

### 4. `Documentation/devicetree/bindings/display/msm/qcom,sm8650-dpu.yaml` — keep-local（与 #3 同进退）
- **改了什么**：1 个 hunk——给 dpu 节点补 `iommus: maxItems:1` 属性声明。
- **为什么改**：#3 的另一半——iommus 挪到 DPU 后 dpu schema 得允许它。
- **丢了会怎样**：C29（与 #3 共担同一条诊断；计数只算一次）。
- **丢后日常线**：同 #3。
- **结论**：keep-local，重开条件同 #3。

### 5. `Documentation/devicetree/bindings/input/awinic,aw86927.yaml` — with-driver
- **改了什么**：3 个 hunk——① compatible 从 const 放宽为 enum 加 `awinic,aw86937`；② 新增 `firmware-name` 与 `awinic,ram-waveform-index`（uint32，1–127）两个属性；③ 新增 allOf「aw86937 必填 firmware-name」。
- **为什么改**：本板触觉芯片是 aw86937，上游 enum 只到 aw86938；`awinic,ram-waveform-index` 是本地驱动（`drivers/input/misc/aw86927.c`，已现查在读）需要的新属性。
- **丢了会怎样**：C11/C13（两个 haptic 节点 `failed to match any schema`）+ C12/C14（`ram-waveform-index` 裸字节类型错）共 4 条。无运行时风险。
- **丢后日常线**：无影响。
- **结论**：with-driver——`aw86927-20261027` 系列已带 AW86937 + 该属性在飞，等合入。

### 6. `Documentation/devicetree/bindings/iommu/arm,smmu.yaml` — keep-local
- **改了什么**：1 个 hunk——新增布尔属性 `qcom,preserve-boot-mappings`（固件留下的活跃 DMA 映射不重置 SMMU）。
- **为什么改**：本地 `drivers/iommu/arm/arm-smmu/arm-smmu.c:2126` 在读它（已现查）；属新私有 ABI，主线 binding/驱动都没有。
- **丢了会怎样**：C37（apps_smmu `'qcom,preserve-boot-mappings' does not match any of the regexes`）1 条回归。
- **丢后日常线**：构建/上机无影响；**但删 DT 属性会有功能风险**（固件映射会被重置）——本文只删 binding 不动 DT，所以无风险，只是失去「该催上游」的信号。
- **结论**：keep-local。重开条件 = arm-smmu preserve 系列立项（binding + `Documentation/ABI` + 驱动行为论证一起投）；立项前白名单。

### 7. `Documentation/devicetree/bindings/leds/qcom,spmi-flash-led.yaml` — keep-local
- **改了什么**：1 个 hunk——新增 `power-supplies`、`qcom,battery-current-limit-microamp`、`qcom,battery-voltage-min-microvolt` 三属性 + if/dependentRequired 联动必填。
- **为什么改**：本地 `drivers/leds/flash/leds-qcom-flash.c` 在读后两个属性（已现查）；闪光时电池放电约束是真实功能，主线无。
- **丢了会怎样**：C34/C35（`led-controller@ee00` 三个属性不匹配 regex，两条诊断同节点）2 条回归。
- **丢后日常线**：无构建/上机影响。
- **结论**：keep-local。重开条件 = leds-qcom-flash 电池约束系列立项（属性语义已写得可评审，随驱动投）。

### 8. `Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.yaml` — keep-local
- **改了什么**：2 个 hunk——title 加 WCN7861、compatible enum 加 `qcom,wcn7861-bt`。
- **为什么改**：本板 BT 是 wcn7861；主线无此 compatible 也无驱动支持。
- **丢了会怎样**：C07（`bluetooth: failed to match any schema`）1 条回归。
- **丢后日常线**：无影响；BT 本来就还没被驱动支持（`btqca/hci_qca` 无 7861）。
- **结论**：keep-local。重开条件 = WCN7861 BT 驱动系列立项（§5 B P2 已列「BT 无系列，需立项」）。

### 9. `Documentation/devicetree/bindings/net/wireless/qcom,ath12k.yaml` — keep-local
- **改了什么**：2 个 hunk——① 新增 `qcom,msi-iova`（uint64，firmware 固定 MSI 门铃地址）；② compatible enum 加 `pci17cb,110e`（Peach v2）。
- **为什么改**：本板 WiFi ID 是 110e，主线 ath12k 不认识；`qcom,msi-iova` 记录固件要求的门铃地址。
- **丢了会怎样**：C39（`wifi@0: qcom,msi-iova` 裸字节类型错）1 条回归。
- **丢后日常线**：无影响。
- **风险注记**：`git grep msi-iova -- drivers` = 空——**现树没有任何驱动读它**。若它是固件硬约束（未验证），则丢 binding 不影响；若根本没人消费，立项时应连 DT 一起裁决删。
- **结论**：keep-local。重开条件 = ath12k 110e + msi-iova 系列立项（当前无系列）。

### 10. `Documentation/devicetree/bindings/pci/qcom,pcie-sm8550.yaml` — drop
- **改了什么**：1 个 hunk——新增 `vdda-supply`（"Core analog power supply"）。
- **为什么改**：纯为让 dtbs_check 闭嘴——板 L2470 用了 `vdda-supply`，上游 qcom,pcie-sm8550.yaml 允许的是 `vddpcie0p9/1p8`、`vddpe-3v3` 等命名。这是**DT 写错名**，不是 binding 缺口。
- **丢了会怎样**：C38（`pcie@1c00000: Unevaluated … 'vdda-supply'`）1 条回归——这正是我们想要的「诚实红」。
- **丢后日常线**：无构建/上机影响（供电属性名不影响 dtb 语义与驱动 probe？**需核实**：若 pcie 驱动按 `vdda` 名 `devm_regulator_get`，改 DT 名会导致 probe 失败——所以正确路径是先 `grep drivers/pci/controller/dwc/pcie-qcom.c` 确认驱动读取名，再改 DT；只删 binding 不改 DT 则零风险）。
- **结论**：drop（§5 A P0 已列：改 DT 用 binding 允许的名字）。本 delta 不该存在。

### 11. `Documentation/devicetree/bindings/phy/nxp,ptn3222.yaml` — keep-local
- **改了什么**：1 个 hunk——新增 `qcom,param-override-seq-c1`（uint32-matrix，≤4 对「值+寄存器」）。
- **为什么改**：本地 `drivers/phy/phy-nxp-ptn3222.c` 在读它（已现查）；eUSB2 redriver 的 vendor 电气时序，继承自高通 boot firmware。
- **丢了会怎样**：C09（不匹配 regex）+ C10（裸字节类型错）2 条回归。
- **丢后日常线**：无影响。
- **结论**：keep-local。重开条件 = 与 phy 维护者论证该序列的通用性；论证失败则把序列降级为驱动内置表并删 DT 属性（§5 C 已列）。

### 12. `Documentation/devicetree/bindings/phy/qcom,dsi-phy-7nm.yaml` — with-driver
- **改了什么**：1 个 hunk——新增 `qcom,cphy-timing-ctrl`（uint8-array，固定 14 字节）。
- **为什么改**：本地 `drivers/gpu/drm/msm/dsi/phy/dsi_phy.c` 在读它（已现查）；C-PHY 时序寄存器 0–13 的板级精调值，通用时序计算器覆盖不了。
- **丢了会怎样**：C30/C32（两颗 3nm DSI phy `Unevaluated … 'qcom,cphy-timing-ctrl'`）+ C31/C33（裸字节类型错）共 4 条。
- **丢后日常线**：无影响。
- **结论**：with-driver——随 `m6-dsi-phy-v3-20261126` 投；若上游拒收转「不可上游化」候选（降级驱动内置表）。

### 13. `Documentation/devicetree/bindings/regulator/qcom,qca6390-pmu.yaml` — with-driver
- **改了什么**：2 个 hunk——① compatible 加 `qcom,wcn7861-pmu` + 新增 4 个属性（`qcom,qmp` phandle、`qcom,pdc-init-table`/`qcom,vreg-pdc-map`/`qcom,pmu-vreg-map` string-array）；② 新增 allOf：wcn7861-pmu 时 8 个属性必填。
- **为什么改**：本板 WiFi/BT 供电 PMU 是 wcn7861；4 个属性是 PDC/OL-CPR 电压投票的新 firmware↔OS 契约，本地 `drivers/power/sequencing/pwrseq-qcom-wcn.c` 三个都在读（已现查）。
- **丢了会怎样**：C42（`/wcn7861-pmu: failed to match any schema`）+ C43/C44/C45（三个 string-array 裸字节类型错）共 4 条。
- **丢后日常线**：无影响。
- **结论**：with-driver——`m3-6-2026-10-13`（binding+驱动）在飞；另按 §3.1 建议补 `Documentation/ABI/testing` 条目。

### 14. `Documentation/devicetree/bindings/soc/qcom/qcom,pmic-glink.yaml` — keep-local
- **改了什么**：1 个 hunk——新增布尔属性 `qcom,battery-current-inverted`（固件充电报负电流，与 power supply 约定相反）。
- **为什么改**：本地 `drivers/power/supply/qcom_battmgr.c:1772` 在读它（已现查）；本机固件行为与主线约定相反，主线无此属性。
- **丢了会怎样**：C41（`pmic-glink` 不匹配 regex）1 条回归。
- **丢后日常线**：无影响（只要不删 DT 属性；删了会电流符号错，电量/充电显示全反）。
- **结论**：keep-local。重开条件 = qcom_battmgr 符号反转系列立项（或裁决用别的语义表达后删属性）。

### 15. `Documentation/devicetree/bindings/sound/awinic,aw88395.yaml` — with-driver
- **改了什么**：2 个 hunk——① compatible enum 加 `awinic,aw88461`；② 新增 allOf：aw88461 必填 `reset-gpios`/`firmware-name` 且禁 `awinic,sync-flag`。
- **为什么改**：本板功放是 aw88461，主线 binding/驱动都没有；`aw88461-20261201-v3` 已投（patchwork 15039558/15039559）。
- **丢了会怎样**：C04/C05（两个 amplifier 节点 `failed to match any schema`）2 条回归。无新增私有属性，上游阻力应最小。
- **丢后日常线**：无影响。
- **结论**：with-driver，等 v3 合入。

### 16. `Documentation/devicetree/bindings/sound/qcom,q6apm-dai.yaml` — with-driver
- **改了什么**：1 个 hunk——`iommus` maxItems 2→4。
- **为什么改**：本板 dais 节点按硬件给 4 个 SMMU 映射（C15/C16 的日志里 4 组 iommus 是 DT 事实），上游 binding 太窄。
- **丢了会怎样**：C15（`service@3: dais:iommus is too long`）+ C16（`dais: iommus is too long`）2 条回归。
- **丢后日常线**：无影响。
- **结论**：with-driver——随 sm8750 音频/SoC dtsi 系列投；注意父层 `qcom,q6apm.yaml` 本身未改（本文件改了就够闭嘴，说明上游只需这一处放宽）。

### 17. `Documentation/devicetree/bindings/sound/qcom,sm8250.yaml` — with-driver
- **改了什么**：1 个 hunk——新增 `widgets`（non-unique-string-array）。
- **为什么改**：`sound/soc/qcom/common.c` 在解析 `widgets`（已现查）；这是 ASoC 既有惯例（simple-card 同名键），上游 sndcard binding 未声明。
- **丢了会怎样**：C40（`sound: 'widgets' does not match any of the regexes`）1 条回归。
- **丢后日常线**：无影响。
- **结论**：with-driver——随 sm8750 声卡系列投；备选方案 = 改 `*-dai-link` 风格（§5 A P2）。

### 18. `Documentation/devicetree/bindings/usb/snps,dwc3-common.yaml` — with-driver
- **改了什么**：4 个 hunk——① 新增 `$defs/hs-port`（endpoint 允许 `usb-role-switch` + `mux-state` 0/1）；② 新增 if：有 `port-select-gpios` ⇒ 必须有 role-switch/ports/dr_mode=otg、port@0 与 port@2 各带 endpoint；③ 新增属性 `usb-psy-name`（string）与 `port-select-gpios`；④ ports 里 port@0 换用 hs-port 定义、新增 port@2（备用连接器），并删文件尾一空行。
- **为什么改**：本机**双 USB-C 连接器共享 HS 数据总线**（硬件事实，驱动按 `port-select-gpios` 切换）；`usb-psy-name` 被 `drivers/usb/dwc3/core.c:2339` 读取（已现查）但主线 binding 没有。
- **丢了会怎样**：C17（usb-psy-name 类型错）+ C18（endpoint unevaluated）+ C19（usb 节点 19 个属性整体 unevaluated）+ C20/C21（两个 endpoint 的 mux-state 类型错）共 5 条——是所有文件里回诊断最多的一个。
- **丢后日常线**：无影响。
- **结论**：with-driver——`usb-psy-name` 随 `dwc3-v17-20261130` 在飞；`port-select-gpios`/双连接器框架是独立的新契约，需单独立项投（这是本清单里最大的自造面，值得优先审）。

### 19. `Documentation/devicetree/bindings/input/touchscreen/novatek,nt36536-ts.yaml` — keep-local（合入即删）
- **改了什么**：新增整文件（69 行）：SPI 触屏 `novatek,nt36536-ts`，compatible/reg/interrupts/firmware-name/spi-max-frequency。
- **为什么改**：主线 `novatek,nvt-ts.yaml` 无 nt36536-ts 也无 SPI 传输方式；但 `nt36536-ts-20261201`（6 枚）在飞，且上游方案会改 `nvt-ts.yaml` 本体——**本地件将来与上游双 schema 冲突**（§3.1 明确「必须删掉」）。
- **丢了会怎样**：C08（`touchscreen@0: failed to match any schema`）1 条回归。
- **丢后日常线**：无影响。
- **结论**：keep-local，重开条件 = 系列合入即删本地件并 rebase。

### 20. `Documentation/devicetree/bindings/media/i2c/galaxycore,gc08a8.yaml` — with-driver
- **改了什么**：新增整文件（117 行）：GC08A8 8M CSI-2 sensor（clocks/三 supply/reset/port）。
- **为什么改**：前摄芯片主线无 schema 无驱动；属 `m4-camss-*` 相机组合系列。
- **丢了会怎样**：C26（`camera@31: failed to match any schema`）1 条回归。
- **丢后日常线**：无影响。
- **结论**：with-driver，随 `m4-camss-*`。

### 21. `Documentation/devicetree/bindings/media/i2c/giantec,gt9764.yaml` — with-driver
- **改了什么**：新增整文件（71 行）：GT9764 VCM，含私有属性 `giantec,aac-mode`/`giantec,aac-timing`。
- **为什么改**：主线无；本地 `drivers/media/i2c/gt9764.c` 在读这两个属性（已现查）。**注意**：这两个属性在 run C 里报「裸字节类型错」（C23/C24），即本地 yaml 虽有声明但类型引用未过（schema 缺 `$ref` 类型的声明路径）——投上游前要修成带 `$ref: uint32`。
- **丢了会怎样**：C22（no schema）+ C23/C24（类型错）共 3 条。
- **丢后日常线**：无影响。
- **结论**：with-driver，随 `m4-camss-*`；重开条件含「先把 aac-* 类型声明修对」。

### 22. `Documentation/devicetree/bindings/media/i2c/samsung,s5kjns.yaml` — with-driver
- **改了什么**：新增整文件（120 行）：S5KJNS sensor，标准 sensor 属性集（clocks/supply/lens-focus/flash-leds/port）。
- **为什么改**：主线无；属 `m4-camss-*`。
- **丢了会怎样**：C25（`camera@56: failed to match any schema`）1 条回归。
- **丢后日常线**：无影响。
- **结论**：with-driver。

### 23. `Documentation/devicetree/bindings/media/qcom,sm8750-camss.yaml` — with-driver
- **改了什么**：新增整文件（435 行）：SM8750 CAMSS（6 csiphy + 5 csid + 3 csitpg + 5 vfe 的 reg/clock/中断全表）。
- **为什么改**：主线 camss 无 sm8750 compatible；属 `m4-camss-*` 系列本体。
- **丢了会怎样**：C27（`isp@ad27000: failed to match any schema`）1 条回归。
- **丢后日常线**：无影响。
- **结论**：with-driver——注意此文件体量最大且要进 media 子系统评审，是相机线的门面件。

### 24. `Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml` — keep-local（7.5 后转 drop）
- **改了什么**：新增整文件（67 行）：WL2868C 相机 PMIC（vin12/34/5/6/7-supply + regulators 子节点）。
- **为什么改**：立项时主线没有；**主线 `next-20261125` 已收**（§1 #16），7.5 合并窗口即有上游原件。
- **丢了会怎样**：C06（`pmic@2f: failed to match any schema`）1 条回归。
- **丢后日常线**：无影响；rebase 到 7.5 后本地件是纯冗余。
- **结论**：keep-local（临时），重开条件 = 日常线基线 ≥ 7.5 时删本地件换上游原件，结论转为 drop。

---

## 2. 可丢优先级列表（「丢」= 只删 binding delta，不动 DT/驱动）

1. **`pci/qcom,pcie-sm8550.yaml`（drop，#10）**：唯一该直接丢的。删后 C38 回归 = 诚实红，推动改 DT 供电名。零功能风险。
2. **`regulator/willsemi,wl2868c.yaml`（#24）**：7.5 基线一到即可丢，上游原件替代。
3. **`input/touchscreen/novatek,nt36536-ts.yaml`（#19）**：`nt36536-ts-20261201` 合入即必须丢（否则双 schema 冲突）。
4. （之后没有「可丢」的了）其余 21 个要么随在飞系列走（with-driver，10 个），要么没有上游出口、丢了只会在白名单外制造假红（keep-local，8 个）+ qcom.yaml 已在投（upstream-now）。

## 3. 「若全丢」推算（逐条计数，非拍）

- run A = 1 条（C36，tnoc `arm,primecell-periphid`，不属于 24 个文件中任何一个——上游 `qcom,coresight-tnoc.yaml` 的 `unevaluatedProperties:false` 不放行该标准 AMBA 属性，出口 = `sm8750-tnoc-periphid-20261127` 系列在飞）。
- 24 个文件兜住的 run C 诊断 = 44 条（C01–C45 中除 C36 全部；逐条归属见总表第 5 列，C29 由 #3/#4 共担只计 1）。
- 校验和：2(qcom.yaml)+1(gcc)+2(mdss-common, 含共担 C29)+4(aw86927)+1(smmu)+2(flash-led)+1(wcn7850-bt)+1(ath12k)+1(pcie)+2(ptn3222)+4(dsi-phy)+4(qca6390-pmu)+1(pmic-glink)+2(aw88395)+2(q6apm-dai)+1(sm8250)+5(dwc3)+1(nt36536-ts)+1(gc08a8)+3(gt9764)+1(s5kjns)+1(camss)+1(wl2868c) = **44**；44 + C36 = **45 = run C 实测**（`grep -c` 45），闭合。
- **全丢后 run C 回到 45**；日常线构建成功、上机行为零变化，只有纯上游 dtbs 门从 1→45（这正是 `gate-board-dts-pure-upstream.sh` 的 `--expect 45` 基线语义）。

## 附录 A：run C 诊断台账 C01–C45（原文，`/tmp/dtcon/dtbs-check-C.log`）

```
C01 / (lenovo,elden): compatible: 'oneOf' conditional failed, one must be fixed:
C02 /: failed to match any schema with compatible: ['lenovo,elden', 'qcom,sm8750']
C03 clock-controller@100000 (qcom,sm8750-gcc): power-domains: [[36,0],[36,8]] is too long
C04 amplifier@34: failed to match any schema with compatible: ['awinic,aw88461']
C05 amplifier@37: failed to match any schema with compatible: ['awinic,aw88461']
C06 pmic@2f: failed to match any schema with compatible: ['willsemi,wl2868c']
C07 serial@898000/bluetooth: failed to match any schema with compatible: ['qcom,wcn7861-bt']
C08 spi@a90000/touchscreen@0: failed to match any schema with compatible: ['novatek,nt36536-ts']
C09 redriver@4f (nxp,ptn3222): 'qcom,param-override-seq-c1' does not match any of the regexes
C10 redriver@4f: qcom,param-override-seq-c1 … is not of type 'object','integer','array','boolean','null'
C11 haptic-controller@5a: failed to match any schema with compatible: ['awinic,aw86937']
C12 haptic-controller@5a: awinic,ram-waveform-index … is not of type …
C13 haptic-controller@5b: failed to match any schema with compatible: ['awinic,aw86937']
C14 haptic-controller@5b: awinic,ram-waveform-index … is not of type …
C15 service@3 (qcom,q6apm): dais:iommus: [[41,4097,0],[41,4225,0],[41,4161,0],[41,4193,0]] is too long
C16 dais (qcom,q6apm-dais): iommus: … is too long
C17 usb@a600000 (qcom,sm8750-dwc3): usb-psy-name: b'qcom-battmgr-usb\x00' is not of type …
C18 usb@a600000: ports:port@0:endpoint: Unevaluated properties are not allowed ('mux-state','usb-role-switch')
C19 usb@a600000: Unevaluated properties are not allowed ('dr_mode','maximum-speed','phy-names','phys','port-select-gpios','ports','snps,*'×9,'tx-fifo-resize','usb-psy-name','usb-role-switch')
C20 endpoint: mux-state: b'\x00\x00\x00\x00' is not of type …
C21 endpoint: mux-state: b'\x00\x00\x00\x01' is not of type …
C22 cci@ac7b000/i2c-bus@0/lens@c: failed to match any schema with compatible: ['giantec,gt9764']
C23 lens@c: giantec,aac-mode … is not of type …
C24 lens@c: giantec,aac-timing … is not of type …
C25 cci@ac7b000/…/camera@56: failed to match any schema with compatible: ['samsung,s5kjns']
C26 cci@ac7c000/…/camera@31: failed to match any schema with compatible: ['galaxycore,gc08a8']
C27 /soc@0/isp@ad27000: failed to match any schema with compatible: ['qcom,sm8750-camss']
C28 display-subsystem@ae00000 (qcom,sm8750-mdss): 'iommus' is a required property
C29 display-controller@ae01000 (qcom,sm8750-dpu): Unevaluated properties are not allowed ('iommus')
C30 phy@ae95000 (qcom,sm8750-dsi-phy-3nm): Unevaluated properties are not allowed ('qcom,cphy-timing-ctrl')
C31 phy@ae95000: qcom,cphy-timing-ctrl … is not of type …
C32 phy@ae97000 (qcom,sm8750-dsi-phy-3nm): Unevaluated properties are not allowed ('qcom,cphy-timing-ctrl')
C33 phy@ae97000: qcom,cphy-timing-ctrl … is not of type …
C34 pmic@1 (qcom,pm8550): led-controller@ee00: 'power-supplies','qcom,battery-current-limit-microamp','qcom,battery-voltage-min-microvolt' do not match any of the regexes
C35 led-controller@ee00 (qcom,pm8550-flash-led): 同上三条不匹配 regex
C36 tn@109ab000 (qcom,coresight-tnoc): 'arm,primecell-periphid' does not match any of the regexes  ← run A 唯一幸存条
C37 iommu@15000000 (qcom,sm8750-smmu-500): 'qcom,preserve-boot-mappings' does not match any of the regexes
C38 pcie@1c00000 (qcom,pcie-sm8750): Unevaluated properties are not allowed ('vdda-supply')
C39 wifi@0 (pci17cb,110e): qcom,msi-iova … is not of type …
C40 sound (qcom,sm8750-sndcard): 'widgets' does not match any of the regexes
C41 pmic-glink (qcom,sm8750-pmic-glink): 'qcom,battery-current-inverted' does not match any of the regexes
C42 /wcn7861-pmu: failed to match any schema with compatible: ['qcom,wcn7861-pmu']
C43 wcn7861-pmu: qcom,pdc-init-table … is not of type …
C44 wcn7861-pmu: qcom,vreg-pdc-map … is not of type …
C45 wcn7861-pmu: qcom,pmu-vreg-map … is not of type …
```

（另有 2 条 dtc `W=1` warning——`splash_region` 下划线命名〔ABL 固件 ABI，故意〕与 `dsi@ae96000` unnecessary addr-size〔上游 dtsi 自带〕——不属于这 24 个文件，另案。）

## 附录 B：驱动依赖现查（`git grep`，日常线树）

| 属性 | 读取方 |
|---|---|
| `qcom,battery-current-inverted` | `drivers/power/supply/qcom_battmgr.c:1772` |
| `qcom,preserve-boot-mappings` | `drivers/iommu/arm/arm-smmu/arm-smmu.c:2126` |
| `qcom,msi-iova` | **无**（无驱动读取，立项时一并裁决） |
| `qcom,cphy-timing-ctrl` | `drivers/gpu/drm/msm/dsi/phy/dsi_phy.c` |
| `qcom,param-override-seq-c1` | `drivers/phy/phy-nxp-ptn3222.c` |
| `qcom,pdc-init-table` / `qcom,vreg-pdc-map` / `qcom,pmu-vreg-map` | `drivers/power/sequencing/pwrseq-qcom-wcn.c` |
| `qcom,battery-current-limit-microamp` / `-voltage-min-microvolt` | `drivers/leds/flash/leds-qcom-flash.c` |
| `awinic,ram-waveform-index` | `drivers/input/misc/aw86927.c` |
| `giantec,aac-mode` / `giantec,aac-timing` | `drivers/media/i2c/gt9764.c`（及 dw9768.c） |
| `usb-psy-name` | `drivers/usb/dwc3/core.c:2339` |
| `widgets` | `sound/soc/qcom/common.c` |

## Verify 记录

- ① 本文件 `grep -c '^### '` = **24**；gate 脚本数组 `LOCAL_MODIFIED_BINDINGS`(18) + `LOCAL_ADDED_BINDINGS`(6) = **24**，逐项对齐（任务背景的「23 改」为旧口径，gate 注释已纠 18，本报告采用 18+6）。
- ② 24 个小节每节末行均有四选一结论标签；分布见 §0 末。
- ③ 收尾 `git status --porcelain` 仅 `?? archive/20261219-reports-old/local-binding-audit-20261201.md`（本轮唯一写入）。
