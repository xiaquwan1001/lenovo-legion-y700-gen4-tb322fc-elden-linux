# T82 D15/D16（q6apm-dai `iommus` 覆盖）：4 条是否必需 = **必需（本机现状下）** ⇒ D15/D16 判 **wontfix-DT**

> 轮次：2026-12-03（主机侧，只读；**未碰设备、未 commit、未动 `TASKS/`/`PITFALLS/`/`scripts/`/`versions/`**）。
> 树 = `build/replay-20261129/pristine-7.3.6`，HEAD `a6726a2def8f12b625e851930149c6be8fa82146`，schema 基线 tag `v7.3.6-base`。
> 前置事实照抄：`archive/20261219-reports-old/t82-fixdts-device-20261203.md` §2、`archive/20261219-reports-old/t82-fixdts-prep-20261203.md`、
> `archive/20261219-reports-old/t82-0001-coldboot-device-20261203.md`、`patches-userland/dt-fixdts-20261203/{README.md,0002-*.patch}`。

## 0. 结论（10 行）

1. **判据本身不是「方向/size 档」**：`SMR mask 0x80 out of range for SMMU (0x2)` 打印的是
   「DT 给的 SMR **匹配掩码** 0x80（bit7）超出现测硬件可用的掩码位 0x2（bit1）」，与传输方向、缓冲大小无关。
   源码 = `drivers/iommu/arm/arm-smmu/arm-smmu.c:1514-1533`（`arm_smmu_probe_device()`），
   字段布局 `arm-smmu.h:102-103`（`ARM_SMMU_SMR_MASK = GENMASK(31,16)` / `ARM_SMMU_SMR_ID = GENMASK(15,0)`）。
2. **`smr_mask_mask`（上界）在整棵树里只有两处赋值**（`grep -n smr_mask_mask drivers/iommu/arm/arm-smmu/arm-smmu.c`
   现查 = `:1025`、`:1524` 命中，另 `arm-smmu-qcom.c:552` 一处 `|=`）：
   ① `arm_smmu_test_smr_masks()` 的硬件写测（`arm-smmu.c:1025`）—— 本机**不跑**，
   因为 `arm-smmu.c:2294` `if (!smmu->preserve_boot_mappings) { arm_smmu_device_reset(); arm_smmu_test_smr_masks(); }`；
   ② 本地 preserve 分支的 `smmu->smr_mask_mask |= smmu->smrs[i].mask;`（`arm-smmu-qcom.c:552`），
   且只对 `valid` 的槽位生效（`arm-smmu-qcom.c:532-539`：`exid` 为真时判据换成 `s2cr & ARM_SMMU_S2CR_EXIDVALID`）。
   **相关结构体都是零初始化的**（`smmu->smrs[]` 见 `arm-smmu.c:1879` 的 `devm_kcalloc`，注释自述
   "Zero-initialised to mark as invalid"；`cfg` 见 `:1532` 的 `kzalloc`），
   两处都不跑 ⇒ 上界保持 0；实 measured = `0x2` ⇒ **preserve 分支确实导入过至少一条 mask=0x2 的固件流**
   （同形印证：`qcom,smmu_sde_unsec_cb` 在原厂 DTBO 与本地 dts 里都是 `iommus = <&apps_smmu 0x800 0x2>`）。
   这条 `0x2` 的解释半边留 §5 残留项 3。
3. **为什么「删 2 条」会让 0x80 撞上这个 0x2**：`iommus` 每条经 `arm_smmu_of_xlate()`（`arm-smmu.c:1648-1662`）
   压成一个 `fwspec->ids[i]`，`arm_smmu_probe_device()` 在**分配 SMR 之前**逐条校验
   （`:1515` 的 `for (i = 0; i < fwspec->num_ids; i++)`）——掩码位一旦超出 `smr_mask_mask`，整台设备
   `goto out_free` 返回 `-EINVAL`，`arm_smmu_master_alloc_smes()`（`:1082`）**根本没跑**，
   也就永远没有机会把那条 0x80 流写进硬件。删掉覆盖 ⇒ 回到 dtsi 的 `<0x1001 0x80>, <0x1041 0x20>`
   ⇒ 位 7 / 位 5 都 > `0x2` ⇒ 恒红。父块注释「Exact IDs avoid probing mask widths while preserving boot mappings」
   说的就是这件事：**mask 全写 0 ⇒ 不需要硬件支持掩码位 ⇒ probe 不被拒**。
4. 所以**这条告警不是硬件回归，是 DT 表达与本地 SMMU 分支的交互**；但它同样意味着
   **「删覆盖」这条改法在现树上必然让 q6apm-dai 失去 IOMMU 附件**（DMA 落到无流可建的路径）。
5. **4 条里「哪几条被固件用到」本轮仍未证**，而且比原计划更难判：apps_smmu 在 preserve 模式下
   **既不跑 reset 也不跑 SMR 写测**，ADSP/TFP 自建的 SMR **不在 `smmu->smrs[]` 的 Linux 侧记账里**
   （只有硬件已占用槽位被 `arm-smmu-qcom.c:530-560` 导入）⇒ **「dump smmu->smrs[]」不等于「固件真实映射表」**，
   不能拿它当「0x1081/0x1061 在用」的证据，也不能当反证。
6. 因此对「这 4 条是不是全都必需」的诚实回答 = **在本机现状（保留 `qcom,preserve-boot-mappings`）下，
   这 4 条覆盖是必需的**：删掉 ⇒ `q6apm-dai` probe 失败（音频面整条掉），已实测到 probe 期新增告警。
   **「全都必需」≠「每一条都被固件使用」**——后者未证，也不需要证，因为可选性判的是「删掉后能不能工作」。
7. **D15/D16 判 wontfix（DT 侧），理由 = 不能跟上游形状**：上游 dtsi 的 `0x80/0x20` 掩码形态
   **前提是内核跑通用 SMR 写测**（`arm-smmu_test_smr_masks()`），而本板必须让 apps_smmu **保留固件在用的流**
   （0003 的反证：动显示侧 SMMU 附件形状 = 新增 10 条 `cbfrsynra=0x800` context fault，基线 0）；
   两者同时成立时，`iommus` 只能写成精确 ID + mask 0。**这是本地私有 ABI（D37 `qcom,preserve-boot-mappings`）的下游后果**，
   不是板文件能单独合规化的项。台账改法：D15/D16 `fix-dts` → **`wontfix`**，
   理由串 = 「依赖 D37（`qcom,preserve-boot-mappings`）；D37 上游化之前，4 条精确 ID 覆盖是必需形状」。
8. **不出补丁草案**（按任务条件：只有判「可选」才出）。`dt-fixdts-20261203/0002` 建议标 `REJECTED`，
   理由与 0003 同族（改了反而新增 probe 期 SMMU 告警）。
9. **run A / run C 诊断数（纯上游 v7.3.6 schema，取既有日志计数，本轮未重编）**：
   run A = **1**（恒为与本批无关的 `tn@109ab000: arm,primecell-periphid`）；
   run C：改前 **45** → 只打 0002 **43**（−2，正好消 D15+D16）→ 三枚全打 **40**。
   **删掉 4 条覆盖 = 45→43 的唯一条件是「binding 仍放宽到 `maxItems: 4`」**；撤掉该放宽后回落到 dtsi 两条仍违
   上游 `qcom,q6apm-dai.yaml` 的 `maxItems: 2`（`git diff v7.3.6-base HEAD -- …/qcom,q6apm-dai.yaml` 现查 =
   本地把 2 改成 4）⇒ **合规半边拿不到收益**，这条与 0002 一起作废。
10. **需要上机 = 是（一次），但它是「换形状」的验证，不是「删覆盖」的验证**（判据见 §4）。
    若不想再花冷起轮：**维持现状 + D15/D16 记 wontfix**，一次都不用上机，代价 = 纯上游 schema 里这 2 条常驻 43/45。

## 1. 原文对照（证据 (a)）

| 位置 | 内容 |
|---|---|
| 板 `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts:2707-2711` | `&q6apmdai { /* Exact IDs avoid probing mask widths while preserving boot mappings. */ iommus = <&apps_smmu 0x1001 0>, <&apps_smmu 0x1081 0>, <&apps_smmu 0x1041 0>, <&apps_smmu 0x1061 0>; };` |
| dtsi `sm8750.dtsi:2380-2382`（= pristine `41f5cbb1b` `:2363-2365`，上游原样） | `q6apmdai: dais { compatible = "qcom,q6apm-dais"; iommus = <&apps_smmu 0x1001 0x80>, <&apps_smmu 0x1041 0x20>; };` |
| 上游 binding `Documentation/devicetree/bindings/sound/qcom,q6apm-dai.yaml:19-21`（pristine） | `iommus: minItems: 1 / maxItems: 2`（**required**） |
| 本地 binding 放宽 | 同文件被本地改成 `maxItems: 4`（唯一 hunk） |
| 合并后 DTB 实测（删覆盖态） | `out/dt-fixdts-20261203/merged-dtb-after.dts:1869` = `iommus = <0x29 0x1001 0x80 0x29 0x1041 0x20>;` |
| 合并后 DTB 实测（现状/基线） | `out/t82-0001-20261203/logs/13-merged-dtb-after.dts:1869` = `<0x29 0x1001 0x00 0x29 0x1081 0x00 0x29 0x1041 0x00 0x29 0x1061 0x00>` |
| 4 条 ID 的来源核对 | 上游 `qcom/` 全树里 `apps_smmu 0x1081` **只出现在 `talos.dtsi` 的 cdsp `compute-cb@1`**（音频侧无先例）；其它 SoC dtsi 的 q6apm-dais 一律是 `<0x1001 0x80>, <0x1061 或 0x1041 …>` 两条形态（`eliza/glymur/hamoa/kaanapali/sm8550/sm8650`，逐条 `grep` 命中）⇒ 板级 4 条**不是上游形状的扩展，是本地私有形状**。 |
| 原厂 DTB/DTBO | `backup/official-rom-15.10.259/dtbo.img` 拆 76 条（脚本 `reports/artifacts/t86-nt36536-v3-20261203/dtbo-parse.py`，扫描结果 = `out/t82-sound-iommu-20261203/dtbo-iommus-scan.txt`）：`76/76` 条**都不含 `qcom,q6apm` 节点**（计数行 `# entries with qcom,q6apm = 0`），68 条带 `iommus` 但只有 `0x800 0x2` / `0x801 0x0`（`qcom,smmu_sde_unsec_cb`）、`0x562 0x1`、`0x100f 0x0`（`qcom,cnss-direct-link`）、`0x192x` ⇒ 原厂音频 SMMU 流**不在 DTBO**（在 ABL 固化的 base DT / 固件里）⇒ **拿不到「原厂给音频写了哪几条流」的静态证据**（原任务书设想的取证路径本轮判为不可得，不猜）。 |

## 2. 源码链（证据 (c)：谁打印、为什么因 SID 变少而触发）

| 步 | 文件:行 | 关键代码 / 成员 |
|---|---|---|
| DT → fwspec | `drivers/iommu/arm/arm-smmu/arm-smmu.c:1648-1662` `arm_smmu_of_xlate()` | `fwid |= FIELD_PREP(ARM_SMMU_SMR_ID, args->args[0])`；`args_count>1` 时 `FIELD_PREP(ARM_SMMU_SMR_MASK, args->args[1])`；`iommu_fwspec_add_ids(dev,&fwid,1)` |
| 字段布局 | `arm-smmu.h:102-103` | `ARM_SMMU_SMR_MASK GENMASK(31,16)`、`ARM_SMMU_SMR_ID GENMASK(15,0)`（**低 16 = SID，高 16 = mask**，与 `iommus` 第二 cell 一一对应） |
| 逐条校验（告警处） | `arm-smmu.c:1514-1533` `arm_smmu_probe_device()` | `sid = FIELD_GET(ARM_SMMU_SMR_ID, fwspec->ids[i]); mask = FIELD_GET(ARM_SMMU_SMR_MASK, …)`；`if (mask & ~smmu->smr_mask_mask) dev_err(dev,"SMR mask 0x%x out of range for SMMU (0x%x)\n", mask, smmu->smr_mask_mask); goto out_free;` ⇒ **返回 `-EINVAL`，SMR 不建** |
| 上界从哪来（通用路径） | `arm-smmu.c:992-1026` `arm_smmu_test_smr_masks()` | 写 `SMRn.ID=all-1` / `MASK=all-1` 读回，得 `streamid_mask` / `smr_mask_mask`（`arm-smmu.h:324-325`） |
| 上界从哪来（本机路径） | `arm-smmu.c:2291-2296` + `arm-smmu-qcom.c:457,529-553` | `qcom,preserve-boot-mappings` ⇒ **不调** `arm_smmu_device_reset()`/`arm_smmu_test_smr_masks()`；`qcom_smmu_cfg_probe()` 改走 preserve 分支，只把**硬件里已 valid 的 SMR** 的 mask 或进 `smr_mask_mask`（`:552`），其余位保持 `arm-smmu_device_cfg_probe()` 算出的 `0x2` |
| 流真正落地的地方 | `arm-smmu.c:1082-1129` `arm_smmu_master_alloc_smes()`；`:1035-1059` `arm_smmu_find_sme()`；`:1146-1163` `arm_smmu_master_install_s2crs()` | `smrs[idx].id/mask/valid` 由 `fwspec->ids[]` 填；`find_sme` 对 `(mask & smrs[i].mask)==mask && !((id^smrs[i].id)&~smrs[i].mask)` 的已有槽位复用（含固件导入槽位）⇒ **精确 ID + mask 0 可以复用固件槽位或占空闲槽位，掩码位需求为 0** |
| 结构体成员 | `arm-smmu.h:290` `bool preserve_boot_mappings`；`:324-325` `u16 streamid_mask; u16 smr_mask_mask;`；`:391-394` `struct arm_smmu_master_cfg { … s16 smendx[]; }`；`:461-465` `INVALID_SMENDX` / `for_each_cfg_sme` | 校验循环在 `cfg` 分配**之前**，故失败时连 `smendx[]` 都没有 |
| 同类先例（同判据、非本补丁引入） | `out/t82-coldboot-20261203-124301/dmesg.txt:932-955`（基线，22 条） | `fastrpc compute-cb@*`：`SMR mask 0x40/0x20 out of range for SMMU (0x2)` ⇒ 同一个 `0x2` 上界在基线就打挂过 11 个 fastrpc cb 设备；0002 只是把音频也塞进同一失败模式 |

> **注**：任务书点名的 `drivers/iommu/arm/arm-smmu-v3/arm-smmu-v3.c` **不打印**该串。现查
> `grep -rn "out of range for SMMU" drivers/` 在 7.3.6 全树只有两处，且都在
> `drivers/iommu/arm/arm-smmu/arm-smmu.c`（`:1520` 是 `stream ID …`，`:1525` 是 `SMR mask …`）；
> apps_smmu 本身是 SMMUv2（`qcom,sm8750-smmu-500` + `arm,mmu-500`，dmesg：`SMMUv2 with: stage 1 translation …
> stream matching with 132 register groups / 83 context banks`）。v3 驱动与此告警无关，不引它。

## 3. 为什么「删 2 条」不是「合规化」而是把设备推到无附件态

- `q6apm-dai` 只有 `qcom,q6apm-dais` 一个匹配（`sound/soc/qcom/qdsp6/q6apm-dai.c:1047-1052`），
  probe 里 `of_parse_phandle_with_fixed_args(node, "iommus", 1, 0, &args)` 取**第 1 条的 args[0] & 0xF** 当 `sid`
  （`q6apm-dai.c:1035-1039`，`SID_MASK_DEFAULT 0xF` 见 `:37`），后续
  `phys = dma_buffer.addr | (pdata->sid << 32)`（`:437/:553/:563/:692`）。
  **删覆盖不影响 `sid`**（第 1 条两种形状都是 `0x1001` ⇒ `sid = 1`），影响的是**内核给不给这个 master 建 SMMU 附件**。
- 删覆盖后：`iommus` 两条的掩码 0x80/0x20 都含 `0x2` 之外的位 ⇒ `arm_smmu_probe_device()` 直接 `-EINVAL`
  ⇒ 该 device 的 `dev->iommu` 建立失败 ⇒ ADSP 侧看到的仍是自己建的流，Linux 侧却不再拥有/管理该 SMR：
  这比「多声明 2 条」更危险（原 README §2 的风险描述因此偏轻，应在台账里改成「probe 失败 + 附件缺失」）。
- 反向也成立：**保留 4 条精确 ID** 时 `mask = 0` ⇒ 校验恒过 ⇒ 每条走 `find_sme()` 复用/新分配 ⇒
  这也是 fastrpc 那 22 条告警之所以只在「dtsi 掩码形态」的设备上出现的原因。

## 4. 上机建议（若要继续，唯一值得跑的那一次）

**目的不是验 0002**（0002 已可由 §2 静态判死），而是验「**换形状**能不能既合规又不掉音频」：
把 4 条**压缩成 2 条精确 ID**（`0x1001 0x0` + `0x1041 0x0`，全 mask 0）⇒ 满足上游 binding 的
`maxItems: 2`（撤本地放宽），且不触发 `smr_mask_mask` 校验。若 PASS，D15/D16 才从 wontfix 改成 fix-dts。

- 备件：一条 2 行手改（板文件 `:2707-2711` 改成 `iommus = <&apps_smmu 0x1001 0>, <&apps_smmu 0x1041 0>;`），
  **本轮未出 `.patch`**（判「必需」时不出草案，按任务条件）。
- 冷起方式 = `fastboot boot`（零写盘）+ **64 MB 生产同代 ramdisk**
  `RAMDISK=out/ramdisk-vk189-extracted.cpio.gz`（slim busybox 会自带 `adsp.mdt error -2` + 10 条 `0x800` fault，判据不可用 = 已实测）。
  编 DTB 走 `JOBS=8 KDIR=<worktree> scripts/build-kernel.sh dtbs` → `DTB_FILE=<dtb> RAMDISK=<上面> VERSION=t82-sound-2id scripts/build-boot.sh`，
  开编前 `build-slot take y700-elden:t82-sound-iommu --jobs 8`（现查预算 26、已占 12 ⇒ 可用 −j14）。
- 判据（三段，缺一不判 PASS）：
  1. **probe**：`dmesg | grep -Ec "dais: SMR mask .* out of range|dais: Adding to iommu group"`
     ⇒ 前者 **0**（基线也是 0），后者 **1**（基线 `out/t82-coldboot-…/dmesg.txt:773` = `…:dais: Adding to iommu group 16`，必须仍为 1）。
  2. **故障面**：`dmesg | grep -c "Unhandled context fault"` = **0**（基线 0；出现 fault 时记 `cbfrsynra=`：
     落在 `0x1041`/`0x1061`/`0x1081` ⇒ 该流必需，形状不成立，回滚并转 `sound/soc/qcom` + arm-smmu 联合系列）。
  3. **音频**（先修前置，否则恒 SKIP）：`audio-path-verdict.sh --go` 的安全门要求 sink monitor 地板 ≤ −55 dBFS，
     而 droidloom 音频桥常驻把地板抬到 −37.4 dBFS（`archive/20261219-reports-old/t82-0001-coldboot-device-20261203.md` §4 已定因）
     ⇒ 上机窗需**先停 droidloom 音频桥**（`systemctl --user stop droidloom-audio` 或等价），
     再 `restart wireplumber` 让硬件 sink/source 出现，然后跑 `--go` 判 **PASS**；
     另加一条**录音**侧（DMIC：`&lpass_vamacro` + `dmic01/dmic23`，板 `:2714+`）单独录 5 s，
     专门覆盖播放判据盖不到的 capture 流。
- 判据结论映射：①②③ 全 PASS ⇒ 采纳 2 条精确 ID 形状，D15/D16 改 `fix-dts` 且本地
  `qcom,q6apm-dai.yaml` 的 `maxItems:4` 放宽可撤（−2 诊断，45→43 且不再依赖放宽）；
  任一 FAIL ⇒ **维持 4 条现状**，D15/D16 落 `wontfix`，并在 T82 里记「4 条精确 ID 是 D37 的下游必需形状」。

## 5. 未做 / 边界

- 未出补丁草案、未跑 `git apply --check`（判「必需」⇒ 按任务条件不出件）；未新建 `patches-userland/t82-sound-iommu-20261203/`。
- 未重跑 `scripts/gate-board-dts-pure-upstream.sh`：该门入口恒取树 HEAD、无「先打补丁」入口，
  且本轮无新补丁可量；§0.9 的 1/45/43/40 取自既有产物
  `out/dt-fixdts-20261203/logs/{before,only-0002,after}-runC-diag.txt`（`wc -l` = 45/43/40，差集脚本复算 =
  只消 D15/D16、新增 0）与 `…/final-runA.log`（run A = 1）。`versions/dt-pure-upstream-baseline.tsv` **未被写入**。
- 未 `git commit`、未 push、未碰设备、未外发；未动 `TASKS/`、`PITFALLS/`、`INDEX.md`、`scripts/`、`versions/`。
  本轮唯一新增文件 = 本报告 + `out/t82-sound-iommu-20261203/dtbo-iommus-scan.txt`（原厂 DTBO 76 条拆包后的
  `iommus` 清单，12 KB；拆包本身留在 `/tmp/t82-sound-dtbo/`，未入库）。
- 残留不确定项（**如实标注，不掩盖**）：
  1. 「ADSP/TFP 固件到底在用哪些音频 SID」**未证且判定为不可机判**（§0.5：preserve 模式下 Linux 无全量视图）；
     要证只能读硬件寄存器或跑 4 个单流变体（4 次冷起），性价比判为不值。
  2. 4 条里第 3/4 条（`0x1081`/`0x1061`）是否被使用未证；但「删掉会掉音频」已由 §2/§3 的 probe 失败路径静态成立。
  3. `smr_mask_mask = 0x2` 的**来源**已缩到一条：preserve 分支（`arm-smmu-qcom.c:530-553`）导入的固件流里
     只有一类 mask 位 = `0x2`。但「哪条固件流把自己的 mask 或进来的」需要读实际 SMR/S2CR 寄存器
     （或临时打印）才能定名 ⇒ 未下钻，属上机加打印的活；**不影响本轮判定**
     （判据只需要「上界 0x2 < 需要的 0x80」这一条，已由 dmesg 直接给到）。
