# T82「wontfix-binding」5 条（6 个台账 id）裁决草案 — 2026-12-04，第十四轮 lane e

> 口径：把 `versions/dt-conformance-ledger.tsv` 里 `修法=wontfix-binding` 的 6 行（D09/D10/D30/D31/D32/D33）
> 从「挂起」推成**可执行裁决草案**：每条给「诊断原文 → 为什么 binding 单独走不通（带 `file.c:line`）→ 裁决 →
> 下一步 → 证据指针」。**这是草案，最终裁决权在用户/父代理**；本报告零上机、零重编、零外发、零代码改动。
>
> 证据树现查（本文所有 `file:line` 均指下列树）：
> - **下游/带本地驱动补丁的树** = `wt/fastrpc-sensorspd-test`（7.3.1，HEAD `88cd0bc0f4f5f`「elden payload v2」）；
> - **上游 pristine 参照** = `wt/nt36536-20261201`（7.4.0-rc5，`git describe` = `t86-7.4-rc5-7-g13713f7651075`）；
>   台账里引的 `v7.3.6` 结论与它一致（两棵树对这两个属性都是 0 命中，见下逐条 grep）。
>
> 一句话预览：**D09/D10 = 不做（永久下游，白名单）**；**D30/D31/D32/D33 = 联合系列（驱动+DT binding 一份系列打 4 条）**。

## 0. 两条共同事实（先把「wontfix」的真正含义钉死）

1. **这 6 条只在「纯上游 schema」口径下存在，日常线一条都没有。**
   `out/dt-fixdts-20261203/logs/before-runA-diag.txt` 全文只有 1 行（`tn@109ab000` 的 `arm,primecell-periphid`），
   即**带本地 binding 的 run A = 1 条**；同一棵树把 18 个 M + 6 个 A 的本地 binding 改动退回 tag 后（run C）才出 45 条，
   其中这 6 条在 `out/dt-fixdts-20261203/logs/before-runC-diag.txt` 的第 16–19、22–23 行。
   含义：**「裸字节无类型」（D10/D31/D33）不是独立缺陷，是「属性未被声明」的第二种表现**——
   属性一旦在 schema 里有了类型，`[...]` 字节字面量立刻合法（run A 0 条即证明）。所以 6 条实质是 **2 个属性**。
2. **两个属性的消费者都只存在于本地驱动补丁里，上游驱动一行都不读。**
   上游 pristine 的两个驱动连属性名都没有：
   `wt/nt36536-20261201/drivers/phy/phy-nxp-ptn3222.c:23` 的 `ptn3222_init()` 只做
   `regulator_bulk_enable` + `reset_gpio` 拉低，**全函数没有任何 regmap 写**；
   `wt/nt36536-20261201/drivers/gpu/drm/msm/dsi/phy/dsi_phy.c` 在 `phy->cphy_mode = …`（:646）之后直接 `msm_ioremap_size()`，
   `grep -c cphy-timing` = **0**。
   ⇒ 单投 binding 草案必被 reviewer 用「哪个驱动读它」一句话打回，这是 6 条被标 `wontfix-binding` 的唯一原因；
   `archive/20261219-reports-old/t82-dt-conformance-batch2-20261201.md` §3 已把这条判据写成全节前提。

---

## 1. D09 —— `redriver@4f`（`nxp,ptn3222`）`qcom,param-override-seq-c1` 属性名不在 binding

**1.1 诊断原文**（`out/dt-fixdts-20261203/logs/before-runC-diag.txt:23`）

```
arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb: redriver@4f (nxp,ptn3222): 'qcom,param-override-seq-c1' does not match any of the regexes: '^pinctrl-[0-9]+$'
```

**1.2 为什么 binding 单独走不通**（三层，逐层给源码位置）

- **没有上游消费者**：上游 `phy-nxp-ptn3222.c` 连 `device_property_*` 都不调用
  （`wt/nt36536-20261201/drivers/phy/phy-nxp-ptn3222.c:23-37`）。本地的读取/应用全部是新加的：
  属性名在 `wt/fastrpc-sensorspd-test/drivers/phy/phy-nxp-ptn3222.c:89`（`const char *property = "qcom,param-override-seq-c1"`），
  probe 里调用点在 `…/phy-nxp-ptn3222.c:139`，真正写寄存器在 `…/phy-nxp-ptn3222.c:47-51`
  （`regmap_write(regmap, seq[i+1], seq[i])`，即「值、寄存器地址」成对）。
- **属性形状本身是「策略塞进 DT」**：本地 binding hunk（`wt/fastrpc-sensorspd-test/Documentation/devicetree/bindings/phy/nxp,ptn3222.yaml:31-42`）
  用 `uint32-matrix` + `items[1].enum: [6, 7, 8, 10]` 把**允许调哪 4 个寄存器**写死在 DT schema 里。
  这不是描述硬件连接，而是描述板厂调参策略；phy/DT 维护者没有依据判断 `6/7/8/10` 这组寄存器地址是否该对
  所有 ptn3222 用户开放，也无法验证 `0x40/0x22/0x65/0x03` 这组值（板 DTS `sm8750-lenovo-elden.dts:2067-2070`）的物理含义。
- **`additionalProperties: false` 卡死绕道**：上游 pristine binding（`wt/nt36536-20261201/…/nxp,ptn3222.yaml:36`）本来就封闭，
  换成「标准属性名」也无处可落——phy 框架没有「eUSB2 repeater 电气微调」这类通用属性。

**1.3 裁决 = 不做（永久下游，进白名单）**

- 不做**联合系列**的理由：驱动侧改动 = 把 4 对「值+寄存器」写死进 `ptn3222_init()`。这段逻辑对任何非本板用户都是
  无意义的 magic number；若按「compatible/机型」分支，就是把产品特例塞进通用代码（违反本仓风格硬线，见 `AGENTS.md` 上游发信节）。
  两条路都被同一句话判死：「这段序列的通用性无法论证」。`versions/dt-local-binding-whitelist.tsv:18` 的 reopen 条件
  （「与 phy 维护者就该序列通用性的论证有结论」）至今没有任何在飞系列承载，`grep -rn param-override patches/upstream/` = 0。
- 也不做**驱动内置表**：唯一可接受的「内置表」形态是按 SoC 匹配，但 ptn3222 是独立 i2c 器件、不在任何 SoC dtsi 里，
  按机型匹配 = 产品特例进通用驱动。
- **不做的代价（必须写清，谁受损）**：① 板文件若以「上游 DTS v12+」形态投出，`redriver@4f` 这一行会被 DT 维护者退回，
  即**该属性永远不能出现在上游板文件里**；② run C 计数永远 +2（D09+D10）；③ 上游 elden 板上 C1 路径拿不到这组
  bootloader 继承的电气微调 ⇒ 只能靠驱动默认值（复位后寄存器不复写），长边 USB-C 的兼容性回归风险由**本仓下游件**承担。
  **本机功能零损失**：本地 binding + 本地驱动都在，日常线 run A = 1 条。

**1.4 下一步 = 不派单（冻结），只做登记**

- 冻结动作：父代理把本裁决写进 `versions/dt-local-binding-whitelist.tsv` 的 reason 列（本轮按产物边界不动该文件，
  只在此报告给出待抄文本：「裁决 2026-12-04 = 不做，永久下游；理由 = 序列通用性不可论证 + 寄存器地址枚举属板级策略」）。
- 唯一重开条件（写死，免得反复）：上游出现**通用** eUSB2 repeater 电气调参接口（phy 框架级或 ptn3222 驱动自带的
  非机型分支机制），或 NXP/QCOM 公开这 4 个寄存器的语义并有人在上游提出同样需求。
- 若哪天要投上游 elden DTS：**投递用的 DTS 变体删掉 `sm8750-lenovo-elden.dts:2067-2070` 这 4 对**，下游 DTS 保留；
  这是「两版 DTS」代价，需单独批准。

**1.5 证据指针**：`out/dt-fixdts-20261203/logs/before-runC-diag.txt:23`、`wt/fastrpc-sensorspd-test/drivers/phy/phy-nxp-ptn3222.c:89`、
`wt/nt36536-20261201/drivers/phy/phy-nxp-ptn3222.c:23`、`archive/20261219-reports-old/t82-dt-conformance-batch2-20261201.md` §3、`archive/20261219-reports-old/local-binding-audit-20261201.md` §1.11。

---

## 2. D10 —— 同一属性的「裸字节无类型」面

**2.1 诊断原文**（`out/dt-fixdts-20261203/logs/before-runC-diag.txt:22`）

```
arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb: redriver@4f (nxp,ptn3222): qcom,param-override-seq-c1: b'\x00\x00\x00@\x00\x00\x00\x06\x00\x00\x00"\x00\x00\x00\x07\x00\x00\x00e\x00\x00\x00\x08\x00\x00\x00\x03\x00\x00\x00\n' is not of type 'object', 'integer', 'array', 'boolean', 'null'
```

**2.2 为什么 binding 单独走不通**：这条**不是独立缺陷**。E 节已证：属性一旦有类型声明，字面量就合法。
本属性的字面量是 `<0x40 0x06>, <0x22 0x07>, …`（`sm8750-lenovo-elden.dts:2067-2070`），dtschema 在属性**未声明**时
把它当裸字节流（`b'\x00\x00\x00@…'`）而 JSON 无对应类型 ⇒ 报 `is not of type`。本地 binding 已给出类型
（`nxp,ptn3222.yaml:31-42` 的 `uint32-matrix`，实测见 `wt/fastrpc-sensorspd-test/Documentation/devicetree/bindings/phy/nxp,ptn3222.yaml:31-42`），
run A 该节点 0 条即证。所以修它只有两条路：声明属性（= D09 的两种裁决之一），或删属性。

**2.3 裁决 = 不做（随 D09；不是独立工项）**

裁决与 D09 完全绑定：D09 既然不做，D10 也不做。**不允许**把 D10 单列成「只加类型声明」的小补丁——
那等于偷偷做了 D09 的 binding 半边，必被同一句「哪个驱动读它」打回，且白送一个本地 binding 依赖。

**2.4 下一步 = 不派单**，与 D09 同一条冻结登记；台账里两条 id 保持并列指向同一理由串（本轮不改台账，
待父代理收口时合并措辞）。若将来 D09 重开，D10 与它同进同出、**同一个 commit**。

**2.5 证据指针**：`out/dt-fixdts-20261203/logs/before-runC-diag.txt:22`、`out/dt-fixdts-20261203/logs/before-runA-diag.txt`（全文 1 行）、
`archive/20261219-reports-old/t82-fixdts-prep-20261203.md` §3（「裸字节属性无类型 14」分类口径）。

---

## 3. D30 —— `phy@ae95000`（`qcom,sm8750-dsi-phy-3nm`）`qcom,cphy-timing-ctrl` unevaluated

**3.1 诊断原文**（`out/dt-fixdts-20261203/logs/before-runC-diag.txt:17`）

```
arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb: phy@ae95000 (qcom,sm8750-dsi-phy-3nm): Unevaluated properties are not allowed ('qcom,cphy-timing-ctrl' was unexpected)
```

**3.2 为什么 binding 单独走不通**

- **没有上游消费者**：上游 `dsi_phy.c` 的 `dsi_phy_parse_dt()` 在 `phy->cphy_mode = (phy_type == PHY_TYPE_CPHY)`
  （`wt/nt36536-20261201/drivers/gpu/drm/msm/dsi/phy/dsi_phy.c:646`）之后直接 `msm_ioremap_size()`，
  `grep -c 'cphy-timing'` = **0**；上游 binding（`wt/nt36536-20261201/…/qcom,dsi-phy-7nm.yaml:69` 的
  `unevaluatedProperties: false`）也没有该属性。⇒ 同样的「哪个驱动读它」一问必被拒。
- **在飞系列不承载它**：`patches/upstream/m6-dsi-phy-v3-20261126/` 只有一枚
  `0001-drm-msm-dsi-phy-program-PLL_SYSTEM_MUXES-on-the-first-PHY.patch`（Subject 现查），**无 binding hunk、无 timing 逻辑**；
  `grep -rn 'cphy-timing' patches/upstream/` = 0。台账旧口径「m6 在飞 ⇒ 等它」对该属性**不成立**（batch2 §1 已改口）。
- **但它的语义是「算出来的值的板级覆盖」，不是 magic dump**：消费链在本地完整可读——
  读取 = `wt/fastrpc-sensorspd-test/drivers/gpu/drm/msm/dsi/phy/dsi_phy.c:648-658`（`of_property_read_u8_array(..., "qcom,cphy-timing-ctrl", phy->cphy_timing_ctrl, 14)`），
  字段声明 = `…/dsi/phy/dsi_phy.h:119-120`（`bool has_cphy_timing_ctrl; u8 cphy_timing_ctrl[14];`），
  真正写寄存器 = `…/dsi/phy/dsi_phy_7nm.c:1214-1219`
  （`for (i…) writel(phy->cphy_timing_ctrl[i], base + REG_DSI_7nm_PHY_CMN_TIMING_CTRL_0 + i * 4)`）。
  同一函数的 **else 分支**（`dsi_phy_7nm.c:1220-1231`）用通用计算器 `timing->hs_exit` / `timing->shared_timings.clk_pre` … 写**同一批寄存器**，
  计算器本体 = `dsi_phy.c:471` 的 `msm_dsi_cphy_timing_calc_v4()`。
  ⇒ **这个属性不是「塞策略」，而是「通用计算器覆盖不了的板级精调值」**，这在上游 msm DSI PHY 是既有模式（D-PHY 侧已有 timing 覆盖语义）。
  这是它与 ptn3222 那个属性的本质区别，也是本条裁决与 D09 不同的**唯一**理由。

**3.3 裁决 = 联合系列（驱动 + binding 一次走，一份系列覆盖 4 条 id）**

- **哪个驱动**：`drivers/gpu/drm/msm/dsi/phy/dsi_phy.c`（新增 `of_property_read_u8_array` 解析，即本地 :648-658 的形状）
  + `drivers/gpu/drm/msm/dsi/phy/dsi_phy.h`（字段）+ `drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c`（:1214-1219 的 override 分支）。
  **binding 侧** = `Documentation/devicetree/bindings/phy/qcom,dsi-phy-7nm.yaml` 的本地 9 行 hunk
  （`wt/fastrpc-sensorspd-test/…/qcom,dsi-phy-7nm.yaml:64-71`，`uint8-array`，`minItems/maxItems: 14`）。
- **缺什么**（这是唯一卡点，必须备齐才可投）：
  ① **「计算器不足」的逐寄存器对照**：在本板 CSOT 3K C-PHY 模式的 `bitclk_rate/escclk_rate` 下，把
  `msm_dsi_cphy_timing_calc_v4()` 的 14 个输出与板级值
  `[00 00 00 00 23 23 08 19 08 02 04 00 00 00]`（`sm8750-lenovo-elden.dts:2428`）逐项列表——没有这张表，
  维护者只会回「去修计算器」；
  ② **为什么不能进驱动内置表**的说明：同一 `qcom,sm8750-dsi-phy-3nm` 会有别的板/面板，写死进 SoC 级表就是错的
  （正因为写不死才需要 DT）；
  ③ 顺序前提：`m6-dsi-phy-v3` 先落地或先被拒（同一维护者、同一目录，两个系列同榜会互相稀释评审注意力）。
- **被拒后的降级路径（写死，免得再挂）**：改为 `dsi_phy_7nm.c` 内按 `phy->cfg`（per-SoC `dsi_phy_cfg`）挂 14 字节表现值，
  DT 删掉该属性 ⇒ 4 条诊断照旧消失，但变成「不可上游化候选」，等价于把本属性钉死在下游。

**3.4 下一步 = 可派单，但**必须等两件事

- 派单前置：① `patches/upstream/m6-dsi-phy-v3-20261126/` 有结论（合入或被拒，父代理 upstream-watch 例巡即可）；
  ② 上面 3.3① 的对照表备齐（纯静态：读计算器常数 + 板级值即可算，不需上机）。
- 派单产物：两枚补丁（driver + binding，`msg-style-check` + `checkpatch` 绿）+ run C 复跑（预期 40 → 36：D30/D31/D32/D33 四条同消）+
  `send-approval.sh --request`（§7 逐次批准，不外发）。
- 人日估算：1–2 人日（driver 逻辑本地已有原件，只需拆干净 + commit message 讲清「计算器 vs 板级值」）。

**3.5 证据指针**：`out/dt-fixdts-20261203/logs/before-runC-diag.txt:17`、
`wt/fastrpc-sensorspd-test/drivers/gpu/drm/msm/dsi/phy/dsi_phy.c:648`、`wt/fastrpc-sensorspd-test/drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c:1214`、
`wt/nt36536-20261201/Documentation/devicetree/bindings/phy/qcom,dsi-phy-7nm.yaml:69`、`archive/20261219-reports-old/local-binding-audit-20261201.md` §1.12（分类 `with-driver`）、
`archive/20261219-reports-old/t82-dt-conformance-batch2-20261201.md` §1 D30 行。

---

## 4. D31 —— 同节点 `qcom,cphy-timing-ctrl` 裸字节无类型

**4.1 诊断原文**（`out/dt-fixdts-20261203/logs/before-runC-diag.txt:16`）

```
arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb: phy@ae95000 (qcom,sm8750-dsi-phy-3nm): qcom,cphy-timing-ctrl: b'\x00\x00\x00\x00##\x08\x19\x08\x02\x04\x00\x00\x00' is not of type 'object', 'integer', 'array', 'boolean', 'null'
```

**4.2 为什么 binding 单独走不通**：与 D10 同构——**属性未声明时的第二种表现**，声明即消（run A 0 条）。
此处多一层实证：本地 binding 声明的正是 `uint8-array` + 14 项（`qcom,dsi-phy-7nm.yaml:64-71`），
与驱动 `dsi_phy.h:120` 的 `u8 cphy_timing_ctrl[14]` 严格对齐，所以「类型声明」与「驱动读取」是同一个 commit 的两半，
不存在只做一半的可能。

**4.3 裁决 = 联合系列（随 D30，同一份系列、同一枚 binding commit）**

不单独出件；D30 的 driver+binding 系列合入后本条自动消失。台账里 D31 与 D30 保持并列、指同一理由串。

**4.4 下一步 = 不单独派单**，随 D30 的派单批次一起验收；验收判据 = run C 里 `phy@ae95000` **两条都消失**
（只消失 unevaluated 而 `is not of type` 还在 = 类型没对齐，属实现错误）。

**4.5 证据指针**：`out/dt-fixdts-20261203/logs/before-runC-diag.txt:16`、`wt/fastrpc-sensorspd-test/drivers/gpu/drm/msm/dsi/phy/dsi_phy.h:120`、
`archive/20261219-reports-old/t82-fixdts-prep-20261203.md` §3。

---

## 5. D32 —— `phy@ae97000`（第二枚 DSI PHY）同一属性的 unevaluated 面

**5.1 诊断原文**（`out/dt-fixdts-20261203/logs/before-runC-diag.txt:19`）

```
arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb: phy@ae97000 (qcom,sm8750-dsi-phy-3nm): Unevaluated properties are not allowed ('qcom,cphy-timing-ctrl' was unexpected)
```

**5.2 为什么 binding 单独走不通**：与 D30 **完全同因**——第二个 DSI PHY 节点用同一 compatible
（`sm8750-lenovo-elden.dts:2464` 的 `&mdss_dsi1_phy`，与 `:2428` 的 `&mdss_dsi0_phy` 同值），
binding 是 per-compatible 而不是 per-node ⇒ 一份 hunk 天然覆盖两个节点，**不存在「只修一个节点」的合法解**。
上游侧同样无消费者（同 D30 的 `dsi_phy.c:646` 证据）。

**5.3 裁决 = 联合系列（随 D30，一份系列覆盖两个节点）**

不重复出件。**注意这是 D30 系列唯一「一次改两处 DTS 事实」的地方**：两个节点共用一份 binding 声明，
但 DT 里两行值相同（都是 CSOT 3K C-PHY 模式），所以不涉及「同一属性不同值要不要加 per-port 语法」的设计问题——
若将来两节点值分叉，则需重新裁决（届时考虑移到 `dsi_phy_cfg` 或面板节点），本轮不预设。

**5.4 下一步 = 随 D30 派单**；验收判据追加一条：run C 的 `phy@ae97000` 两条也消失，且 run A 保持 1 条不变（不许新增）。

**5.5 证据指针**：`out/dt-fixdts-20261203/logs/before-runC-diag.txt:19`、
`wt/fastrpc-sensorspd-test/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts:2464`、
`archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md` §2.2（dsi-phy 行：`L2428`/`L2464`）。

---

## 6. D33 —— `phy@ae97000` 该属性的裸字节无类型面

**6.1 诊断原文**（`out/dt-fixdts-20261203/logs/before-runC-diag.txt:18`）

```
arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb: phy@ae97000 (qcom,sm8750-dsi-phy-3nm): qcom,cphy-timing-ctrl: b'\x00\x00\x00\x00##\x08\x19\x08\x02\x04\x00\x00\x00' is not of type 'object', 'integer', 'array', 'boolean', 'null'
```

**6.2 为什么 binding 单独走不通**：同 D31（未声明 ⇒ 裸字节；声明即消）。驱动侧证据同 D30
（`dsi_phy.c:648-658` 读、`dsi_phy_7nm.c:1214-1219` 写）。

**6.3 裁决 = 联合系列（随 D30/D31；本 id 无独立动作）**

这条是 6 个 id 里最没有独立性的一个：它与 D32 是同一节点同一属性的两半，与 D30/D31 是同一属性的第二实例。
**建议父代理收口时在台账里把 D32+D33 合成一行**（batch2 与 remaining 报告其实已按「D32+D33」写），
台账 id 保留可追溯、但不再单列动作项。

**6.4 下一步 = 随 D30 派单**；验收判据：run C 40 → 36，且 `grep -c 'cphy-timing-ctrl' before-runC-diag.txt` 从 4 → 0。

**6.5 证据指针**：`out/dt-fixdts-20261203/logs/before-runC-diag.txt:18`、`archive/20261219-reports-old/t82-remaining-ledger-20261204.md` §2（D32+D33 并列行）、
`archive/20261219-reports-old/t82-ledger-close-20261204.md` §3 第 2 条。

---

## 7. 汇总表（6 行）

| id | 诊断一句话 | 裁决 | 下一步 |
|---|---|---|---|
| **D09** | `redriver@4f (nxp,ptn3222): 'qcom,param-override-seq-c1' does not match any of the regexes`（属性名不在上游 binding） | **不做**（永久下游 + 白名单） | 不派单；父代理抄理由进 `versions/dt-local-binding-whitelist.tsv`；重开条件 = 上游出现通用 eUSB2 调参接口 |
| **D10** | 同属性 `b'\x00\x00\x00@…' is not of type …`（未声明时的裸字节面，声明即消） | **不做**（随 D09，非独立工项） | 与 D09 同进同出、同一 commit；若重开则二者合并 |
| **D30** | `phy@ae95000 (qcom,sm8750-dsi-phy-3nm): Unevaluated properties are not allowed ('qcom,cphy-timing-ctrl' was unexpected)` | **联合系列**（`dsi_phy.c`+`dsi_phy.h`+`dsi_phy_7nm.c` 与 `qcom,dsi-phy-7nm.yaml` 一起投） | 等 m6-dsi-phy-v3 有结论 + 备齐「计算器 vs 板级」14 项对照表 ⇒ 派单（1–2 人日）；被拒则降级为 `dsi_phy_cfg` 内置表 |
| **D31** | 同节点 `qcom,cphy-timing-ctrl: b'\x00…' is not of type …`（裸字节面） | **联合系列**（随 D30，同一 binding commit） | 不单独派单；验收 = `phy@ae95000` 两条同时消失 |
| **D32** | `phy@ae97000 … Unevaluated properties are not allowed ('qcom,cphy-timing-ctrl' …)`（第二枚 PHY，同 compatible） | **联合系列**（随 D30，一份 hunk 覆盖两节点） | 随 D30 派单；验收追加 = `phy@ae97000` 两条消失且 run A 仍 1 条 |
| **D33** | 同 `phy@ae97000` 的裸字节面 | **联合系列**（随 D30/D31，无独立动作） | 随 D30 派单；建议台账把 D32+D33 合成一行记账 |

净效果（若两条裁决都执行）：**wontfix-binding 6 个 id 收敛为 1 个工项（D30 系列，覆盖 4 条）+ 1 条冻结登记（D09/D10，2 条）**；
run C 上限改善 = 40 → 36（D30 系列合入后），D09/D10 的两条**永久留在下游计数里**并进白名单。

## 8. 边界声明与本轮未做

- 本轮**只写本报告**：未改 `TASKS/next/T82.md`、未改 `versions/dt-conformance-ledger.tsv`、
  未改 `versions/dt-local-binding-whitelist.tsv`、未改 `patches/upstream/` 与 `patches-userland/`、未建任何新补丁；
  未 `git commit`；未碰设备；零外发。
- **未跑 dtbs_check**（主机负载按轮次口径不给本轮），全部诊断原文取自既有日志
  `out/dt-fixdts-20261203/logs/before-runC-diag.txt` / `before-runA-diag.txt`；run C 40→36 的预期数是按
  「每条诊断 = 一行」直接扣减得出，**正式记账须在树上重跑 `scripts/gate-upstream-dtbs.sh`**（`archive/20261219-reports-old/t82-fixdts-prep-20261203.md` §7 风险 5）。
- 残留未证：① 板级 C-PHY 值与 `msm_dsi_cphy_timing_calc_v4()` 的实际差异量（D30 派单前置，纯静态可算）；②
  ptn3222 若不复写那 4 个寄存器，C1 眼图的实测差异（本轮无上机，仅作为「不做的代价」记录，不建议为此开设备窗）；
  ③ D30 若被上游拒、降级为 `dsi_phy_cfg` 表，同 SoC 其他板的 C-PHY 时序是否受影响（需在降级件里用 `phy->cfg` 指纹限定）。
