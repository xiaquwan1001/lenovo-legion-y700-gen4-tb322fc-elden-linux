# 内核差量表：上游最新基线 vs 在役 `g06781135f`（r96 · lane K · 2026-12-13）

> 写于 CST 2026-12-13 23:2x（`date -u` = 2026-12-13 15:2x UTC）。主机侧全程，**未上机、未刷、未 kexec**。
> 上位：`.pi/plans/2026-12-13-r96/PLAN.md` §2 K；判据口径来自 `reports/upstream-divergence-plan-20261210.md` §1/§4 S3。
> 全部数字都是本轮现取，命令在 §6，中间产物在 `out/kernel-r96/`。

## 0 一页结论

| 项 | 读数（命令原值见 §6） |
|---|---|
| 上游 mainline | **7.4-rc6**（`releases.json` `"version": "7.4-rc6"`, `"isodate": "2026-12-06"`）⇒ **就是我们的基点** |
| `v7.4-rc7` / `v7.4` / `v7.5-rc1` | **均不存在**：`git ls-remote … refs/tags/v7.4-rc7` ⇒ `fatal: 无法找到远程引用`（三个 tag 同一条报错） |
| 上游 stable / longterm / next | 7.3.8（2026-12-06）/ 6.18.67 / linux-next tag `next-20261211` 在（`refs/tags/next-20261211` 解析到 `b9e6e524…`） |
| **本机基点是上游最新发布** | 本地 tag `v7.4-base` 的 tree = `5f43bb84d5…`，上游 `v7.4-rc6` 的 tree = `5f43bb84d5…` ⇒ **逐字节同一棵树**（commit 本体我们是重建的 `a2a317968`，上游是 `292ac9b69`） |
| 上游「rc6 之后」 | torvalds `master` = `09a36f3815`，`v7.4-rc6..master` = **611 提交 / 436 文件**（全是 `for-7.4-rc7` 类 fix 合并；尚无 tag） |
| 本地增量 | `v7.4-base..HEAD` = **18 提交 / 158 文件 / +15271 −656**（`g06781135f`，与在役内核串一致） |
| 与上游的交集 | 158 文件里 **26 个上游无此文件**（A 档）、**132 个上游有**（M 档）；M 档中**只有 5 个**在 rc6 之后被上游动过 |
| 逐件判 | **等 153 / 换 5 / 删 0**（`删` 在差量表里为 0 —— 删的对象是**台账行**不是代码，见 `reports/kernel-local-cleanup-r96-20261213.md`） |
| 结论 | **抬基线这件事本轮没有可抬的对象**：7.4-rc6 之后上游只有 rc7 期的零散 fix，且 4/5 个与我们 3-way 干净、1 个（audioreach.c）需人工合。真正该动手的是 **7.5 清件**（3 件已在上游 linux-next 里） |

## 1 上游现查（三路互证）

| 取数点 | 命令 | 读数 |
|---|---|---|
| kernel.org 发布表 | `curl -sS https://www.kernel.org/releases.json` | mainline `7.4-rc6`（2026-12-06）、stable `7.3.8`（2026-12-06）、longterm `6.18.67`/`6.12.121`/`6.6.164`/`6.1.194`、`latest_stable = 7.3.8` |
| torvalds tag 列表 | `git ls-remote --tags …/torvalds/linux.git` | 最新 tag = `v7.4-rc6`（`c189fca9…` → commit `292ac9b69`）；无 `v7.4-rc7`、无 `v7.4` |
| torvalds master | `git ls-remote … refs/heads/master` | `09a36f3815fa2b8b490d085bd52abe1817fe9b25` |
| linux-next | `git ls-remote …/next/linux-next.git 'refs/tags/next-*'` | 最新 `next-20261211`（`b9e6e524…`）；`releases.json` 的 `linux-next` 栏还停在 `next-20261209`（发布表滞后 2 天） |

**判**：`7.4-rc7` 尚未打 tag，`v7.4` 与 `7.5-rc1` 都不存在 ⇒ 「抬到 7.4-rc7 / 7.5」在**今天没有落点**。可抬的只有 `master`（rc7 期的 fix 集合），而它不是 tag、不构成基线。

## 2 本地 18 枚（`v7.4-base..HEAD`，逐枚文件/行数）

| # | 提交 | 文件 | + | − |
|---|---|---|---|---|
| 1 | `99353c885` elden 0001/13: arch/arm64 板级 DTS / defconfig 片段 / 板 compatible binding | 17 | 3878 | 14 |
| 2 | `3041bb119` elden 0002/13: drm-msm DPU/DSI/panel 显示 | 25 | 1366 | 149 |
| 3 | `b4b10830a` elden 0004/13: iris 视频解码（1222157 backport + colorspace） | 12 | 338 | 35 |
| 4 | `2155f38bb` elden 0005/13: camss 与相机传感器（gc08a8/s5kjns/gt9764） | 21 | 4088 | 62 |
| 5 | `2550fe1f3` elden 0006/13: 触屏 nt36536 驱动 | 4 | 1009 | 0 |
| 6 | `ac6e67181` elden 0007/13: 触觉 aw86927 | 2 | 385 | 45 |
| 7 | `be88d7cf7` elden 0008/13: 音频 q6apm/qdsp6 与 aw88461 codec | 11 | 630 | 14 |
| 8 | `8ef7995a0` elden 0009/13: ath12k / WCN 无线 workaround | 11 | 895 | 14 |
| 9 | `ef771d708` elden 0010/13: WCN7861 pwrseq + Bluetooth | 7 | 1175 | 16 |
| 10 | `94676ed5b` elden 0011/13: USB dwc3 / roles / typec | 13 | 493 | 85 |
| 11 | `8bb05fbb7` elden 0012/13: 电源/PMIC/稳压器/PHY/PCIe | 14 | 505 | 3 |
| 12 | `d139d1196` elden 0013/13: 时钟/coresight/iommu/flash-led/PSCI 等杂项 | 19 | 752 | 217 |
| 13 | `c50063edc` elden 0014: 7.4 基线适配（a830 chip id 0x44050000、leds-qcom-flash 新 devm） | 3 | 5 | 4 |
| 14 | `20eec1dc8` elden 0015: sm8750.dtsi 按上游 7.4 去重 | 1 | 0 | 263 |
| 15 | `dece4c3a1` elden 0016: camss pad ops 新签名（set_fmt/get_selection） | 2 | 4 | 0 |
| 16 | `7a20e3cc0` elden 0016: pad ops `init_state` 补 NULL ci | 2 | 2 | 2 |
| 17 | `9dbafbc01` elden 0017: elden.dts GPU compatible 与 chip id 降级对齐 | 1 | 5 | 0 |
| 18 | `06781135f` elden 0018: elden.dts 补 zap-shader firmware-name | 1 | 8 | 0 |

合计 **18 提交 / 158 文件 / +15271 −656**（`git diff --numstat v7.4-base..HEAD | awk …`）。

## 3 逐面差量表（158 行，无遗漏）

判的口径（三选一，**没有第四种**）：
- **等** = 保持现状，本轮不动（永久本地 / 在飞 / 上游无对应）；
- **换** = 抬到指定基线时**用上游件替掉本地件**（替代 = 上游 commit 或 tag，见清件报告）；
- **删** = 现在就能删。**本表 0 行**，因为 158 个文件与 `v7.4-rc6` 的 blob **全部不同**（`identical-to-upstream-rc6 = 0`）⇒ 没有任何一件是「上游已有、我们白带」。

| 文件 | 上游 commit | 本地 commit | 判（class） |
|---|---|---|---|
| `Documentation/devicetree/bindings/arm/qcom.yaml` | 无改动（= v7.4-rc6 base） | `99353c885` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/clock/qcom,sm8750-gcc.yaml` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/display/msm/mdss-common.yaml` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/display/msm/qcom,sm8650-dpu.yaml` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/input/awinic,aw86927.yaml` | 无改动（= v7.4-rc6 base） | `ac6e67181` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/input/touchscreen/novatek,nt36536-ts.yaml` | 无此文件（v7.4-rc6） | `2550fe1f3` | 等（在飞） |
| `Documentation/devicetree/bindings/iommu/arm,smmu.yaml` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/leds/qcom,spmi-flash-led.yaml` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/media/i2c/galaxycore,gc08a8.yaml` | 无此文件（v7.4-rc6） | `2155f38bb` | 等（在飞） |
| `Documentation/devicetree/bindings/media/i2c/giantec,gt9764.yaml` | 无此文件（v7.4-rc6） | `2155f38bb` | 等（在飞） |
| `Documentation/devicetree/bindings/media/i2c/samsung,s5kjns.yaml` | 无此文件（v7.4-rc6） | `2155f38bb` | 等（在飞） |
| `Documentation/devicetree/bindings/media/qcom,sm8750-camss.yaml` | 无此文件（v7.4-rc6） | `2155f38bb` | 等（在飞） |
| `Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.yaml` | 无改动（= v7.4-rc6 base） | `ef771d708` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/net/wireless/qcom,ath12k.yaml` | 无改动（= v7.4-rc6 base） | `8ef7995a0` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/pci/qcom,pcie-sm8550.yaml` | 无改动（= v7.4-rc6 base） | `8bb05fbb7` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/phy/nxp,ptn3222.yaml` | 无改动（= v7.4-rc6 base） | `8bb05fbb7` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/phy/qcom,dsi-phy-7nm.yaml` | 无改动（= v7.4-rc6 base） | `8bb05fbb7` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/regulator/qcom,qca6390-pmu.yaml` | 无改动（= v7.4-rc6 base） | `8bb05fbb7` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/regulator/willsemi,wl2868c.yaml` | 无此文件（v7.4-rc6）；next-20261211 有 | `8bb05fbb7` | 换（永久本地→换） |
| `Documentation/devicetree/bindings/soc/qcom/qcom,pmic-glink.yaml` | 无改动（= v7.4-rc6 base） | `8bb05fbb7` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/sound/awinic,aw88395.yaml` | 无改动（= v7.4-rc6 base） | `be88d7cf7` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/sound/qcom,q6apm-dai.yaml` | 无改动（= v7.4-rc6 base） | `be88d7cf7` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/sound/qcom,sm8250.yaml` | 无改动（= v7.4-rc6 base） | `be88d7cf7` | 等（在飞/永久本地） |
| `Documentation/devicetree/bindings/usb/snps,dwc3-common.yaml` | 无改动（= v7.4-rc6 base） | `94676ed5b` | 等（在飞/永久本地） |
| `arch/arm64/Kconfig` | post-rc6: `3d2181855c9a` | `99353c885` | 等（在飞/永久本地） |
| `arch/arm64/boot/dts/qcom/Makefile` | 无改动（= v7.4-rc6 base） | `99353c885` | 等（在飞/永久本地） |
| `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` | 无此文件（v7.4-rc6）；next-20261211 有 | `99353c885` | 换（在飞→换（**带冲突**）） |
| `arch/arm64/boot/dts/qcom/sm8750.dtsi` | post-rc6: `730aae8cf388` | `99353c885` | 等（在飞/永久本地） |
| `arch/arm64/configs/android-userdata.config` | 无此文件（v7.4-rc6） | `99353c885` | 等（永久本地） |
| `arch/arm64/configs/containers.config` | 无此文件（v7.4-rc6） | `99353c885` | 等（永久本地） |
| `arch/arm64/configs/defconfig` | 无改动（= v7.4-rc6 base） | `99353c885` | 等（在飞/永久本地） |
| `arch/arm64/configs/f2fs-rootfs.config` | 无此文件（v7.4-rc6） | `99353c885` | 等（永久本地） |
| `arch/arm64/configs/ntsync.config` | 无此文件（v7.4-rc6） | `99353c885` | 等（永久本地） |
| `arch/arm64/configs/qcom-battery.config` | 无此文件（v7.4-rc6） | `99353c885` | 等（永久本地） |
| `arch/arm64/configs/qcom-bluetooth.config` | 无此文件（v7.4-rc6） | `99353c885` | 等（永久本地） |
| `arch/arm64/configs/qcom-camera.config` | 无此文件（v7.4-rc6） | `99353c885` | 等（永久本地） |
| `arch/arm64/configs/qcom-power.config` | 无此文件（v7.4-rc6） | `99353c885` | 等（永久本地） |
| `arch/arm64/configs/qcom-sensors.config` | 无此文件（v7.4-rc6） | `99353c885` | 等（永久本地） |
| `arch/arm64/configs/tablet-input.config` | 无此文件（v7.4-rc6） | `99353c885` | 等（永久本地） |
| `arch/arm64/kernel/setup.c` | 无改动（= v7.4-rc6 base） | `99353c885` | 等（在飞/永久本地） |
| `drivers/bluetooth/btqca.c` | 无改动（= v7.4-rc6 base） | `ef771d708` | 等（在飞/永久本地） |
| `drivers/bluetooth/btqca.h` | 无改动（= v7.4-rc6 base） | `ef771d708` | 等（在飞/永久本地） |
| `drivers/bluetooth/hci_qca.c` | 无改动（= v7.4-rc6 base） | `ef771d708` | 等（在飞/永久本地） |
| `drivers/clk/clk.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/clk/qcom/dispcc-sm8750.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/clk/qcom/gcc-sm8750.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/clk/qcom/gdsc.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/clk/qcom/gdsc.h` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/firmware/psci/psci.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/adreno/a8xx_catalog.c` | 无改动（= v7.4-rc6 base） | `c50063edc` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/adreno/adreno_gpu.h` | 无改动（= v7.4-rc6 base） | `c50063edc` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/disp/dpu1/catalog/dpu_12_0_sm8750.h` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_encoder.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_encoder_phys_vid.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_hw_catalog.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_hw_catalog.h` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_hw_dsc_1_2.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_kms.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_kms.h` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/dsi/dsi.h` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/dsi/dsi_host.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/dsi/dsi_manager.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/dsi/phy/dsi_phy.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/dsi/phy/dsi_phy.h` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/msm_gem.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/msm_gem.h` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/msm_gem_vma.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/msm_iommu.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/msm_kms.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/msm_mdss.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/msm_mmu.h` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/msm/registers/display/dsi.xml` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/gpu/drm/panel/panel-novatek-nt36536.c` | 无改动（= v7.4-rc6 base） | `3041bb119` | 等（在飞/永久本地） |
| `drivers/hwtracing/coresight/coresight-ctcu-core.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/hwtracing/coresight/coresight-tpda.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/input/misc/aw86927.c` | 无改动（= v7.4-rc6 base） | `ac6e67181` | 等（在飞/永久本地） |
| `drivers/input/touchscreen/Kconfig` | 无改动（= v7.4-rc6 base） | `2550fe1f3` | 等（在飞/永久本地） |
| `drivers/input/touchscreen/Makefile` | 无改动（= v7.4-rc6 base） | `2550fe1f3` | 等（在飞/永久本地） |
| `drivers/input/touchscreen/novatek-nvt36xxx-spi.c` | 无此文件（v7.4-rc6） | `2550fe1f3` | 等（在飞） |
| `drivers/iommu/arm/arm-smmu/arm-smmu-qcom.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/iommu/arm/arm-smmu/arm-smmu.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/iommu/arm/arm-smmu/arm-smmu.h` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/leds/flash/Kconfig` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/leds/flash/leds-qcom-flash.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/media/i2c/Kconfig` | 无改动（= v7.4-rc6 base） | `2155f38bb` | 等（在飞/永久本地） |
| `drivers/media/i2c/Makefile` | 无改动（= v7.4-rc6 base） | `2155f38bb` | 等（在飞/永久本地） |
| `drivers/media/i2c/gc08a8.c` | 无此文件（v7.4-rc6） | `2155f38bb` | 等（在飞） |
| `drivers/media/i2c/gt9764.c` | 无此文件（v7.4-rc6） | `2155f38bb` | 等（在飞） |
| `drivers/media/i2c/s5kjns.c` | 无此文件（v7.4-rc6） | `2155f38bb` | 等（在飞） |
| `drivers/media/mc/mc-entity.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/camss/Makefile` | 无改动（= v7.4-rc6 base） | `2155f38bb` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/camss/camss-csid-980.c` | 无此文件（v7.4-rc6） | `2155f38bb` | 等（在飞） |
| `drivers/media/platform/qcom/camss/camss-csid.c` | 无改动（= v7.4-rc6 base） | `2155f38bb` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/camss/camss-csid.h` | 无改动（= v7.4-rc6 base） | `2155f38bb` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/camss/camss-csiphy-3ph-1-0.c` | 无改动（= v7.4-rc6 base） | `2155f38bb` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/camss/camss-vfe-gen4.c` | 无此文件（v7.4-rc6） | `2155f38bb` | 等（在飞） |
| `drivers/media/platform/qcom/camss/camss-vfe.c` | 无改动（= v7.4-rc6 base） | `2155f38bb` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/camss/camss-vfe.h` | 无改动（= v7.4-rc6 base） | `2155f38bb` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/camss/camss-video.c` | 无改动（= v7.4-rc6 base） | `2155f38bb` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/camss/camss-video.h` | 无改动（= v7.4-rc6 base） | `2155f38bb` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/camss/camss.c` | 无改动（= v7.4-rc6 base） | `2155f38bb` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/camss/camss.h` | 无改动（= v7.4-rc6 base） | `2155f38bb` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/iris/iris_buffer.c` | 无改动（= v7.4-rc6 base） | `b4b10830a` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/iris/iris_buffer.h` | 无改动（= v7.4-rc6 base） | `b4b10830a` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/iris/iris_common.c` | 无改动（= v7.4-rc6 base） | `b4b10830a` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c` | 无改动（= v7.4-rc6 base） | `b4b10830a` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/iris/iris_hfi_gen2_command.c` | 无改动（= v7.4-rc6 base） | `b4b10830a` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/iris/iris_hfi_gen2_response.c` | 无改动（= v7.4-rc6 base） | `b4b10830a` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/iris/iris_instance.h` | 无改动（= v7.4-rc6 base） | `b4b10830a` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/iris/iris_vb2.c` | 无改动（= v7.4-rc6 base） | `b4b10830a` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/iris/iris_vb2.h` | 无改动（= v7.4-rc6 base） | `b4b10830a` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/iris/iris_vdec.c` | 无改动（= v7.4-rc6 base） | `b4b10830a` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/iris/iris_vdec.h` | 无改动（= v7.4-rc6 base） | `b4b10830a` | 等（在飞/永久本地） |
| `drivers/media/platform/qcom/iris/iris_vidc.c` | 无改动（= v7.4-rc6 base） | `b4b10830a` | 等（在飞/永久本地） |
| `drivers/net/wireless/ath/ath12k/core.c` | 无改动（= v7.4-rc6 base） | `8ef7995a0` | 等（在飞/永久本地） |
| `drivers/net/wireless/ath/ath12k/core.h` | 无改动（= v7.4-rc6 base） | `8ef7995a0` | 等（在飞/永久本地） |
| `drivers/net/wireless/ath/ath12k/hw.h` | 无改动（= v7.4-rc6 base） | `8ef7995a0` | 等（在飞/永久本地） |
| `drivers/net/wireless/ath/ath12k/mhi.c` | 无改动（= v7.4-rc6 base） | `8ef7995a0` | 等（在飞/永久本地） |
| `drivers/net/wireless/ath/ath12k/pci.c` | 无改动（= v7.4-rc6 base） | `8ef7995a0` | 等（在飞/永久本地） |
| `drivers/net/wireless/ath/ath12k/qmi.c` | 无改动（= v7.4-rc6 base） | `8ef7995a0` | 等（在飞/永久本地） |
| `drivers/net/wireless/ath/ath12k/qmi.h` | 无改动（= v7.4-rc6 base） | `8ef7995a0` | 等（在飞/永久本地） |
| `drivers/net/wireless/ath/ath12k/wifi7/hal.c` | 无改动（= v7.4-rc6 base） | `8ef7995a0` | 等（在飞/永久本地） |
| `drivers/net/wireless/ath/ath12k/wifi7/hw.c` | 无改动（= v7.4-rc6 base） | `8ef7995a0` | 等（在飞/永久本地） |
| `drivers/net/wireless/ath/ath12k/wifi7/pci.c` | 无改动（= v7.4-rc6 base） | `8ef7995a0` | 等（在飞/永久本地） |
| `drivers/pci/controller/dwc/pcie-qcom.c` | 无改动（= v7.4-rc6 base） | `8bb05fbb7` | 等（在飞/永久本地） |
| `drivers/pci/pwrctrl/pci-pwrctrl-pwrseq.c` | 无改动（= v7.4-rc6 base） | `8bb05fbb7` | 等（在飞/永久本地） |
| `drivers/phy/phy-nxp-ptn3222.c` | 无改动（= v7.4-rc6 base） | `8bb05fbb7` | 等（在飞/永久本地） |
| `drivers/phy/qualcomm/phy-qcom-qmp-pcie.c` | 无改动（= v7.4-rc6 base） | `8bb05fbb7` | 等（在飞/永久本地） |
| `drivers/power/sequencing/Kconfig` | 无改动（= v7.4-rc6 base） | `ef771d708` | 等（在飞/永久本地） |
| `drivers/power/sequencing/pwrseq-qcom-wcn.c` | 无改动（= v7.4-rc6 base） | `ef771d708` | 等（在飞/永久本地） |
| `drivers/power/supply/qcom_battmgr.c` | 无改动（= v7.4-rc6 base） | `8bb05fbb7` | 等（在飞/永久本地） |
| `drivers/regulator/Kconfig` | 无改动（= v7.4-rc6 base） | `8bb05fbb7` | 等（在飞/永久本地） |
| `drivers/regulator/Makefile` | 无改动（= v7.4-rc6 base） | `8bb05fbb7` | 等（在飞/永久本地） |
| `drivers/regulator/wl2868c-regulator.c` | 无此文件（v7.4-rc6）；next-20261211 有 | `8bb05fbb7` | 换（永久本地→换） |
| `drivers/usb/dwc3/core.c` | 无改动（= v7.4-rc6 base） | `94676ed5b` | 等（在飞/永久本地） |
| `drivers/usb/dwc3/core.h` | 无改动（= v7.4-rc6 base） | `94676ed5b` | 等（在飞/永久本地） |
| `drivers/usb/dwc3/debugfs.c` | 无改动（= v7.4-rc6 base） | `94676ed5b` | 等（在飞/永久本地） |
| `drivers/usb/dwc3/drd.c` | 无改动（= v7.4-rc6 base） | `94676ed5b` | 等（在飞/永久本地） |
| `drivers/usb/dwc3/dwc3-imx.c` | 无改动（= v7.4-rc6 base） | `94676ed5b` | 等（在飞/永久本地） |
| `drivers/usb/dwc3/dwc3-imx8mp.c` | 无改动（= v7.4-rc6 base） | `94676ed5b` | 等（在飞/永久本地） |
| `drivers/usb/dwc3/dwc3-qcom.c` | 无改动（= v7.4-rc6 base） | `94676ed5b` | 等（在飞/永久本地） |
| `drivers/usb/dwc3/gadget.c` | 无改动（= v7.4-rc6 base） | `94676ed5b` | 等（在飞/永久本地） |
| `drivers/usb/host/xhci-ext-caps.h` | 无改动（= v7.4-rc6 base） | `94676ed5b` | 等（在飞/永久本地） |
| `drivers/usb/host/xhci.h` | post-rc6: `b40b739367e8` | `94676ed5b` | 等（在飞/永久本地） |
| `drivers/usb/roles/class.c` | 无改动（= v7.4-rc6 base） | `94676ed5b` | 等（在飞/永久本地） |
| `drivers/usb/typec/ucsi/ucsi.c` | post-rc6: `776fae6cb476` | `94676ed5b` | 等（在飞/永久本地） |
| `drivers/video/backlight/aw99706.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |
| `include/linux/pwrseq/qcom_wcn.h` | 无此文件（v7.4-rc6） | `ef771d708` | 等（永久本地） |
| `sound/soc/codecs/Kconfig` | 无改动（= v7.4-rc6 base） | `be88d7cf7` | 等（在飞/永久本地） |
| `sound/soc/codecs/Makefile` | 无改动（= v7.4-rc6 base） | `be88d7cf7` | 等（在飞/永久本地） |
| `sound/soc/codecs/aw88461.c` | 无此文件（v7.4-rc6）；next-20261211 有 | `be88d7cf7` | 换（永久本地→换） |
| `sound/soc/qcom/qdsp6/audioreach.c` | post-rc6: `394e1d6c5ede` | `be88d7cf7` | 换（等抬基线） |
| `sound/soc/qcom/qdsp6/audioreach.h` | 无改动（= v7.4-rc6 base） | `be88d7cf7` | 等（在飞/永久本地） |
| `sound/soc/qcom/qdsp6/q6apm-dai.c` | 无改动（= v7.4-rc6 base） | `be88d7cf7` | 等（在飞/永久本地） |
| `sound/soc/qcom/qdsp6/q6apm.c` | 无改动（= v7.4-rc6 base） | `be88d7cf7` | 等（在飞/永久本地） |
| `sound/soc/qcom/qdsp6/q6apm.h` | 无改动（= v7.4-rc6 base） | `be88d7cf7` | 等（在飞/永久本地） |
| `tools/testing/selftests/drivers/ntsync/ntsync.c` | 无改动（= v7.4-rc6 base） | `d139d1196` | 等（在飞/永久本地） |

> 「上游 commit」栏三种取值：`无此文件（v7.4-rc6）`= A 档新文件；`无改动（= v7.4-rc6 base）`= 上游自基点起没碰过该文件；`post-rc6: <sha>`= 上游在 rc6 之后改过它（仅 5 个）。

## 4 上游 post-rc6 动过的 5 个文件：3-way 实测（不是猜）

方法：`git merge-file -p <本地 HEAD> <本地 v7.4-base> <上游 master>`（放大系列：本地增量 + 上游增量），rc=0 表示上游改动能干净落到我们的文件上。

| 文件 | 上游 post-rc6 提交 | 上游改动 | 3-way | 判 |
|---|---|---|---|---|
| `arch/arm64/Kconfig` | `3d2181855c9a` Revert "arm64: enable HAVE_SHARED_GPIOS for all ARM64 platforms" | −1 行 | **rc=0, conflicts=0** | 等 |
| `arch/arm64/boot/dts/qcom/sm8750.dtsi` | `730aae8cf388` arm64: dts: qcom: sm8750: Make the ADSP remote heap no-map | 1/1 | **rc=0, conflicts=0** | 等 |
| `drivers/usb/host/xhci.h` | `b40b739367e8` xhci: sideband: check virt device under xhci lock when stopping endpoints | −2 行 | **rc=0, conflicts=0** | 等 |
| `drivers/usb/typec/ucsi/ucsi.c` | `776fae6cb476` usb: typec: ucsi: Leave the mux to the altmode driver for alt mode partners | 2/1 | **rc=0, conflicts=0** | 等 |
| `sound/soc/qcom/qdsp6/audioreach.c` | `394e1d6c5ede` ASoC: qcom: audioreach: Fix payload_size in audioreach_shmem_set_media_format() | 4/4 | **rc=1, conflicts=1** | **换**（需人工合） |

`audioreach.c` 的冲突是**同修不同形**（证据）：上游把 `header->payload_size` 改成 `struct_size(cfg, channel_mapping, num_channels)` 并把三条赋值挪到 `cfg = p;` 之后；我们**已经**是同一个 `struct_size(...)` 表达式（`git diff v7.4-base..HEAD -- sound/soc/qcom/qdsp6/audioreach.c` 里那一行：
`-	header->payload_size = payload_size - sizeof(*header);` → `+	header->payload_size = struct_size(cfg, channel_mapping, num_channels);`），但赋值位置仍是旧顺序、且我们还在 alloc 里加了 apm src-port。
⇒ 抬 rc7 时的正确做法：**取上游那段**（含语句顺序），只保留我们的 `audioreach_apm_src_port` 三处增量。**不要**把两边硬拼。

## 5 门读数（每条都带原值）

### G1 `dtbs_check`：该板 0 新 WARN（先取基线再比）
同一套 schema（`obj-head`，先删 `processed-schema.json` 强制重生成，PITFALLS #696），`CHECK_DTBS=1` 单 dtb：

| run | 树 | schema 诊断行 | dtc `Warning (` | dtb 字节 |
|---|---|---|---|---|
| **BASE** | `HEAD~2` = `7a20e3cc0`（0017/0018 之前） | **1** | 0 | 153380 |
| **HEAD** | `06781135f`（在役） | **1** | 0 | 153424（+44 B = compatible + zap 两项） |
| NEGCTL-1（阴性对照 a） | HEAD + 根节点插未声明属性 `bogus-r96-negative-control;` | 1 ← **没红** | 0 | 153463 |
| NEGCTL-2（阴性对照 b） | HEAD + `xo-board` 的 `clock-frequency = <76800000>` 改成字符串 | **3** ← **红** | 0 | 153432 |
| HEAD-REVERT | 撤回注入后 | 1 | 0 | 153424 |

- 唯一那条诊断两次相同：`sm8750-lenovo-elden.dtb: tn@109ab000 (qcom,coresight-tnoc): 'arm,primecell-periphid' does not match any of the regexes: '^pinctrl-[0-9]+$'` = `reports/s2-74-device-20261211.md` §4 记的第 ③ 条（**上游 coresight schema 缺口，不在我们侧**）。
- **新 WARN = 1 − 1 = 0** ✅。注意本轮实测只有 **1** 条，不是 s2 报告的 3 条 —— 差的另外两条（`splash_region` 缺 unit name、`dsi@ae96000` 多余 cells）在 `HEAD~2` 与 `HEAD` **两次都是 0**，即它们在 0017 之前就已消失；**推断**（未逐项复验）是 0015/0016 按上游 7.4 形状重写 dtsi 时带掉的，属**变好**，不是新绿。
- **阴性对照 a 不红是重要发现**：`git apply`/dtbs_check 的根节点**不拒绝**未声明属性（root schema 未封 additionalProperties）⇒ 「dtbs_check 绿」不能当作「DTS 里没有多余属性」的证据。阴性对照 b（类型违例）立刻 +2 行 ⇒ 校验器本身是活的。

### G2 编译：`rc=0`（走 `kbuild`，自动抢 build-slot）
- 树 = `out/kernel-r96/wt-head`（worktree @ `06781135f`，**不是**在役树的脏工作区）；objdir = `out/kernel-r96/obj-build`；config = **在役 `.config` 原样**（`~/elden-cache/wt/lts-74/.config`，5052 个 `CONFIG_*`，`olddefconfig rc=0` 后 5044，差 8 行属 7.4 里已消失的符号）。
- `kbuild O=$OBJ Image.gz dtbs` ⇒ **`build rc=0`**；`-j` 实测 26（申请 28，`build-slot` 授予 26）。
- 产物：`Image.gz` **21 242 812 B**；`sm8750-lenovo-elden.dtb` **153 424 B**；`include/config/kernel.release` = `7.4.0-rc6-debug-vk206-suspend-rustbinder-g06781135fc2d`。
- 符号守卫（防 PITFALLS #899 那类「编译过但平台没链进去」）：`gcc_sm8750` **13** 处、`rpmh` **43** 处、`msm_dsi_host_init` **1** 处 ⇒ ARCH_QCOM / DRM_MSM 真在。
- **阴性对照 c**：往 `drivers/regulator/wl2868c-regulator.c` 注入未声明符号后 `make … drivers/regulator/wl2868c-regulator.o` ⇒ **rc=2**（红）；撤回后同一目标 **rc=0**。

### G3 `git apply --check`：18/18 rc=0
- `git format-patch v7.4-base..HEAD` = **18 枚**（`out/kernel-r96/series/`）；在 pristine `v7.4-base` 的 worktree（`wt-apply`）里**按序** `git apply --check` + `git apply`：**18/18 check ok，fail=0**。
- 放完后与在役 HEAD **逐 blob 相等**：`files=158 identical=158 differ=0`（`git hash-object` 对 `HEAD:<path>`）。
- **阴性对照 d**：把 0018 再 apply 一次（已应用状态下）⇒ `rc=1`（红）。

### G4 出件（下一枚 vk，**未上机**）
- `out/kernel-r96/boot-elden-vk206.img` **86 003 712 B**，sha256 `3d690ffac9534911d3bb5009a3b9ac3fc5e4d26b2f8b0a36a30a198be9738df8`（`scripts/odirect-sha.py --require-odirect`）。
  打包参数 = `scripts/build-boot.sh` 的同一组 `mkbootimg` 参数（`--header_version 2 --base 0 --kernel_offset 0x8000 …	--dtb_offset 0x01f00000`），cmdline 与在役一致（`elden_root=LABEL=linux … androidboot.slot_suffix=_b`），ramdisk = `out/ramdisk-vk181-working.cpio.gz`（PITFALLS #897 的「非 slim」件）。
  **刻意没有覆盖 `out/boot-elden.img`**（`build-boot.sh` 会 `cp -a` 到那里）；也没有写 manifest、没有 flash、没有 `fastboot boot`。

## 6 复现（全部主机侧，`timeout -k` 包裹）

```sh
# 0 上游现查
curl -sS https://www.kernel.org/releases.json | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d["latest_stable"]);[print(r["moniker"],r["version"],r["released"]["isodate"]) for r in d["releases"]]'
git ls-remote --tags https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git | grep -E 'v7\.(3|4)'
git ls-remote https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git refs/heads/master

# 1 基点等价 + 增量
T=~/elden-cache/wt/lts-74
git -C $T rev-parse v7.4-base^{tree}            # 5f43bb84d59eb5f898bce1b91796831b3a30c1c0
git -C $T log --oneline v7.4-base..HEAD | wc -l # 18
git -C $T diff --numstat v7.4-base..HEAD | awk '{a+=$1;d+=$2;n++}END{print n,a,d}'   # 158 15271 656

# 2 3-way（post-rc6 五个文件）
python3 out/kernel-r96/threeway.py arch/arm64/Kconfig arch/arm64/boot/dts/qcom/sm8750.dtsi \
        drivers/usb/host/xhci.h drivers/usb/typec/ucsi/ucsi.c sound/soc/qcom/qdsp6/audioreach.c
# 3 dtbs_check（基线 / 在役 / 阴性对照）
bash out/kernel-r96/gate-dtbs.sh out/kernel-r96/wt-base out/kernel-r96/obj-base BASE
bash out/kernel-r96/gate-dtbs.sh out/kernel-r96/wt-head out/kernel-r96/obj-head HEAD
# 4 编译
bash out/kernel-r96/gate-build2.sh
# 5 补丁序列
bash out/kernel-r96/gate-apply.sh
```

## 7 未证实 / 缺证据（诚实 SKIP）

1. **真实冲突条数**（抬到 rc7 时）：只对 5 个上游动过的文件做了 3-way；其余 127 个 M 文件上游未动 ⇒ 无冲突可言。若 rc7 打了 tag 再抬，需重跑全套。
2. **`sm8750-lenovo-elden.dts` 在 7.5 的归属**：linux-next 已有一份 **129 行**同路径版本（`ca0eb21c2777`），我们本地是 **3191 行**。谁该被谁覆盖、上游那份是否会在 7.5 前被 v13 更新——**未查证**（要问 M3-DTS 线，不在本 lane）。
3. **`dtbs_check` 对「多余属性」的盲区**（阴性对照 a 不红）是否也影响 `dt-bindings` 的 `unevaluatedProperties` 面：只在这一块板的一个节点上验过，未做全量。
4. 上游 `master` 的 611 提交里有没有别的**语义**变化与我们相关（本轮只做 blob + 5 文件 3-way 判定，不做逐文件语义对照）。
