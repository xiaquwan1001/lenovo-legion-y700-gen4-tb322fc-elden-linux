# 本地件清件表（S3「7.5 清件」逐条判：等 / 删 / 换）— r96 · lane K · 2026-12-13

> 判据来源：`reports/upstream-divergence-plan-20261210.md` §4 **S3**；台账真源 = `versions/kernel-local-ledger.tsv`；
> 替代判定 = `reports/upstream-replacement-inventory-20261211.md` §1 K1/K2/K3；机检 = `scripts/baseline-cleanup-check.py`。
> **硬口径：不许无替代删。** 每一行「删」或「换」都必须写出替代（上游 commit，或「永久本地」的明确理由 + 失效条件）。
> 本文件**不动台账**（`versions/**` 不在 lane K 写面内）—— §4 给父会话可直接执行的命令。
> 本轮所有上游读数都是 2026-12-13 15:2x UTC 现取（见 `reports/kernel-delta-r96-20261213.md` §1）。

## 0 一页结论

| 问题 | 答案 |
|---|---|
| 7.5 发布了吗 | **没有**。mainline = 7.4-rc6（2026-12-06），`v7.4-rc7`/`v7.4`/`v7.5-rc1` 三个 tag 在 torvalds 树上**都不存在**（`git ls-remote` ⇒ `fatal: 无法找到远程引用`） |
| S3 那三件现在能删吗 | **代码不能删**（上游 7.4-rc6 里没有），但**替代已在上游 linux-next 里备好**：`baseline-cleanup-check.py --upstream <next-20261211 件>` = **可删=3 / 须留=0**（rc=1，"该动手了"）；对 `v7.4-base` 同一脚本 = **须留=3**（rc=0）。⇒ 快门条件是 **7.5 落地**，不是再找证据 |
| 本轮真能动手的 | **3 条台账行**（本地已无差异 / 上游 7.4 已自带）→ 判「删」，替代在 upstream base 里；代码零改动 |
| 「换」件 | **5 件**（wl2868c 驱动+binding、aw88461 驱动、板级 dts 整件、audioreach.c），全部给了上游 commit |
| 「等」件 | 其余 34 类：在飞（camss/传感器/nt36536/dwc3/iris/battmgr）或永久本地（WCN7861/arm-smmu/psci/flash-led/ath12k/碎片 config） |
| 被设备侧阻塞的 | **a830 chip id 回 `0x44050001`**（0014/0017）：上游 7.4 早就是 5001，卡的是设备 Mesa 26.2.8-2 < 26.3.1 |

## 1 机检原值（不是我的判断，是脚本判断）

```sh
# A 侧参照 = 在役基点（7.4-rc6）
$ python3 scripts/baseline-cleanup-check.py --upstream ~/elden-cache/wt/lts-74@v7.4-base
  K1  wl2868c regulator                   须留       A=有 / B=无
  K2  fastrpc ADSP qcom,non-secure-domain 须留       A=有 / B=无
  K3  M6 DSI-PHY PLL_SYSTEM_MUXES 补写      须留       A=有 / B=无
[cleanup] 可删=0 须留=3 无本地件=0 SKIP=0
== PASS：无件可删（本地件都还必要）==                                              rc=0

# B 侧参照 = linux-next next-20261211 里对应四个文件（本轮现取，路径保留原样）
$ python3 scripts/baseline-cleanup-check.py --upstream out/kernel-r96/up-next-20261211
  K1  wl2868c regulator                   可删       A=有 / B=有
  K2  fastrpc ADSP qcom,non-secure-domain 可删       A=有 / B=有
  K3  M6 DSI-PHY PLL_SYSTEM_MUXES 补写      可删       A=有 / B=有
[cleanup] 可删=3 须留=0 无本地件=0 SKIP=0
== 有 3 件可删（上游已收）：按 ledger §1 同名行删本地件并跑 dtbs_check ==             rc=1
```

`out/kernel-r96/up-next-20261211/` 里放的 4 个文件（`curl` 自 `…/next/linux-next.git/plain/<path>?h=next-20261211`）：
`drivers/regulator/wl2868c-regulator.c` 9477 B、`Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml` 2444 B、
`arch/arm64/boot/dts/qcom/sm8750.dtsi` 173531 B、`drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c` 47734 B。

**K3 是本轮的新信息（此前台账判它「须留／等取件」）**：linux-next 里已有
`ad98aa1f1119e37a4795f5f9ce0c3e068c4947bc`「drm/msm/dsi/phy: program PLL_SYSTEM_MUXES on the first PHY enable」（作者 Xu Qianhui，2026-12-06）——
即 M6 那件**已经被 msm-next 取走**。所以 K3 的 class 应从「在飞/等取件」改成「等抬基线（≥7.5 删本地补写）」。
（证据链：rc6 的 `dsi_phy_7nm.c` 只有 2 处 `PLL_SYSTEM_MUXES` 写；next-20261211 有 **3** 处，第 3 处在 `dsi_7nm_phy_enable()` 内，位置等价于我们的补写。）

## 2 清件表（逐条：判 / 替代 / 触发）

> 行数 = 37（按「件」归并：同源的 Kconfig/Makefile 钩子并与驱动同行，A 档 26 个文件因此收成 22 行；另有 §2 symbol 级 12 行、§1b 3 行）。
> 「替代」栏三种写法：**上游 commit**（可删/可换的硬证据）· **永久本地+失效条件**（不许删，写清为什么不许）· **阻塞项**（上游已有但本机不能切）。

| # | 件（path / symbol） | 台账 class | 判 | 替代（上游 commit 或永久本地理由） | 触发 / 阻塞 |
|---|---|---|---|---|---|
| 1 | `drivers/regulator/wl2868c-regulator.c` | 等抬基线 | **换** | broonie/regulator **for-7.5 `602f57223457`**；linux-next next-20261211 已有同路径件 | v7.5 发布（≥7.5 基线） |
| 2 | `Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml` | 等抬基线 | **换** | 同上 **`84e67d2ee13f`** | 同上 |
| 3 | `drivers/regulator/{Kconfig,Makefile}` 的 wl2868c 钩子 | 等抬基线 | **换** | 随 #1（上游 Makefile 已有 `obj-$(CONFIG_REGULATOR_WL2868C) += wl2868c-regulator.o`，next 现查第 217 行） | 同上 |
| 4 | `sm8750-lenovo-elden.dts` 里的 `pmic@2f`(willsemi,wl2868c) + `wl2868c-vsys` 固定稳压器 | 在飞 | **换** | linux-next `ca0eb21c2777`（同路径 129 行版本）**已含** 这段相机 PMIC 描述 | 同上；**自带冲突**，见 #5 |
| 5 | `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts`（整件，本地 3191 行） | 在飞（M3-DTS v13 排 2026-12-21） | **换（带冲突）** | 上游 next 已有同路径件 `ca0eb21c2777`（129 行）⇒ **不能整文件覆盖**，只能以上游那份为基把本地剩余节点当增量重贴 | 同上；且必须与 M3-DTS 线对齐（见报告 §5 缺证据 2） |
| 6 | `sound/soc/codecs/aw88461.c` | 等抬基线 | **换** | broonie/sound for-7.5 **`e316e097ee60`**（驱动）；binding 增量 **`2f1e8c7f7cd3`**（awinic,aw88395: add the AW88461 variant） | 同上 |
| 7 | `sound/soc/codecs/{Kconfig,Makefile}` 的 aw88461 钩子 | 等抬基线 | **换** | 随 #6（next 现查 `snd-soc-aw88461-y := aw88461.o` 第 59 行 + obj 第 514 行） | 同上 |
| 8 | `drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c` 的 `PLL_SYSTEM_MUXES` 首次补写（K3/M6） | 在飞（等取件） | **换** | msm-next **`ad98aa1f1119`**（linux-next next-20261211 已含，函数位置等价） | 同上；**本轮 class 升级** |
| 9 | `sm8750.dtsi` ADSP fastrpc 的 `qcom,non-secure-domain`（K2/M10） | 等抬基线 | **换** | 上游 next-20261211 的 `sm8750.dtsi` 已含（2575 / 6421 两处）；台账记 M10 `6b032524be16` | 同上 |
| 10 | `sound/soc/qcom/qdsp6/audioreach.c` 的 payload_size 修法 | 未登记（本轮新发现） | **换** | 上游 **`394e1d6c5ede`**（master，rc6 之后）。本地已是同一 `struct_size()` 表达式、但语句顺序不同 ⇒ **3-way rc=1 有冲突**，抬 rc7 时取上游那段、只留我们的 apm src-port 增量 | rc7/7.4 出 tag 时 |
| 11 | `drivers/usb/typec/mux.c` 的 `fwnode_typec_switch_get()` 零初始化（台账 §2 末行） | 等抬基线 | **删（台账行）** | 上游 **`03f220903fa4`**（7.4 已带）；本轮实查该文件 blob `57149f53…` 与 `v7.4-base` **完全相同** ⇒ 本地件已不存在，行是**陈账** | 现在（零风险） |
| 12 | `audioreach_gpr_dest_domain()` 本地副本（台账 §2 行） | 等抬基线（「已回移，差异为零」） | **删（台账行）** | 上游 v7.4-rc6 已有该 inline；本轮实查 `audioreach.h` 的 diff 只有 +2 行（apm src-port 的 extern），**函数体零差异** ⇒ 陈账 | 现在（零风险） |
| 13 | `audioreach_send_cmd_sync` 返回值检查（台账 §2「待上游化」行） | 待上游化 | **删（台账行）** | 实查 `git diff v7.4-base..HEAD -- sound/soc/qcom/qdsp6/audioreach.c` 的两个 hunk 都不在该函数内 ⇒ 本地从没有这件改动（陈账）。若确实想要这条检查，得**重新立项**，不能挂在「已实现」名下 | 现在（零风险）；重立项另排 |
| 14 | a830 chip id 降级 `0x44050000`（0014，台账 §1b） | 等抬基线 | **等（阻塞）** | 替代**已就绪**：上游 v7.4-rc6 `a8xx_catalog.c` 就是 `ADRENO_CHIP_IDS(0x44050001)`（`git grep` 现查） | **阻塞 = 设备 Mesa 26.2.8-2 < 26.3.1**；切「Mesa ≥26.3.1 + DT/catalog 回 5001」才可换 |
| 15 | `&gpu { compatible = "qcom,adreno-44050000" }` 板级覆盖（0017，台账 §1b） | 永久本地 | **等（与 #14 同号联动）** | 替代 = 上游 dtsi 的 `qcom,adreno-44050001`；#14 不切，这条也不能切（否则 `find_chipid()` 查不到 catalog，vk203 的假绿/无 GPU 会复现） | 随 #14 |
| 16 | `&gpu_zap_shader { firmware-name = "qcom/sm8750/gen80000_zap.mbn" }`（0018，台账 §1b） | 永久本地 | **等（永久本地，**不可删**）** | **无上游替代可换**：7.4 把 zap 的 `firmware-name` 从 SoC dtsi **挪到板级**（固件按设备签名）⇒ 板级不给就 `-ENOENT`、GMU OOB 超时（PITFALLS #900） | 永久；只有上游再改成非板级形态才失效 |
| 17 | `panel-novatek-nt36536.c` 的 124 行超前（force_hz/165 Hz/backlight 前置） | 在飞 | **等** | 上游有该驱动但形态不同；替代 = 抬基线时**以上游为基重贴**（不是删） | N2/M3 评审结论 |
| 18 | `drivers/media/platform/qcom/camss/*`（camss SM8750 v2 系列 18 文件） | 在飞 | **等** | 上游 `camss-csid-980.c`/`camss-vfe-gen4.c` 与 binding **v7.4-rc6 与 next 都没有**（本轮 404 逐个查过） | M4 系列合入 |
| 19 | `drivers/media/i2c/{gc08a8,s5kjns,gt9764}.c` + 3 个 binding | 在飞 | **等** | 同上，上游 404 | M4 传感器/VCM 件合入 |
| 20 | `drivers/input/touchscreen/novatek-nvt36xxx-spi.c` + binding | 在飞 | **等** | 上游 404（T86 v5 已投 7 封 / 250，v6 未投） | T86 v6 实投 + 上机 evtest |
| 21 | `include/linux/pwrseq/qcom_wcn.h` + `pwrseq-qcom-wcn` WCN7861 分片 | 永久本地 | **等（永久本地）** | 上游只有 wcn7850 的 pwrseq；WCN7861 板支持分片 **2026-11-29 用户裁决关闭 M3-6** ⇒ 无替代、也不许删 | 用户重开 M3-6 |
| 22 | `arm_smmu_measure_smr_mask_width()`（arm-smmu.c，H2 HOLD） | 永久本地 | **等（永久本地）** | preserve-boot-mappings 路径下 SMR 位宽；上游无对应；`check-doctor` 的 `smr-out-of-range` 就是它的判据 | H2 解冻 + 有 reproducer |
| 23 | PSCI `SYSTEM_RESET2` vendor-reset（psci.c） | 永久本地 | **等（永久本地）** | reboot2 进 fastboot/EDL 的唯一内核路径 ⇒ **不能换，只能上游化**（已在 §7 立项面） | 上游化落地 |
| 24 | `leds-qcom-flash.c` NTC 温度保护 | 永久本地 | **等（永久本地）** | 板级热设计，上游无对应 | 板级设计变更 |
| 25 | ath12k 三条 workaround（MHI 3000 ms / rescan 饥饿 / VHT 降级） | 永久本地 | **等** | 上游异步 probe 落地后复核；本轮 master 未动 `ath12k/hw.h`（不在 5 个 post-rc6 文件里） | 上游异步 probe 进 tree |
| 26 | `dwc3` v17 系列（13 文件） | 在飞 | **等** | 冻结态（plan §5：别在 dwc3 区再叠本地改） | M3 维护者取件（ping 2026-12-16） |
| 27 | iris 12 文件（1222157 backport + colorspace） | 在飞 | **等** | 上游改的是另一主题（`formats[]`/UBWC），**不能覆盖**（plan §5 明列） | 1222157 系列合入 |
| 28 | `qcom_battmgr.c` SM8750 + current_inverted | 在飞 | **等** | A2 battmgr v3 在飞（ping 已到期） | M2 维护者取件 |
| 29 | `drivers/usb/typec/mux.c` 以外的 typec/UCSI 本地增量 | 永久本地 | **等** | 本轮实测上游 `ucsi.c` 有 post-rc6 改动 `776fae6cb476`，与我们 **3-way rc=0** ⇒ 等它自己进来即可 | rc7 |
| 30 | `arch/arm64/configs/*.config` 11 个碎片 | 永久本地 | **等（永久本地）** | 上游无「碎片 config」形态；改碎片必须过 `scripts/check-modular-config.sh` | 形态不变即不复核 |
| 31 | `drivers/phy/phy-nxp-ptn3222.c` 红驱动/方向控制 | 永久本地 | **等** | 上游该文件已改，抬基线时以上游为基重贴 | 抬基线 |
| 32 | `tools/testing/selftests/drivers/ntsync/ntsync.c` 增量 | 永久本地 | **等** | ntsync 是本机容器形态前提，上游不收这部分 | 形态不变 |
| 33 | `sound/soc/qcom/qdsp6/{q6apm*.c,audioreach.h}` 的 apm src-port（`audioreach_set/get_apm_src_port`） | 未登记（本轮新发现） | **等（本地刚需）** | 上游无此概念：SM8750 ADSP 只应答下游静态 client port；**无替代** | 上游若引入 per-graph src port 再说 |
| 34 | `arch/arm64/boot/dts/qcom/Makefile` 的 elden 行 | 在飞 | **换** | 随 #5（上游 next 已有该 dtb 的 Makefile 行，同 commit `ca0eb21c2777`） | v7.5 |
| 35 | `Documentation/devicetree/bindings/arm/qcom.yaml` 的 lenovo,elden | 在飞 | **换** | 随 #5（上游已收 `lenovo,elden` compatible） | v7.5 |
| 36 | 其余 12 个「上游已有文件上的板级增量」（`dpu_encoder_phys_vid.c` 行宽、`dsi_manager.c` bonded 全 atomic、`msm_iommu.c` splash HOLD、`gdsc/clk` 板级增量…） | 在飞/永久本地 | **等** | 逐条见台账 §2/§2b；没有一条在 7.4-rc6 里有替代 | 各自触发条件 |
| 37 | `versions/kernel-local-ledger.tsv` 里 `recheck` 列已到期的 3 条（#11/#12/#13） | — | **删（台账行）** | 见 #11–#13 | 现在 |

## 3 现在就能执行的清单（本 lane 不动台账，命令给父会话）

**A. 这三条是「陈账」，删行零风险（先做，2 分钟）**

```sh
# A1 逐条核对「本地已无差异」（两条命令都必须给出预期读数再删）
git -C ~/elden-cache/wt/lts-74 diff --numstat v7.4-base..HEAD -- drivers/usb/typec/mux.c
#   → 应为空（本轮实测：blob 57149f53… 与 v7.4-base 相同）
git -C ~/elden-cache/wt/lts-74 diff v7.4-base..HEAD -- sound/soc/qcom/qdsp6/audioreach.h sound/soc/qcom/qdsp6/audioreach.c
#   → 只应有 apm src-port 三处 + payload_size 一行；不得出现 audioreach_gpr_dest_domain / send_cmd_sync 的函数体
# A2 删 versions/kernel-local-ledger.tsv 里这三行（父会话写面；只删行，不重排、不动其它列）
#   - drivers/usb/typec/mux.c  fwnode_typec_switch_get() sw_devs[] 零初始化
#   - sound/soc/qcom/qdsp6/audioreach.c  audioreach_gpr_dest_domain()
#   - sound/soc/qcom/qdsp6/audioreach.c  send_cmd_sync 返回值检查
python3 scripts/kernel-local-ledger.py --check    # 删完必须仍 rc=0（A 档覆盖门）
```

**B. 改 class / 补替代（同一次编辑里做完，避免台账与报告分叉）**

| 行 | 现在 | 改成 | 理由指针 |
|---|---|---|---|
| K3 = `dsi_phy_7nm.c` PLL_SYSTEM_MUXES | 台账里挂在「在飞/等取件」 | **等抬基线**，upstream 列写 `msm-next ad98aa1f1119（linux-next next-20261211 已含）` | 本文件 §1 |
| K1 wl2868c 两行 | 等抬基线 | 不变，但在 note 里补「**已在 linux-next 出现**，快门条件 = v7.5 tag」 | 本文件 §1 |
| K2 fastrpc | 等抬基线 | 不变，note 补「next-20261211 的 sm8750.dtsi 已含」 | 本文件 §1 |
| 新增：`audioreach.c` payload_size | 无 | **等抬基线**（upstream `394e1d6c5ede`，3-way 有冲突） | delta 报告 §4 |
| 新增：`audioreach_apm_src_port` | 无 | **永久本地**（上游无概念） | 本文件 #33 |

**C. ≥7.5 落地当天（一条命令判、然后删）**

```sh
python3 scripts/baseline-cleanup-check.py --upstream <7.5 工作树>   # 期望 可删=3（rc=1 = 该动手）
# K1: 删 drivers/regulator/wl2868c-regulator.c + willsemi,wl2868c.yaml + Kconfig/Makefile 钩子
# K2: 删 sm8750.dtsi 的两处 qcom,non-secure-domain（先确认上游两处都在）
# K3: 删 dsi_phy_7nm.c 里我们的补写块（保留上游那一行）
# 附：删 sound/soc/codecs/aw88461.c + 钩子；板 dts 以上游 ca0eb21c2777 那份为基重贴
git -C <7.5 树> grep -l wl2868c          # 期望：只剩上游路径（驱动/binding/Kconfig/Makefile/dts 各 1）
bash out/kernel-r96/gate-dtbs.sh <7.5 树> <obj> 7.5-POST-CLEAN   # 期望诊断数 ≤ 1（coresight schema 那条）
```

## 4 不许无替代删：本轮被这条挡住的三处

1. **`&gpu_zap_shader` firmware-name（0018）**：看着像「上游把这件事做了」，实际上游是把它**交给了板级**——删了就 `-ENOENT`。理由落 `PITFALLS #900`。
2. **`qcom_wcn.h` / WCN7861 pwrseq**：M3-6 已裁关闭 ⇒ 上游永不收，删了 BT/WiFi 起不来。
3. **a830 chip id 5000**：上游 5001 是「替代」，但**设备侧 Mesa 26.2.8-2 不认 830v1** ⇒ 有替代也不能现在换（`divergence-convergence` §4 的事故同因）。

## 5 矛盾 / 未证实

1. **`sm8750-lenovo-elden.dts` 的双版本**：上游 linux-next 的同路径件只有 **129 行**，本地 **3191 行**。`ca0eb21c2777` 是「add Lenovo Legion Y700 Gen4」——看起来是早期版本，但**台账写 M3-DTS v13 排 2026-12-21、未投**。两者矛盾未解（本 lane 无 M3-DTS 线索）；7.5 前必须问清，否则重贴基座选错。
2. **`kernel.org/releases.json` 的 linux-next 栏滞后**（`next-20261209`），而 `refs/tags/next-20261211` 实际存在 ⇒ 判「next 里有什么」一律用 `git ls-remote`/`plain` 实取，不用发布表。
3. **K3 的替代是行为等价而非逐字相同**：`ad98aa1f1119` 没有我们那段注释、且上下文行序略有差异（`de-assert digital and pll power down` 块在前）。删本地件后应跑一次上机面板判据（本 lane 不上机 ⇒ 交给设备 lane）。
4. **a830 的替换前提未现查**：设备 Mesa 版本取自 `reports/s2-74-device-20261211.md`（26.2.8-2），本轮**没有**上机复核；Mesa ≥26.3.1 是否已进 Debian sid 也未查（属用户态 lane）。
