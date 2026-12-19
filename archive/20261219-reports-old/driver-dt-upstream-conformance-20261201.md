# 驱动 + 设备树对上游规范的差集审计（elden / TB322FC / SM8750）

> 轮次：2026-12-01 · 只读审计（唯一写入 = 本文件；另存一份同文到 `.pi/sessions/subagent-artifacts/…`，该目录被 `.gitignore:103` 忽略）
> 前提口径（本轮**现查复核**，不沿用结论）：checkpatch 只看 ERROR=0；`scripts/gate-upstream-dtbs.sh` 判绿口径 = `^arch/…\.dtb: ` 诊断行数（`PITFALLS #696`）。
> 本轮要补的是「**合规 ≠ 完整**」：门禁绿是因为**我们自己带了 binding**、以及**门禁的 STYLE 用的是 relaxed 档**，不是因为这块板已经符合上游规范。

---

## 0. 数字结论表

| 项目 | 日常线（daily，`build/replay-20261129/pristine-7.3.6`） | 上游形态（v10 板文件，`patches/upstream/elden-dts-v10-20261126` 2/2） | 取证命令/位置 |
|---|---|---|---|
| 板 DTS 行数 | **3178** | **136** | `wc -l`（§6 C1/C2） |
| `compatible =` 属性行 | **42** | **7** | `grep -c 'compatible ='` |
| compatible 字符串（展开） | **48** | **8** | §6 C3 脚本 |
| 唯一 compatible 字符串 | **35** | **6** | 同上 |
| 其中**主线有 schema** | **24 / 35** | **4 / 6** | §1 表 + §6 C5 |
| 其中**主线无 schema**（dtbs_check 对这些节点**结构性静默**） | **11 / 35** | **2 / 6** | 同上 |
| dtbs_check 诊断行（**原样**，带本地 binding） | **1**（另 2 条 dtc `W=1` warning） | 0（门禁绿） | §2 run A |
| dtbs_check 诊断行（**18 个被改 binding 回退 pristine 7.3.6**） | **37**（+2 dtc W） | — | §2 run B |
| dtbs_check 诊断行（**纯上游 7.3.6 schema**：回退 23 + 删掉 6 个本地新增） | **45**（+2 dtc W） | — | §2 run C |
| `dt-check-style --mode=strict`（新提交要求档） | **914** 条 | **39** 条 | §4 / §6 C8 |
| `dt-check-style --mode=relaxed`（`dt_binding_check` 实际用档） | **0** | **0** | §4 / §6 C8 |
| 本地（非上游）binding 文件 | **新增 6 / 修改 23** | — | §6 C6 |
| 本地 `sm8750.dtsi` delta | **+552 / −4 行** | — | §6 C7 |

**一句话**：日常线的「合规」是**自证**的 —— 6 个新增 binding + 18 个被放宽的 binding 替它兜住了 44 条本该出现的 schema 诊断；把 schema 换回上游后，45 条诊断 + 914 条 strict 风格问题就是真实的差集。其中 **11 个 compatible 在主线根本不存在**，dtbs_check 对它们是「无 schema ⇒ 不报错」，这才是「合规 ≠ 完整」的量化形态。

---

## 1. 逐 compatible 映射表（日常线整板，35 个唯一 compatible）

列说明：`行` = `sm8750-lenovo-elden.dts` 里的 `compatible` 行号；「主线 binding」与「主线驱动」= 在 **`fe6ff8d5d675c`（v7.4-rc5，`wt/nt36536-20261201` 的系列基线）** 上 `git grep` 现查（§6 C5）。

| # | 能力 | DT 节点 | compatible | 行 | 主线 binding | 主线驱动 | 差什么才能进上游板文件 |
|---|---|---|---|---|---|---|---|
| 1 | 板标识 / chassis | `/` | `lenovo,elden`, `qcom,sm8750` | 24 | `arm/qcom.yaml:1223-1225`（只有 mtp/qrd，无 elden） | n/a | **加一行** board compatible（v10 2/2 已投，`SENT` 见目录）。板文件本身已 `chassis-type="tablet"`（L26） |
| 2 | 板时钟 XO / sleep | `clocks/xo-board`, `sleep-clk` | `fixed-clock` | 1241, 1247 | `clock/fixed-clock.yaml` | `clk-fixed-rate.c` | 无 |
| 3 | CXO/2 派生 | `bi-tcxo-div2-clk`, `bi-tcxo-ao-div2-clk` | `fixed-factor-clock` | 1253, 1262 | `clock/fixed-factor-clock.yaml` | `clk-fixed-factor.c` | 无 |
| 4 | 音量键 | `gpio-keys` | `gpio-keys` | 1272 | `input/gpio-keys.yaml` | `input/keyboard/gpio_keys.c` | 无 |
| 5 | PMIC glink / 角色切换 | `pmic-glink` | `qcom,sm8750-pmic-glink`, `qcom,sm8550-pmic-glink`, `qcom,pmic-glink` | 1288 | `soc/qcom/qcom,pmic-glink.yaml:51-53` | `soc/qcom/pmic_glink.c` | 私有属性 `qcom,battery-current-inverted`（L1294）主线 binding/驱动都没有 ⇒ 删或上游化 |
| 6 | USB-C 连接器 ×2 | `connector@0`, `connector@1` | `usb-c-connector` | 1298, 1336 | `connector/usb-connector.yaml` | Type-C class | 无 |
| 7 | WCN7861 PMU（WiFi/BT 供电时序） | `wcn7861-pmu` | `qcom,wcn7861-pmu` | 1367 | **主线无**（`regulator/qcom,qca6390-pmu.yaml` 无此 compatible；`patches/upstream/m3-6-2026-10-13/0001` 在飞） | `drivers/power/sequencing/pwrseq-qcom-wcn.c` 无 wcn7861 支持（同系列 0002） | **4 个私有属性** `qcom,qmp` / `qcom,pdc-init-table` / `qcom,vreg-pdc-map` / `qcom,pmu-vreg-map`（§3） |
| 8 | pstore | `ramoops@c2000000` | `ramoops` | 1461 | `reserved-memory/ramoops.yaml` | `fs/pstore/ram.c` | 无（地址与 initrd 重叠风险 = 另案 `pstore-ram-initrd-overlap-20261116`） |
| 9 | 固定 regulator ×4 | `regulator-vph-pwr` / `-1v8-vddio` / `-6v1-vsp` / `-5v8-vsn` | `regulator-fixed` | 1483, 1494, 1511, 1528 | `regulator/fixed.yaml` | `regulator/fixed.c` | 无（gpio+`enable-active-high`+`always-on`+`boot-on`，写法规范） |
| 10 | SPMI PMIC RPMh regulator ×6 | `regulators-0..5` | `qcom,pm8550-rpmh-regulators`, `qcom,pm8550ve-rpmh-regulators`(×4), `qcom,pm8550vs-rpmh-regulators` | 1547, 1710, 1774, 1823, 1889, 1945 | `regulator/qcom,rpmh-regulator.yaml` | `qcom-rpmh-regulator.c` | 无（v10 cover 已声明「power 系列后续单独投」） |
| 11 | NFC（**本机无硬件**） | `nfc@8` | `st,st21nfca-i2c` | 2009 | `net/nfc/st,st21nfca.yaml` | `nfc/st21nfca/i2c.c` | 无（总线 `status="disabled"`，L2006；`PITFALLS #108`） |
| 12 | Type-C mux ×2 | `typec-mux@42`, `typec-mux@43` | `fcs,fsa4480` | 2027, 2043 | `usb/fcs,fsa4480.yaml` | `usb/typec/mux/fsa4480.c` | 无 |
| 13 | eUSB2 repeater | `redriver@4f` | `nxp,ptn3222` | 2059 | `phy/nxp,ptn3222.yaml` | `phy/phy-nxp-ptn3222.c` | 私有属性 `qcom,param-override-seq-c1`（L2067），主线 binding 无 ⇒ 需 `phy` 侧上游化或改用已有属性 |
| 14 | 触觉 ×2 | `haptic-controller@5a/5b` | `awinic,aw86937` | 2083, 2097 | **主线无**（`input/awinic,aw86927.yaml` 只到 `awinic,aw86938`；`patches/upstream/aw86927-20261027/0001` 在飞） | `input/misc/aw86927.c`（**不匹配** `aw86937`） | compatible + 私有属性 `awinic,ram-waveform-index`（§3） |
| 15 | 扬声器功放 ×2 | `amplifier@34/37` | `awinic,aw88461` | 2114, 2124 | **主线无**（`sound/awinic,aw88395.yaml` 无；`aw88461-20261201-v3` 在飞，patchwork `15039558/15039559`） | `sound/soc/codecs/aw88395*` 不含 88461 | 等 v3 合入；无新增私有属性 |
| 16 | 相机 PMIC | `pmic@2f` | `willsemi,wl2868c` | 2138 | **主线无**（`next-20261125` 有 ⇒ 7.5 合并窗口；见 `elden-dts-v11-20261126/README.md`） | **主线无** wl2868c 驱动（`git grep wl2868c -- drivers` = 0） | 等 7.5；另：日常线**缺** `vin12/vin34/vin5/vin7-supply` + `vsys-supply`（v10 已加，日常线 L2138-2200 无这些属性） |
| 17 | 背光 | `backlight@76` | `awinic,aw99706` | 2200 | `leds/backlight/awinic,aw99706.yaml` | `video/backlight/aw99706.c` | 无 |
| 18 | 后摄 VCM | `lens@c` | `giantec,gt9764` | 2268 | **主线无** | 无 | `m4-camss-*` 系列；另有私有属性 `giantec,aac-mode` / `giantec,aac-timing` |
| 19 | 后摄 | `camera@56` | `samsung,s5kjns` | 2278 | **主线无** | 无 | `m4-camss-*` 系列 |
| 20 | 前摄 | `camera@31` | `galaxycore,gc08a8` | 2316 | **主线无** | 无 | `m4-camss-*` 系列 |
| 21 | 面板 | `panel@0` | `csot,pp8807hb1-1`, `novatek,nt36536` | 2381 | `display/panel/novatek,nt36536.yaml` | `drm/panel/panel-novatek-nt36536.c` | 无（驱动面补丁 `novatek-nt36536-panel-v2-20261201` 在飞，非 DT 面） |
| 22 | WiFi | `wifi@0` | `pci17cb,110e` | 2492 | **主线无**（`net/wireless/qcom,ath12k.yaml` 只有 `pci17cb,1107`；本地改过该 yaml） | `ath12k` 无 `110e` | 私有属性 `qcom,msi-iova`（L2493）；**无上游系列**（`grep msi-iova patches/upstream` = 0） |
| 23 | 触屏 | `touchscreen@0` | `novatek,nt36536-ts` | 2660 | **主线无**（`input/touchscreen/novatek,nvt-ts.yaml` 的 enum 无 `nt36536-ts`；`nt36536-ts-20261201` 6 枚在飞） | `input/touchscreen/novatek-nvt-ts.c`（无 SPI / NT36536） | 等系列；本地已自带 `novatek,nt36536-ts.yaml`（**私有 binding**） |
| 24 | 蓝牙 | `bluetooth` | `qcom,wcn7861-bt` | 3028 | **主线无**（`net/bluetooth/qcom,wcn7850-bt.yaml` 无；本地改过） | `bluetooth/btqca.c`+`hci_qca.c` 无 7861 | 需上游（`m3-6` 只覆盖 PMU，不含 BT） |
| 25 | 声卡 | `sound` | `qcom,sm8750-sndcard`, `qcom,sm8450-sndcard` | 1125 | `sound/qcom,sm8250.yaml:33` ✓ | `sound/soc/qcom/sc8280xp.c:752` ✓（**已核，非 `sm8250.c`**） | 私有键 `widgets`（L1129 附近）不在 binding ⇒ 改用 `*-dai-link` 或补 binding |
| 26 | 音频 codec | `wcd939x` | `qcom,wcd9395-codec`, `qcom,wcd9390-codec` | 1170 | `sound/qcom,wcd939x.yaml` | ASoC codec | 无（`qcom,micbias*`/`mbhc-*` 均已在 binding） |
| 27 | SWR codec ×2 | `wcd_rx` / `wcd_tx` | `sdw20217010e00` | 3153, 3164 | `sound/qcom,wcd939x-sdw.yaml` | SoundWire | 无 |

**板文件之外还有一块**：本地 `sm8750.dtsi` 被改了 **+552/−4 行**（§6 C7），包含 `cci0/cci1`、`gpu@3d00000`、`adreno_smmu`、`qfprom/gpu_speed_bin`、`tn@109ab000` 的 `arm,primecell-periphid`、`nonposted-mmio`。这些**不是板文件内容**，进上游要走 **SoC dtsi 系列**（各自有维护者与评审），不能塞进板 DTS 系列。

---

## 2. `make CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb`：三态跑法与分类计数

跑法见 §6 C4：`git worktree add --detach /tmp/dtcon/wt HEAD` + `O=/tmp/dtcon/obj*`，跑完 `git worktree remove`，日志留在 `/tmp/dtcon/`。每轮都 `rm -f $OBJ/Documentation/devicetree/bindings/processed-schema.json` 强制重生成（`PITFALLS #696`）。

| run | schema 来源 | dtb 诊断行 | dtc `W=1` warning |
|---|---|---|---|
| **A** | 日常线原样（自带 6 新增 + 23 修改 binding） | **1** | 2 |
| **B** | 18 个被改 binding **回退 pristine 7.3.6**（6 个本地新增仍在） | **37** | 2 |
| **C** | **纯上游 7.3.6 schema**（B + 删掉 6 个本地新增） | **45** | 2 |

### 2.1 分类计数（run C，最接近「上游会看到什么」）

| 类 | 条数 | 含义 |
|---|---|---|
| **缺 binding schema**（`failed to match any schema`） | **13** | 该 compatible 主线无 schema ⇒ 节点**不做任何校验**（不是「通过」，是「没查」） |
| 根 compatible 条件不满足（`'oneOf' conditional failed`） | 1 | `/` 未进 `arm/qcom.yaml` |
| **属性名不在 binding**（`does not match any of the regexes`） | **7** | 私有属性 / 拼错 |
| **属性该节点不允许**（`Unevaluated properties are not allowed`） | **6** | 属性放错层级或未文档化 |
| **裸字节属性无类型声明**（`is not of type …`） | **14** | 缺 `$ref: /schemas/types.yaml#…`（旧式 `[xx xx]` 字节数组） |
| 数量超 binding（`is too long`） | 3 | DT 给的 items 比 schema 允许多 |
| 缺必填（`is a required property`） | 1 | `mdss` 的 `iommus` 被 `/delete-property/` 删了 |
| **合计** | **45** | |
| dtc `W=1` warning（另计） | 2 | 见 2.2 |

### 2.2 逐类实例（`文件:行`）

**缺 schema（13）** —— 全表：
`/`(lenovo,elden)、`amplifier@34`、`amplifier@37`（aw88461）、`pmic@2f`（wl2868c）、`serial@898000/bluetooth`（wcn7861-bt）、`spi@a90000/touchscreen@0`（nt36536-ts）、`haptic-controller@5a` / `@5b`（aw86937）、`cci@ac7b000/i2c-bus@0/lens@c`（gt9764）、`…/camera@56`（s5kjns）、`cci@ac7c000/…/camera@31`（gc08a8）、`isp@ad27000`（qcom,sm8750-camss）、`/wcn7861-pmu`。
⇒ 这 13 个节点在**原样 run A** 里**一条都不报**（run A 唯一那条诊断是 coresight tnoc 的 `arm,primecell-periphid`，不在这 13 个之内），因为它们的 compatible 都被「本地自带 binding」接住了。

**属性名不在 binding（7）**：
- `sm8750.dtsi` `tn@109ab000`：`arm,primecell-periphid`（`reports/…` 内有注释说明为何需要；上游 `arm/qcom,coresight-tnoc.yaml` 用 `unevaluatedProperties:false` 未放行）→ run A 唯一幸存的那 1 条。
- 板 `L2067` `redriver@4f`：`qcom,param-override-seq-c1`
- 板 `L2349-2358` `&mdss`/`&mdss_mdp`：`iommus` 挪位置导致 mdss 缺必填 + dpu 多一个（见下）
- 板 `L1129` 附近 `sound`：`widgets`
- 板 `L1294` `pmic-glink`：`qcom,battery-current-inverted`
- 板 `L3133`（apps_smmu）`qcom,preserve-boot-mappings`
- 板 `L2529-2530` `led-controller@ee00`：`power-supplies`、`qcom,battery-current-limit-microamp`、`qcom,battery-voltage-min-microvolt`（2 条诊断，同一节点）

**属性该节点不允许（6）**：`usb@a600000` 的 `ports:port@0:endpoint`（`mux-state`,`usb-role-switch`）+ `usb@a600000` 本体 19 个 `snps,*`/`dr_mode`/`phys` 等整体被判 unevaluated（`usb/qcom,snps-dwc3.yaml` 未 `$ref` `snps,dwc3-common.yaml` 的该集合）；`display-controller@ae01000` 的 `iommus`；`phy@ae95000` / `phy@ae97000` 的 `qcom,cphy-timing-ctrl`（各 1 条）；`pcie@1c00000` 的 `vdda-supply`（板 `L2470`）。

**缺必填（1）**：`display-subsystem@ae00000` 的 `iommus` —— 板 `L2349-2353` 显式 `/delete-property/ iommus`，`L2355-2358` 注释写「Keep the SMMU attachment on the DPU child as in the authoritative DTB」，并在 `&mdss_mdp` 上加回。这是**与上游 binding 直接对立的板级决定**，而且为了让 dtbs_check 闭嘴，本地把 `display/msm/mdss-common.yaml` 改成了「iommus 可以在 DPU 子节点」（§6 C9 的 diff：新增一段 `if not required iommus → patternProperties '^display-controller@…' required iommus`，并把 `iommus` 从 mdss 的必填表里拿掉）。

**数量超 binding（3）**：`clock-controller@100000 (qcom,sm8750-gcc): power-domains … is too long`（DT 给 2 个，binding 只允许 1）；`service@3 (qcom,q6apm): dais:iommus is too long`（4 个，binding 1）；`dais (qcom,q6apm-dais): iommus is too long`（同因，本地改过 `sound/qcom,q6apm-dai.yaml` 仍不够）。

**dtc `W=1` warning（2，原样 run A 也有）**：
1. `sm8750-lenovo-elden.dts:1476.29-1479.5: Warning (unit_address_vs_reg): /reserved-memory/splash_region: node has a reg … but no unit name` —— **故意的**：`L1472-1475` 注释写 ABL 硬查 `"/reserved-memory/splash_region"`，「hyphen form (splash-region) does NOT match」。⇒ 这条进上游会被要求解释/豁免（见 §5 不可上游化）。
2. `sm8750.dtsi:3553.27-3616.6: Warning (avoid_unnecessary_addr_size): …/dsi@ae96000` —— 上游 dtsi 自带（板 `L2433` 只是 override），板级改不动。

---

## 3. 驱动侧「上游规范四问」

四问 = ① binding YAML 在不在主线 ② 是否走标准子系统（无私有 ioctl/sysfs）③ 私有 DT 属性/私有 ABI 残留 ④ 要不要补 `Documentation/ABI`。
「主线」一律指 `fe6ff8d5d675c`(v7.4-rc5)；「在飞」= `patches/upstream/` 里现存的系列目录（本轮列出，不评价其进展）。

### 3.1 `DEVICE/CAPABILITIES.md` §0 桶④ 的 8 类

| 能力 | ① binding（主线） | ② 标准子系统 | ③ 私有属性/私有 ABI | ④ ABI 文档 | 要合入还缺什么 |
|---|---|---|---|---|---|
| **iris DTS**（`video-codec@aa00000`） | **有**：`media/qcom,sm8750-iris.yaml:19` | 是（V4L2 stateless decoder，`drivers/media/platform/qcom/iris/`） | 无私有属性 | 否 | 只差**板级 `&iris { status = "okay" }`**（板 `L3176-3178`）进 DTS 系列（`iris-rc5-20261130` 在飞） |
| **novatek 触屏**（`touchscreen@0`） | **无**`nt36536-ts`（主线 `novatek,nvt-ts.yaml` 只到 nt36672a） | 是（input MT-B，`novatek-nvt-ts.c`） | 无私有属性（`firmware-name` 是标准属性） | 否 | 等 `nt36536-ts-20261201`（6 枚：transport ops / SPI / 绑定改 SPI / NT36536 解码 / compatible）；我们的**本地 `novatek,nt36536-ts.yaml` 必须删掉**，否则与上游 `nvt-ts.yaml` 双 schema 冲突 |
| **aw88461 功放** | **无**（扩展 `sound/awinic,aw88395.yaml`） | 是（ASoC codec，regmap+i2c，无私有 ioctl） | 无新增私有属性（`awinic,audio-channel`/`awinic,sync-flag` 主线已有） | 否（kcontrol 即 ABI） | 等 `aw88461-20261201-v3`（已投，patchwork 15039558/15039559） |
| **WCN7861（WiFi+BT）** | **无**（PMU/BT/ath12k 三处都无） | **否**：PMU 侧 4 个 `qcom,*` 属性是**私有 ABI**；ath12k 侧 `qcom,msi-iova` 也是 | **是**：`qcom,qmp` / `qcom,pdc-init-table` / `qcom,vreg-pdc-map` / `qcom,pmu-vreg-map` / `qcom,msi-iova` | **需要**（PDC/OL-CPR 电压投票表是新的 firmware↔OS 契约，建议进 `Documentation/ABI/testing/`） | PMU：`m3-6-2026-10-13`（binding+驱动）在飞；**BT 与 ath12k 无任何上游系列**（`grep -l wcn7861 *.patch` 只命中 m3-6 的两个 PMU 文件） |
| **GPS / `gmu@3d37000` 形态** | `display/msm/gmu.yaml` 有；**但**本板 `gmu@3d37000/0x68000` vs 上游 `3d6c000` 的差异未证 | 是（adreno 消费 GMU） | `qcom,gmu` 是标准属性 | 否 | 需**实测证据**说清哪个地址对（`DEVICE/CAPABILITIES.md` §3 已记「vendor DT 就是这个值；差异方向反了」）⇒ 目前「无法核实」，见 §7 |
| **传感器 fastrpc 1 行** | `misc/qcom,fastrpc.yaml` 有（`qcom,nsessions` 也在，板 `L2606` 合法） | 是（rpmsg/fastrpc） | 无 | 否 | `sm8750-adsp-nonsecure-20261107` 在飞（`non-secure-domain`） |
| **tplg** | 不适用 DT（固件文件） | 是（ASoC topology） | 无 | 否 | 走 linux-firmware（`qcom/sm8750/LENOVO/…`），与 DT 无关 |
| **相机 sm8750 camss** | **无**（本地新增 `media/qcom,sm8750-camss.yaml`） | 是（V4L2/media controller，camss 主线已有） | **是**：sensor 侧 `giantec,aac-mode` / `giantec,aac-timing`（裸字节，schema 未定义类型） | 否 | `m4-camss-*` 系列（camss + csiphy + 3 sensor + gt9764 + wl2868c 组合）；`sm8750.dtsi` 的 `cci0/cci1` 属 SoC dtsi 系列 |

### 3.2 在飞系列（其余 5 个）

| 能力 | ① binding | ② 标准子系统 | ③ 私有残留 | ④ ABI | 缺什么 |
|---|---|---|---|---|---|
| **aw86927 / aw86937 触觉** | `input/awinic,aw86927.yaml` 有，但**只到 `aw86938`** | 是（input FF，`ff-memless`） | **是**：`awinic,ram-waveform-index`（本地加进 binding，`patches/upstream/aw86927-20261027/0001` 同时带 `AW86937`） | 否（evdev FF 已存在） | 系列合入；合入后日常线应改用上游属性名/语义 |
| **dwc3（双角色 USB-C）** | `usb/qcom,snps-dwc3.yaml` + `snps,dwc3-common.yaml` 有 | 是（UDC / typec / extcon 全标准） | **是**：`usb-psy-name`（**驱动读了**：`drivers/usb/dwc3/core.c:2237`，但 **binding 无** ⇒ 需补 binding 而非删 DT）；`ports/endpoint` 的 `mux-state`/`usb-role-switch` 未在 qcom 层放行 | 否（`power_supply` class 已存在） | `dwc3-v17-20261130` 在飞（含 binding 补 `usb-psy-name`） |
| **mdss / dpu** | `display/msm/qcom,sm8750-mdss.yaml`、`qcom,sm8650-dpu.yaml` 有 | 是（DRM/KMS） | **是**：`iommus` 放 DPU（本地放宽 `mdss-common.yaml` 才「合规」） | 否 | `m8-mdss-v5-20261114` 在飞；**要点**：必须说服 msm 维护者接受「iommus 挂 DPU」的板级事实，否则要改回 mdss 并上机复验 |
| **dsi-phy** | `phy/qcom,dsi-phy-7nm.yaml:32` 有 `qcom,sm8750-dsi-phy-3nm` | 是（phy framework） | **是**：`qcom,cphy-timing-ctrl`（裸字节，`[00 00 00 00 23 23 08 19 08 02 04 00 00 00]`，板 `L2428`/`L2464`） | 否 | `m6-dsi-phy-v3-20261126` 在飞（若上游拒收，则需改为从面板/PHY 驱动内部表推导，属「不可上游化」候选） |
| **coresight（TPDM/TPDA/TNOC/CTCU）** | `arm/qcom,coresight-tnoc.yaml`、`arm,coresight-*.yaml` 有 | 是（coresight sysfs，ABI 已有 `Documentation/ABI/testing/sysfs-bus-coresight-devices-*`，`MAINTAINERS:2856`） | `arm,primecell-periphid` 是**标准 AMBA 属性**，只是 tnoc binding `unevaluatedProperties:false` 没放行 | **否**（ABI 在 `MAINTAINERS:2856` 列出的文件里已存在） | `sm8750-tnoc-periphid-20261127` + `kaanapali-tnoc-periphid-20261127`（同族一起改 binding）+ `coresight-moduletable-20261127`（两行 `MODULE_DEVICE_TABLE`，属驱动缺陷不是 ABI） |

---

## 4. 规范层漏项清单（含「谁抓得到」）

工具面事实：`dt_binding_check` 的 STYLE 门（`Documentation/devicetree/bindings/Makefile:49-59`）调 **`scripts/dtc/dt-check-style`**，且 **`--mode=relaxed`（默认）**；`relaxed` 的定义是「只在当前树上零告警的规则子集」。因此：

| 工具 | 抓什么 | 对 DTS 有效？ |
|---|---|---|
| `dt-check-style --mode=relaxed`（门禁实际用） | 规则子集 | 有效但**几乎不报**：日常线 0 条、v10 也 0 条 |
| `dt-check-style --mode=strict`（新提交要求） | 全规则 | **日常线 914 条 / v10 39 条**（§6 C8） |
| `dtc -W…`（`CHECK_DTBS=1 W=1` 时） | 结构/命名/地址 | 2 条 |
| `dtbs_check`（schema） | 属性名/类型/必填 | 45 条（纯上游 schema 下） |
| `yamllint`（`.yamllint` 配置） | 只查 **YAML binding** | **对 .dts 无效** |

`strict` 档实测分布（日常线，914 条，§6 C8）：

| 规则 | 条数 | 代表性实例 |
|---|---|---|
| `property-order` | **592** | L24 `compatible` 应排在 `model` 之前（**model/compatible 顺序错**）；L48/L53/… `hysteresis` 应在 `temperature` 前；L34/L44 `clock-mult` 应在 `clocks` 前 |
| `required-blank-lines` | **176** | L51/L56/L61… 子节点前缺空行（thermal trips 成片） |
| `child-name-order` | **55** | L68/L113 `cooling-maps` 未按名字序；L23/L29/L38 `sleep-clk`/`bi-tcxo-*-clk` 未按名字序 |
| `continuation-alignment` | **31** | 多行属性续行对齐 |
| `line-length` | **30** | L39/L40（90/86 列）等 |
| `unused-labels` | **27** | `xo_board`/`sleep_clk`/`bi_tcxo_div2`/`camera_ldo1…` 定义了 label 但没人 `&引用` |
| `blank-lines` / `indent-consistent` | 2 / 1 | |

逐项核对（任务清单里点名的老几样）：

| 项 | 现状 | 证据 | 门禁抓得到？ | 修法 |
|---|---|---|---|---|
| **`model`/`compatible` 顺序** | **错**（`model` 在前） | 板 `L23-24`；`strict` 报 `property 'compatible' out of canonical order (should sort before 'model')` | `dt-check-style --strict` 抓得到；relaxed/dtbs_check 抓不到 | 两行对调（v10 同样错，`v10:13`） |
| **节点按地址排序** | 抽查**合规** | `&i2c5` 子节点 0x42→0x43→0x4f（L2027/2043/2059）；`&i2c6` 0x5a→0x5b（L2083/2097）；`&i2c9` 0x34→0x37（L2114/2124）；`&i2c10` 0x2f→0x76（L2138/2200） | 只有 `child-name-order`（名字序，不是地址序）；地址序**没有工具** | 保持；新增节点时人工守 |
| **`status` 缺省** | 基本规范：`status="okay"` 只出现在 dtsi 默认 `disabled` 的节点上（如 `&gpi_dma1/2`、`&qupv3_*`、`&i2c5`、`&spi4`）；`&i2c0` 显式 `disabled`（L2006，`PITFALLS #108`） | 板 40 处 `status`，其中 20 处 `okay` | 无工具 | 保持 |
| **`*-supply` 命名** | 命名合规（全 `<rail>-supply`）；**有一处属性名不在 binding**：`pcie@1c00000` 的 `vdda-supply`（L2470） | dtbs_check C：`Unevaluated properties are not allowed ('vdda-supply' was unexpected)` | dtbs_check 抓得到 | 改名到 `qcom,pcie-sm8550.yaml` 允许的名字（`vddpcie0p9/1p8`、`vddpe-3v3`、`vdda`?）或补 binding |
| **pinctrl state 命名** | 合规：`<function>-<state>-state` + `pinctrl-names="default"/"sleep"`（如 `camera_pmic_default: camera-pmic-default-state` L2776、`touch-sleep-state`） | `grep pinctrl-names` 25 处，无异常 | 无工具（命名约定） | 保持 |
| **regulator 用法** | 固定 regulator 全套 `gpio`+`enable-active-high`+`always-on`+`boot-on`（L1494-1545 三个都是）；RPMh 用 `regulator-min/max` 定值；**日常线缺**相机 PMIC 的 `vin*-supply`/`vsys-supply`（v10 已补） | 板 L2138-2200 无 `vin12/34/5/7-supply`；v10 2/2 有 | dtbs_check 不抓（binding 把这些设为可选）；人肉/v10 评审抓到了 | 把 v10 的那 5 行搬回日常线（0.2 人日） |
| **`opp-table` / `nvmem` cell 命名** | 合规：`sdhc2_opp_table`/`iris_opp_table`/`mdp_opp_table`/`mdss_dsi_opp_table`（`sm8750.dtsi:2785/3020/3409/3508`；全树共 11 个 `opp-table` 节点）+ `gpu_speed_bin: gpu-speed-bin@138` + `nvmem-cell-names="speed_bin"`（dtsi 本地新增块） | §6 C7 diff | binding 校验 `nvmem-cell-names` enum ⇒ dtbs_check 能抓 | 无 |
| **`#address-cells` 一致性** | 一处 warning：`dsi@ae96000` unnecessary `#address-cells/#size-cells`（`sm8750.dtsi:3553`，板 `L2433` override） | dtc `W=1` | dtc 抓得到 | 上游 dtsi 问题；修需改 dtsi（SoC 系列） |
| **`qcom,` 前缀用法** | **10 个 `qcom,*` 属性在主线既无 binding 也无驱动**：`qcom,preserve-boot-mappings`、`qcom,battery-current-inverted`、`qcom,msi-iova`、`qcom,cphy-timing-ctrl`、`qcom,param-override-seq-c1`、`qcom,pdc-init-table`、`qcom,vreg-pdc-map`、`qcom,pmu-vreg-map`、`qcom,battery-current-limit-microamp`/`-voltage-min-microvolt`（后两个本地改过 `leds/qcom,spmi-flash-led.yaml`）；另有 `awinic,ram-waveform-index`、`giantec,aac-mode`/`aac-timing`（非 `qcom,` 但同样是私有属性） | §6 C10 | 有 schema 的节点靠 dtbs_check；**无 schema 的节点一个都抓不到** | 逐个决定「上游化 / 删」 |
| **`chassis` / `simple-framebuffer`** | `chassis-type = "tablet"` 合规（L26）；`simple-framebuffer` **故意不写**，理由写在 `L1211-1215`（DISP_CC_MDSS_CORE_BCR reset 会把 ABL 的 fb 抽走，fbcon 会绑到死 fb） | 板 L1211-1215 | 无工具 | 保持，但 cover letter 必须写这段理由（上游会问） |

---

## 5. 结论表：三分类 + 优先级 + 预估工作量

> 工作量 = **纯人日区间**，含改 + 本地门禁 +（必要时的）一次上机复验；不含等上游排队时间。

### A. 能立刻改（不依赖上游任何动作）

| 优先级 | 事项 | 证据锚点 | 工作量 |
|---|---|---|---|
| P0 | 日常线补 `vin12/vin34/vin5/vin7-supply` + `vsys-supply`（对齐已投 v10） | 板 L2138-2200 vs v10 2/2 | 0.1–0.2 人日 |
| P0 | `pcie@1c00000` 的 `vdda-supply`（L2470）改为 binding 允许的名字 | dtbs_check C | 0.1–0.3 |
| P0 | `dt-check-style --strict` 的 `model`/`compatible` 顺序（L23-24）+ `property-order` 592 条：机械排序（含 thermal 段） | §4 表 | 1.5–3 人日（一次性脚本 + 人看 diff） |
| P1 | `strict` 的 `required-blank-lines` 176 / `line-length` 30 / `continuation-alignment` 31 / `unused-labels` 27 | §4 表 | 1–1.5 人日 |
| P1 | 删死属性：`qcom,preserve-boot-mappings`、`qcom,battery-current-inverted`（主线 binding+驱动都没有） | §6 C10 | 0.2 + 一次上机 0.5 |
| P2 | `sound` 节点的 `widgets` 键改成 `*-dai-link` 风格或本地暂留并登记 | dtbs_check B/C | 0.5–1 |
| P2 | `gcc` `power-domains` 超 1 个、`q6apm(-dai)` `iommus` 超 1 个：确认是 DT 多写还是 binding 太窄 | dtbs_check C | 0.5–1 |
| P2 | 日常线删掉**自带**的 6 个 binding（改由 `patches/upstream/` 系列承载），让本地 dtbs_check 回归「诚实红」 | §6 C6 | 0.3 |

### B. 需上游依赖（有系列在飞或等合并窗口）

| 优先级 | 事项 | 依赖 | 工作量 |
|---|---|---|---|
| P0 | board compatible `lenovo,elden` 进 `arm/qcom.yaml`（主线 24/35 → 25/35） | `elden-dts-v10-20261126`（已投；维护者 = `MAINTAINERS:ARM/QUALCOMM SUPPORT` Bjorn Andersson） | 0 |
| P0 | 相机 PMIC `wl2868c` binding+driver | 主线 `next-20261125` ⇒ 7.5 合并窗口 | 0 |
| P0 | touch `nt36536-ts`（并删本地私有 `novatek,nt36536-ts.yaml`） | `nt36536-ts-20261201`（6 枚） | 0.5（合入后收敛） |
| P1 | 触觉 `aw86937` + `awinic,ram-waveform-index` | `aw86927-20261027` / `haptics-v3-20261118` | 0.5 |
| P1 | 功放 `aw88461` | `aw88461-20261201-v3`（已投） | 0 |
| P1 | coresight `tnoc` 的 `arm,primecell-periphid`（binding 放行） | `sm8750-tnoc-periphid-20261127` + `kaanapali-tnoc-periphid-20261127` | 0.2 |
| P1 | dsi-phy `qcom,cphy-timing-ctrl` | `m6-dsi-phy-v3-20261126` | 0.5 |
| P1 | mdss/dpu `iommus` 位置（**要先定策略**：改回 mdss 并上机，还是让上游接受挂 DPU） | `m8-mdss-v5-20261114` | 1–2 + 上机 |
| P1 | dwc3 `usb-psy-name` 进 binding（驱动已读它） | `dwc3-v17-20261130` | 0 |
| P2 | camss sm8750 + 3 sensor + gt9764（含 `cci0/cci1` 进 SoC dtsi） | `m4-camss-*` 系列 | 0（等）+ 1–2（收尾对齐） |
| P2 | WCN7861 PMU 的 4 个私有属性 + BT + ath12k `110e`/`msi-iova` | PMU：`m3-6-2026-10-13`；**BT 与 ath12k 无系列（需立项）** | 1–2（写 binding+ABI 文档） + 3–5（ath12k/BT 侧） |
| P2 | iris 板级 `status="okay"` 进 DTS 系列 | `iris-rc5-20261130` | 0 |

### C. 不可上游化（或只能以「豁免 + 理由」形态存在）

| 事项 | 为什么 | 处置 |
|---|---|---|
| `/reserved-memory/splash_region` 下划线命名（板 L1476） | ABL 硬编码按 `splash_region` 查（L1472-1475 注释），与 `unit_address_vs_reg` 规则正面冲突 | 在 cover/commit log 说明「firmware ABI 固定名」；若上游坚持，则改为 `/chosen` + bootloader 参数路线（成本高，不排） |
| `mux-state` / `usb-role-switch` 放在连接器 endpoint 上 | 语义属 typec mux，放 endpoint 无 binding 支持 | 随 dwc3 v17 收敛；收敛不了就改结构 |
| `qcom,param-override-seq-c1`（ptn3222，L2067） | 纯 vendor 时序字节，无标准化可能 | 要么补 binding（需论证该序列的通用性），要么降级为驱动内置表 |
| `pcie`/`mdss` 的 `iommus` 位置分歧 | 硬件/固件事实与上游 binding 冲突 | 需实测证据与 msm 维护者讨论；不同意则「不可上游化」，只能留本地 delta |
| vendor `bl@11`/`bias@3e`、SPSS/SPU、SOCCOP、PMIC hv-haptics、双口快充选口 | 已裁决不投入（`DEVICE/CAPABILITIES.md` §5） | 不写进任何上游件 |
| PEACH BDF / novatek 固件 / awinic ACF | 不可分发的厂商二进制 | 只走本机，不进 linux-firmware |

---

## 6. Verify：实际跑过的命令 + 关键读数

工作目录约定：`R=/home/xuqianhui/y700-elden`，`ML=fe6ff8d5d675c`（v7.4-rc5，取自 `R/wt/nt36536-20261201`）。

| # | 命令（要点） | 关键读数 |
|---|---|---|
| C1 | `wc -l R/build/replay-20261129/pristine-7.3.6/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` | `3178` |
| C2 | `wc -l /tmp/dtcon/v10/sm8750-lenovo-elden.dts`（从 `patches/upstream/elden-dts-v10-20261126/v10-0002-*.patch` 的 `@@ -0,0 +1,136 @@` 段提出） | `136` |
| C3 | python 去注释后 `re.finditer(r'compatible\s*=\s*([^;]+);')` | 日常线 `props=42 strings=48 unique=35`；v10 `props=7 strings=8 unique=6` |
| C4 | `git -C …/pristine-7.3.6 worktree add --detach /tmp/dtcon/wt HEAD`；`make O=/tmp/dtcon/obj ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j6 CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb`（每轮先 `rm -f $OBJ/…/processed-schema.json`） | run A：`dtb 诊断行=1`、`dtcW=2`；run B：`37`/`2`；run C：`45`/`2` |
| C5 | `git grep -l "<compat>" $ML -- Documentation/devicetree/bindings` / `-- drivers`（35 + 约 40 个 dtsi compatible 逐个） | 11/35 无 binding；见 §1 |
| C6 | `git -C /tmp/dtcon/wt diff --name-status 41f5cbb1b HEAD -- Documentation/devicetree/bindings` | `A` 6 个（`novatek,nt36536-ts.yaml`、`galaxycore,gc08a8.yaml`、`giantec,gt9764.yaml`、`samsung,s5kjns.yaml`、`qcom,sm8750-camss.yaml`、`willsemi,wl2868c.yaml`）+ `M` 23 个 |
| C7 | `git -C /tmp/dtcon/wt diff --stat 41f5cbb1b HEAD -- arch/arm64/boot/dts/qcom/` | 板 `+3178`；`sm8750.dtsi +552/−4`；`Makefile +1` |
| C8 | `python3 scripts/dtc/dt-check-style --mode=strict <dts>` / `--mode=relaxed <dts>` | 日常线 strict **914**（property-order 592 / required-blank-lines 176 / child-name-order 55 / continuation-alignment 31 / line-length 30 / unused-labels 27 / blank-lines 2 / indent 1），relaxed **0**；v10 strict **39**，relaxed **0** |
| C9 | `git -C /tmp/dtcon/wt diff 41f5cbb1b HEAD -- Documentation/devicetree/bindings/display/msm/mdss-common.yaml Documentation/devicetree/bindings/display/msm/qcom,sm8650-dpu.yaml` | 新增「`if not required: iommus` ⇒ `display-controller@…` 必须有 iommus」，并删掉 mdss 的必填 `iommus` |
| C10 | `git grep -l -- "<prop>" $ML -- Documentation/devicetree/bindings drivers`（9 个 `qcom,*` + `awinic,ram-waveform-index` + `giantec,aac-*`） | 全部 `NONE`（唯 `usb-psy-name` 在 `drivers/usb/dwc3/core.c:2237` 被读，但 binding 无） |
| C11 | `cd R && git status --porcelain` | 见下 |

**`git status --porcelain`（收尾时，原样）**：

```
?? ".pi/plans/2026-12-01-查漏补缺派发.md"
?? archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md      <- 本轮唯一新增
?? archive/20261219-reports-old/firmware-blob-reimplementation-feasibility-20261201.md
?? archive/20261219-reports-old/touch-input-infrastructure-survey-20261201.md
```

其中只有 `archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md` 是本轮产物；另 3 个是本轮之前/同段时间**别的轮次或并发会话**留下的未跟踪文件，本轮未创建、未修改（本轮全程未对它们执行任何写操作）。
本轮的临时 worktree / obj / 日志全部在 `/tmp/dtcon/`（`wt` 已 `git worktree remove`；`obj`、`objB`、`objC`、`*.log`、`style-*.txt` 保留作证据），未污染任何仓库内目录；未 `git commit`、未改 `TASKS/`、`INDEX.md`、`patches/`。

---

## 7. 无法核实 / 残留风险 / 与任务口述的出入

1. **「35 个 compatible」口径**：我按「唯一 compatible 字符串」算出 35（属性 42 条、字符串 48 个）。若按属性计是 42 ⇒ 任何引用都请带上口径。
2. **上游形态用哪一份**：`patches/upstream/elden-dts-v11-20261126/` 里**只有 cover 文本、没有 patch**（其 `README.md` 明写「没有 DTS 改动」），所以 136 行那份从 **v10 2/2** 的 diff 段提取；`reference/upstream-pengyuluo/sm8750-lenovo-elden.dts` 是 **Pengyu 的 v2 系列（1096 行）**，不是我们的提交形态 ⇒ 未用于「上游形态」对比，仅作背景。
3. **run B/C 的 schema 是 pristine 7.3.6，不是 v7.4-rc5**：直接把 v7.4-rc5 的 binding 套到 7.3.6 dtsi 上会引入版本错配噪声。因此 §2 的 45 条是「**我们树的上游基线**会怎么说」，比真 v7.4-rc5 保守。
4. **`gmu@3d37000` vs 上游 `3d6c000`**：没有寄存器/实测证据判断哪边对，**无法核实**；本轮不给结论。
5. **ath12k `pci17cb,110e` / `qcom,msi-iova`**：主线无 binding 无驱动，`patches/upstream/` 也无系列 ⇒ 既不是「合规」也不是「在飞」，状态 = **未立项**。是否需要（以及能否）上游化取决于 QCA 侧证据，**无法核实**。
6. **`nonposted-mmio` 出现在 `pmu@240b7400`（cpu-bwmon）**（`sm8750.dtsi` 本地新增）：dtbs_check **没报**（该节点匹配的 schema 未禁止）。含义与正确性**未核实**（是 SoC 级属性误放还是真的需要），建议单列一条核查。
7. **WCN7861 BT / ath12k 的维护者路径**：只核实到 `MAINTAINERS` 里 `ARM/QUALCOMM SUPPORT`（Bjorn Andersson）与 `ARM SMMU DRIVERS`（Will Deacon）、coresight 的列表/树（`MAINTAINERS:2852-2860`）；其余子系统的维护者姓名**未逐条核实**，报「按 MAINTAINERS 现查」。
8. **功能影响未验**：本审计全是静态/构建面。§5 A 类的 P0 改动（补 supply、属性改名、排序）都**未上机**；`iommus` 位置若改回 mdss 必须上机复验（会直接影响显示与 SMMU 故障域）。

---

## 7. 父代理独立复核（2026-12-01 19:x，本报告验收）

| 复核项 | 命令/位置 | 结果 |
|---|---|---|
| 三态诊断计数 | `/tmp/dtcon/dtbs-check{,-B,-C}.log` 逐份 `grep -c 'elden.dtb: '` | **1 / 37 / 45** —— 与 §2 表逐字一致（原始日志留存，非自报） |
| 行数/compatible | 父代理先测 `wc -l`=3178、`grep -c 'compatible'`=43（含子串） vs 报告 `grep -c 'compatible ='`=42 ⇒ 口径差异已记，结论不变 | 一致 |
| 私有属性抽样 | 板 DTS `:1294` `qcom,battery-current-inverted`、`:2067` `qcom,param-override-seq-c1`、`:2493` `qcom,msi-iova`、`:3133` `qcom,preserve-boot-mappings` | 4/4 命中 |
| 上游参考件差异 | `reference/upstream-pengyuluo/…dts` = **1096 行 / 24 处**，与 v11 最小板（136/6）不是同一形态 ⇒ 已要求区分，报告 §0 按 v10 系列口径立论 | 已澄清 |
| 越界检查 | `git status --porcelain` | 仅本报告 |

---

## 7. 父代理更正（2026-12-02，来源 = `archive/20261219-reports-old/local-binding-audit-20261201.md` + 现查）

本文把「本地改过的 binding」写成 **23 个**是错的。现查（`git -C build/replay-20261129/pristine-7.3.6 diff --name-status v7.3.6-base -- Documentation/devicetree/bindings`）：

```
      6 A      # 本地新增
     18 M      # 本地修改
```

⇒ **18 改 + 6 新增 = 24 个**，与 `scripts/gate-board-dts-pure-upstream.sh` 的 `LOCAL_MODIFIED_BINDINGS`(18) + `LOCAL_ADDED_BINDINGS`(6) 数组逐项一致。run A/B/C 的诊断数（1/37/45）不受影响，只有「文件数」口径错，已就地改。
