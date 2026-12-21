# T82 第二件：45 条 dtbs_check 诊断 → 可执行台账 + 安全子集 patch 草案

> 轮次：2026-12-01。输入 = `archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md` §2.1/§2.2（45 条分类）。
> 唯一写入 = `versions/dt-conformance-ledger.tsv` + `patches/upstream/board-dts-conformance-20261201/**` + 本文件。
> 未碰：`scripts/`（另一 lane 在写 gate 脚本）、`TASKS/`、`INDEX.md`、日常线树（只读）；未 commit；未碰设备；未派二级代理。

## 0. 产物与验证读数

| 项 | 读数 |
|---|---|
| 台账 | `versions/dt-conformance-ledger.tsv`：`wc -l` = **46**（表头 + 45 行），id 唯一，每行指回 run C 一条诊断原文 |
| 诊断原文来源 | `/tmp/dtcon/dtbs-check-C.log`（45 条 `elden.dtb: ` 行，父代理已独立复核过 1/37/45 计数） |
| patch 草案 | `patches/upstream/board-dts-conformance-20261201/`：3 枚（README 三问门 + GATES.md 占位），**不投递不 commit** |
| `git apply --check`（基线 `41f5cbb1b` = pristine 7.3.6） | **3/3 rc=0** |
| dtbs_check 前后对比 | run C **45** 条 → 打上 3 枚草案后 **41** 条（+2 条 dtc W=1 不变）；集合差 = 恰好 D34/D35（led-controller@ee00）+ D38（pcie vdda-supply）+ D40（sound widgets）四条，零噪声（`/tmp/t82-after.lst` vs `/tmp/dtcon/C.lst` sort-diff 只剩这 4 行删除） |
| 抽样核对 | D03/D19/D28/D38/D44 五行与诊断日志逐条一致（节点/属性/类别） |

## 1. 台账修法分布（r1..r5）

| 修法 | 行数 | id |
|---|---|---|
| `upstream-dep`（等我们自己的系列/窗口） | 25 | D01,02,04,05,06,07,08,11,12,13,14,17,18,19,20,21,22,23,24,25,26,27,30,31,32,33,36,39,42,43,44,45 里在飞的 |
| `fix-binding`（上游 binding 质量：补 `$ref`/声明属性） | 13 | D09,10,17,18,19,30,31,32,33,34,35,36,38,40 |
| `fix-dts`（DT 写法，全部**需设备窗**或 SoC dtsi 系列） | 6 | D03,15,16,28,29,37,41 |
| `wonftix`（豁免+理由） | 0 | 本轮 45 条里没有直接命中 §5C 的 ABL `splash_region` 类（那条是 dtc W=1，不计入 45）；ptn3222 `param-override-seq-c1`（D09/D10）按「fix-binding，被拒则降级驱动内置表」记录，是最近的 wonftix 候选 |
| `local-binding`（本地 binding 掩盖真问题） | 记录在风险列 | D16（q6apm-dai 放宽仍不够）、D28/D29（mdss-common 改写）、D34/35（flash-led +29 行）、D38（pcie +3 行）、D40（sm8250 +4 行）——回退才看得见的那批 |

> 修法分布以 TSV 每行的 `修法` 列为准；本表是汇总视角。注意 `fix-binding` 与 `upstream-dep` 有交叠（有在飞系列承载的 fix-binding 记作 upstream-dep，如 D30-33 dsi-phy、D36 tnoc、D17-21 dwc3）。

## 2. patch 草案（安全子集 = 3 枚 fix-binding，不改 DT/驱动/语义）

选入口径：**只收「上游驱动已在读、上游 binding 却没声明」的缺口**（binding 落后于驱动），且不与在飞系列重复。三枚全部在 pristine 7.3.6 上 `git apply --check` rc=0，并且已在 `/tmp` worktree 实测把 run C 诊断 45→41：

| # | 主题 | 上游驱动证据 | 为什么安全 |
|---|---|---|---|
| 0001 | `dt-bindings: pci: qcom,pcie-sm8550: document vdda-supply` | `drivers/pci/controller/dwc/pcie-qcom.c:481`（`supplies[0].supply="vdda"`）+ `:619`（devm_regulator_get） | DT 写法本来正确；老平台 binding（apq8064/msm8996）已有同款；只补声明 |
| 0002 | `dt-bindings: leds: qcom,spmi-flash-led: document battery supply properties` | `drivers/leds/flash/leds-qcom-flash.c:241`（power-supplies）`:248`/`:256`（qcom,battery-* 全在读） | 属性语义已由驱动定义（含 FLASH_BATTERY_CURRENT_MAX_UA 夹紧），binding 只补声明 + 依赖约束 |
| 0003 | `dt-bindings: sound: qcom,sm8250: document widgets` | `sound/soc/qcom/common.c:198`（公共解析器读 `widgets`） | `qcom,apq8016-sbc-sndcard.yaml:51` 有逐字同款声明可照抄；非 sm8250 独有形状 |

**明确不出 patch 的**（全部只在台账标风险/需设备窗）：`iommus` 放回 mdss（D28/D29，动 SMMU 故障域）；gcc `power-domains` 裁 MX（D03，驱动不吃 PD 但要确认真实 GDSC 依赖）；q6apm `iommus` 裁剪（D15/D16）；删 `qcom,preserve-boot-mappings`（D37）/`qcom,battery-current-inverted`（D41）；一切 bare-byte 中已有在飞系列承载的（dsi-phy/tnoc/dwc3/aw86927/m3-6/m4-camss）与未立项的（msi-iova、wcn7861-bt）。

## 3. 专节一：`sound/widgets` 不在 binding（D40）

- **现状**：板 `sm8750-lenovo-elden.dts:1129` 写 `widgets = "Speaker", "Left Speaker", ...`；`qcom,sm8250.yaml`（覆盖 sc7280/sm8450/sm8650/sm8750 sndcard）只放行 `.*-dai-link$` 与 `pinctrl-*`，`widgets` 被打回。日常线靠本地给 `qcom,sm8250.yaml` +4 行掩盖。
- **上游会怎么挡**：Rob/Krzysztof 会指 `unevaluatedProperties:false` 下未知属性直接拒，并问「驱动读不读？」——答案是**读**（`common.c:198` `of_property_present("widgets")` → `snd_soc_of_parse_audio_simple_widgets`），且**上游自己的另一个 sndcard binding 已声明**：`qcom,apq8016-sbc-sndcard.yaml:51-53`（`$ref: .../non-unique-string-array`，description 逐字相同）。有先例 = 这不是新 schema 形状，是同一驱动家族里 binding 之间不一致。
- **正确形状**：照抄 apq8016 两行（`widgets: description + $ref non-unique-string-array`）。备选形状（改成 `*-dai-link` 子节点挂 pin-switch）**不成立**：驱动侧消费面就是 simple-widgets 解析器，改 DT 结构等于换 ABI，且 apq8016 先例已把 `widgets` 定为合法。
- **改动代价**：binding +4 行；DTS 零改动；无语义变化。即草案 0003。若 reviewer 仍要收窄（比如要求 `non-unique-string-array` 换成 pairs 校验），代价也只是 schema 约束加严，DT 不动。

## 4. 专节二：`mdss` 删 `iommus` + 本地改 binding（D28/D29）

- **现状**：板 `:2351` `&mdss { /delete-property/ iommus; }`、`:2355-2358` 把 `iommus = <&apps_smmu 0x800 0x2>` 挂到 `&mdss_mdp`（display-controller@ae01000），注释自述「Keep the SMMU attachment on the DPU child as in the authoritative DTB」。上游 binding：`mdss-common.yaml` 把 `iommus` 列为 **mdss 必填**、DPU 节点不允许它 ⇒ run C 双报（缺必填 + unevaluated）。日常线靠本地改 `mdss-common.yaml`（`if not required iommus ⇒ display-controller 必须有 iommus` + 删 mdss 必填）+ `qcom,sm8650-dpu.yaml` 放行来消音。
- **上游会怎么挡**：两条路都会被挡——(a) 板文件带 `/delete-property/` + 与 binding 相反的注释，reviewer 直接要求「iommus 放回 mdss」或给出 SoC 级理由；(b) 想改 binding 让 DPU 持有 iommus，则要动 `mdss-common.yaml`/`dpu` 多个 schema，并回答「为什么这颗 SoC 与全家族相反」。没有在飞系列替我们背书（`m8-mdss-v5` 是驱动面）。
- **正确形状**：短中期 = **板文件回到上游形状**（`iommus = <&apps_smmu 0x800 0x2>` 挂回 `&mdss`，删 DPU 上的覆盖），删本地 `mdss-common.yaml`/`sm8650-dpu.yaml` 两处放宽。长期若实测证明「挂 DPU」才是硬件事实（vendor DTB 权威），则要拿上机证据（SMMU fault 寄存器/流 ID 命中）与 msm 维护者谈，那是一条独立的 SoC dtsi+binding 系列议题，不属于板文件。
- **改动代价**：DT 改动本身 5 行；**但语义变化大**——SMMU 附件从 DPU 子节点挪回 mdss 父节点会改 attach 时机与故障域归属，直接关系显示能否点亮。因此本轮**不出 patch**，台账标 `fix-dts + 需设备窗`；上机复验（QEMU 判不了 SMMU 显示面）是前置条件。

## 5. 与任务口径的两点对账

1. **wonftix 计 0 条**：任务示例的 ABL `splash_region`（下划线）在 run C 属 **dtc `W=1` warning**，不在 45 条 schema 诊断内，故台账无此行；其豁免理由（ABL 硬编码路径，板 `:1472-1475` 注释）已在审计报告 §2.2/§5C 记录，不重复立行。
2. **「属性挪回正确层级」类安全项**：本轮 45 条里唯一像「放错层级」的是 mdss/dpu `iommus` 与 dwc3 endpoint `mux-state`，两者都动硬件语义（SMMU 附件 / typec mux 位置），按约束不出 patch。真正无语义风险的反而全是「binding 落后于驱动」型——即最终三枚草案。

## 6. Verify 记录

```
① wc -l versions/dt-conformance-ledger.tsv            → 46（含表头）；id 去重 = 0
   抽 5 行（D03/D19/D28/D38/D44）对 /tmp/dtcon/dtbs-check-C.log → 一致
② git -C /tmp/t82wt apply --check 000{1,2,3}.patch    → 3/3 rc=0（基线 41f5cbb1b）
③ run C 复现（自跑，非复用报告日志）：
   /tmp/t82wt2（daily HEAD worktree）+ bindings 回退 41f5cbb1b + 删 6 个本地新增
   + 打 3 枚草案 + make O=/tmp/t82obj CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb
   → 诊断 45 → 41；sort-diff 只剩 D34/D35/D38/D40 四条删除，dtc W=1 仍 2 条
④ git status --porcelain                              → 仅本轮 3 组新文件（见 §7）
```

## 7. 收尾状态

- `build-slot take y700-elden:T82-ledger --jobs 6` 已取（id 192149-1320313-y700-elden_T82-ledger），收工 `drop`。
- 临时 worktree `/tmp/t82wt`、`/tmp/t82wt2` 与 obj `/tmp/t82obj` 用完即删；证据日志 `/tmp/t82-after.log`、`/tmp/t82-after.lst` 保留在 /tmp。
- `scripts/`、`TASKS/`、`INDEX.md`、日常线树零改动；未 commit。

## 8. 残留风险

1. 0002 的 `power-supplies` 类型写成 `phandle`（驱动用 `fwnode_find_reference` 取第 0 个引用）；若 reviewer 要求 `phandle-array`，只改 schema 一行。
2. `dependentRequired` + `allOf` 组合在 dt-schema 里合法但少见，发送前应跑 `dt-doc-validate` + `dt_binding_check`（GATES.md 占位，本轮未跑——另一 lane 占用 scripts/ 面，且本系列不投递）。
3. 三枚草案针对 7.3.6 binding；若主线（v7.4-rc5+）已有人补同款，需 rebase 并让位（现查 `patches/upstream/` 无重复系列，主线未核到最新 next）。
