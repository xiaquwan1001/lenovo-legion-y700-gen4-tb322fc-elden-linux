# patches/replay-20261229-lts — elden payload v3 on LTS（基点 linux-7.2.15）

R1.2「内核长期基线落 LTS」的固化件（2026-11-29）。三枚有序补丁，在
**pristine linux-7.2.15**（kernel.org longterm，7.2.y 线）上 `git am` 全绿
即得 LTS 日常基线树；与 `patches/replay-20261229/`（7.3.6 版）同一 payload 意图，
冲突裁决按 7.2.15 的上游形态重做。

## 基点

- tarball：`linux-7.2.15.tar.xz`（USTC 镜像），sha256
  `d0f6b1d7324c937ccaeb5c4ca7084bfcf71db2edb3e2d3a31f0ad83a681809ab`
  （与镜像 `sha256sums.asc` 逐字一致）
- 本地 tag：`v7.2.15-base`（commit `cd0d1cb04`，仓库
  `build/replay-20261129/pristine-7.2.15/`，物理盘 `~/elden-cache/build/replay-20261129/`；
  不推任何远端）
- 最终态：`freeze-lts` 分支 HEAD `b3cf537fb`，162 files +16334/−719 vs 基点

## 复现命令

```sh
tar xf linux-7.2.15.tar.xz && cd linux-7.2.15
git init && git add -A && git commit -m "pristine linux-7.2.15 (sha256 d0f6b1d7…)" && git tag v7.2.15-base
git am patches/replay-20261229-lts/0001-elden-payload-v2-downstream-vk64-tree-state-cambist-.patch
git am patches/replay-20261229-lts/0002-drm-msm-dsi-phy-program-PLL_SYSTEM_MUXES-on-the-firs.patch
git am patches/replay-20261229-lts/0003-elden-dirty-16-iris-vdec-G4-board-DTS-coresight-iris.patch

# 快验
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- olddefconfig   # 拷 build/daily/.config 后
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- qcom/sm8750-lenovo-elden.dtb
```

## 补丁序列

| # | 内容 | 来源 |
|---|---|---|
| 0001 | elden payload v2（148 文件）重放到 7.2.15，**8 处冲突裁决**（见下表） | `patches/replay-20261229/0001` 重放改判 |
| 0002 | DSI PLL_SYSTEM_MUXES 首次使能修复（9 行） | 逐字重放，干净落地 |
| 0003 | dirty-16（iris vdec G4 + 板 DTS ×2 + coresight ×2）+ **iris 7.2→7.3 API 适配 4 文件** | `patches/replay-20261229/0003` + 7.3.6-elden 侧适配 |
| **0004** | **面板驱动登记 + 7.2 API 适配**（`DRM_PANEL_NOVATEK_NT36536` 的 Kconfig/Makefile/config + 去掉 7.3-only `MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT`） | 2026-12-03 T101 定因：原 payload 只拷了 `.c`，没登记 ⇒ 面板 bridge 恒 `-ENODEV` ⇒ `dsi_dev_probe()` 不走 `component_add` ⇒ 无 `card0`（树内提交 `ea73ed5609cf`） |
| **0005** | **DSC「一行所有 slice 打进一个包」backport**（`MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT` BIT(13) + `dsi_host.c` 的 `dsc_slice_per_pkt` 贯通 bytes_per_pkt/pkt_per_line/WC） | 2026-12-03 上机实测：缺这个 flag 时 4-slice 面板被拆成 4 个包 ⇒ **屏幕四条竖带（2、4 带乱码）**（用户现场照片 `~/图片/IMG_20261203_140606.jpg`）。7.2.15 无此 flag/实现，属 7.3 特性 backport |

## 冲突裁决表（0001 对 7.2.15，8 处；3-way 用 7.3.6 重放仓 blob 做 preimage）

| 文件 | 裁决 | 理由 |
|---|---|---|
| `Documentation/.../qcom,sm8750-gcc.yaml` | **取 elden**（整体取 7.3.6-elden 版） | 7.2.15 该 binding 无 power-domains 属性声明；payload 的 sm8750.dtsi 给 gcc 挂 CX+MX，binding 须自洽（minItems:1 + CX/MX） |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_encoder_phys_vid.c` | **取 elden** | 丢弃 7.2.15 旧 `drm_dsc_get_bpp_int` 行宽公式，保留 `dce_bytes_per_line` 推导（修 DSI/DPU 每行差一拍） |
| `drivers/gpu/drm/msm/dsi/dsi_manager.c` | **取 elden（按 7.2.15 API 适配）** | 7.2.15 bridge 核心无 `.pre_enable`→atomic 回退链等价物：保留 `.pre_enable/.post_disable`（一参，7.2.15 形态）+ 新增 `.atomic_enable/.atomic_disable`（两参，7.2.15 已有该 hook，核心 `atomic_enable` 存在即走 atomic 路径）；sm8750 bonded-cmd 晚使能行为不变。7.3.6-elden 的 `atomic_pre_enable` + `atomic_*_state` helpers（7.2.15 无）不采用 |
| `drivers/gpu/drm/msm/msm_iommu.c` | **取 elden**（整体取 7.3.6-elden 版） | 与 7.2.15 唯一上游差异 = ARM_DMA_USE_IOMMU 块（7.3 上游新增，payload 依赖其结构：alloc/attach 拆分 + continuous-splash 保留映射）；arm64 下宏不生效、无行为副作用 |
| `drivers/net/wireless/ath/ath12k/qmi.h` | **双方保留**（union） | 7.2.15 的 `ATH12K_FIRMWARE_MODE_OFF` 宏与 elden 的 `ATH12K_QMI_QDSS_CFG_FILE` 等新增互不冲突，全收 |
| `drivers/pmdomain/qcom/rpmhpd.c` | **双方保留**（union） | 7.2.15 的 `skip_retention_level`（上游）与 elden 的 `presync_floor`（SM8750 corner 钳制）并存，两处冲突均 union |
| `sound/soc/codecs/Makefile` | **双方保留**（union） | elden 增加 aw88399-lib/aw88461 两行，与 7.2.15 既有行不冲突 |
| `drivers/gpu/drm/panel/panel-novatek-nt36536.c` | **取 elden** | 7.2.15 上游无此文件（DU：payload 新建），整体 add |

0003 附加适配（非冲突，是 7.2.15 iris 与 7.3.6-elden 的 API 差，编译驱动出、对照 7.3.6-elden 逐文件收敛）：

| 文件 | 裁决 | 理由 |
|---|---|---|
| `iris/iris_buffer.c` | **取 elden**（=7.3.6-elden 版） | 0003 的 `iris_alloc_and_queue_additional_output_int_bufs()` 调用上游 helper `iris_get_int_buf_tbl()`；7.2.15 无该 helper（表逻辑内联），整体采用 7.3 重构（helper + `iris_get_internal_buffers` 调用它），与 7.3.6 重放完全同构 |
| `iris/iris_buffer.h` | **取 elden** | `iris_destroy_internal_buffer` 返回 `void`（7.3 API），与 .c 定义一致 |
| `iris/iris_hfi_gen1_command.c` | **适配** | 去 `ret =` 前缀（void 返回），等价 7.3.6-elden 写法 |
| `iris/iris_hfi_gen2_response.c` | **适配** | `handle_release_internal_buffer` 改 `iris_destroy_internal_buffer(...); return 0;` |

## 与 7.3.6 版（patches/replay-20261229/）的差异

1. **基点** 7.3.6 → 7.2.15：7.2.15 缺 7.3.x 上游吸收的 5 处（pcie-qcom iommu-map、q6apm pos_buf/pointer、panel Kconfig select 等），所以 msm_iommu.c/gcc.yaml 整文件取 7.3.6-elden 版（连上游块一起带上，arm64 无害）。
2. **dsi_manager**：7.3.6 版直接用全 atomic ops；LTS 版因 7.2.15 的 `atomic_*_state` helpers 不存在，改「一参 pre_enable/post_disable + 两参 atomic_enable/disable」混合形态（核心回退语义已核对 `drm_bridge.c:932/1036`）。
3. **ath12k qmi.h**：7.2.15 与 7.3.6 之间 ath12k 大改（48 行 base 差异），payload qmi 增量以 3-way 保留 7.2.15 底座 + elden 增量；`ATH12K_FIRMWARE_MODE_OFF` 宏形态保留（7.3.6 用 enum）。
4. **iris**：多出 4 文件 API 适配（见上表），7.3.6 版不需要。
5. 净差异 vs 7.2.15-base：162 files +16334/−719（7.3.6 版为 162 files +15815/−709，差值即上述上游块/API 适配）。

## 复验记录（2026-11-29）

- 干净 worktree（v7.2.15-base）`git am` 0001/0002/0003 全 rc=0，结果树与裁决树 `git diff` **0 差异**。
- 拷 `build/daily/.config`（只读）→ `olddefconfig`：`CONFIG_ARCH_QCOM=y / CONFIG_DRM_MSM=y / CONFIG_DRM_MSM_DSI=y` 全在。
- `make -j4 qcom/sm8750-lenovo-elden.dtb` rc=0，产物 **149098 B**（7.3.6 版 153136 B）。
- `make -j4 Image.gz` rc=0，**20781190 B**；`make -j4 modules` rc=0，`modules_install` 计 **1494 个 .ko**（build-slot 143004-168265 已 drop）。
- 在机 `/lib/modules/7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty` = **1505 个 .ko**（ssh 只读）；差 11 项全部可解释：7.3.1 独有新模块（nord/glymur/hawi/maili 时钟、`qcom_pas_tee`、`qcom-rng`、`v4l2-isp`、`audiocorecc-shikra`、`dct-rpp-x1` ≈ 7.3 新 SoC/子系统，7.2.15 无源）+ `drm_vram_helper`/`gpio-regmap` 构建形态（=m vs =y，olddefconfig 后 7.2.15 归并）+ `rc-videomate-m1f`↔`rc-videomate-k100`（config 改名）。
