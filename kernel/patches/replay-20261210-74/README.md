# patches/replay-20261210-74 — elden 重放序列重贴到 7.4-rc6（功能性分支）

2026-12-10 立（S2，见 `reports/lts-74-s2-20261210.md`）。**基点换成了 7.4**，所以与 `patches/replay-20261210/`
（基点 7.3.6，13 枚）不是同一套文件：本目录是**同一份下游功能在 7.4-rc6 上的重贴结果**。

## 基点

- 上游：torvalds **v7.4-rc6** = `292ac9b69`，tree `5f43bb84d`（7.4 尚未发布，rc 无 tarball ⇒ `git clone --depth 1 -b v7.4-rc6`，noproxy 直连 90 s）
- 本地 tag **`v7.4-base` = `a2a317968`**（父 = `v7.3.6-base`，只为让 `git am -3` 有共同祖先）
- 树：`~/elden-cache/wt/lts-74`（分支 `lts-74`，重放仓 `~/elden-cache/build/replay-20261129/pristine-7.3.6`）

## 16 枚

| # | 内容 | 与 7.3.6 版相比的差异 |
|---|---|---|
| 0001 | 板级 DTS / defconfig / binding | `qcom/Makefile` 与上游 valve-deckard 行并存 |
| 0002 | DPU/DSI/panel | `panel/Kconfig` 整篇取上游（原补丁会删上游 4 个条目）；`dpu_hw_catalog` 留 sm8750 GC 块 |
| 0003 | iris | **零冲突**，但未验证语义（framemd5 未跑） |
| 0004 | camss + 3 传感器 | `i2c/Makefile` s5kjn5/s5kjns 并存 |
| 0005 | 触屏 nt36536 | 零冲突 |
| 0006 | 触觉 aw86927 | 零冲突 |
| 0007 | 音频 q6apm/aw88461 | `audioreach.h` 取上游 + 补回 2 行 `apm_src_port` |
| 0008 | ath12k / WCN | 零冲突 |
| 0009 | WCN7861 pwrseq + BT | `hci_qca.c` 用上游 `devm_kzalloc_obj` + 我们的 `QCA_WCN7861`；pwrseq 用上游 `devm_kzalloc_objs` + 我们的 PDC/PMU 解析 |
| 0010 | dwc3 / roles / typec | `typec/mux.c` 仅空白差异 |
| 0011 | 电源/PMIC/PHY/PCIe | 零冲突 |
| 0012 | 时钟/coresight/iommu/flash-led/PSCI | `leds-qcom-flash` 保留本地 LMH 改写；`gcc-sm8750` 取上游 `driver_data` |
| 0013 | 7.4 适配：a830 chip id 降级 `0x44050000` + leds 用新 devm 助手 | 新增 |
| 0014 | `sm8750.dtsi` 去重：删掉我们补的 `gpu/gmu/gpucc/gxclkctl/adreno_smmu` 副本、`gcc power-domains` 去重 | 新增 |
| 0015 | camss 传感器跟上 7.4 `v4l2_subdev_pad_ops` 新签名（`set_fmt`/`get_selection` 加 `client_info`） | 新增；上游 7.4 的 ABI 变更，本地新驱动必须跟 |
| 0016 | 同上，`init_state` 内部调用点补 `NULL` ci（上游同类驱动都是这个写法） | 新增 |

**没有 0003（a830）这一桶**：上游 7.4 的 `drivers/gpu/drm/msm/adreno/a8xx_catalog.c` 已完整实现 a830
（nonctxt/protect/pwrup/ifpc/dyn_pwrup 全表），我们 314 行 `a6xx_catalog.c` 副本整篇被取代，只留 chip id 两行降级。

## 复现与门

```sh
git worktree add ~/elden-cache/wt/lts-74 -b lts-74 v7.4-base
cd ~/elden-cache/wt/lts-74 && git am -3 /home/xuqianhui/y700-elden/patches/replay-20261210-74/00*.patch

# 双向保留门（例外必须逐条写理由，空理由 rc=2）
python3 /home/xuqianhui/y700-elden/scripts/replay-stable-merge-gate.py \
  --tree ~/elden-cache/wt/lts-74 --our-base v7.3.6-base --our-head b479fc447 \
  --new-base v7.4-base --merged HEAD \
  --allow 'arch/arm64/boot/dts/qcom/sm8750.dtsi=重复节点被上游取代' \
  --allow 'drivers/gpu/drm/msm/adreno/a6xx_catalog.c=被上游 a8xx_catalog.c 取代' \
  --allow 'drivers/gpu/drm/msm/adreno/adreno_gpu.h=chip id 有意降级 5001->5000' \
  --allow 'drivers/leds/flash/leds-qcom-flash.c=本地改写无 v4l2_flash 数组' \
  --allow 'drivers/usb/typec/mux.c=仅空白差异' \
  --allow 'sound/soc/qcom/qdsp6/audioreach.h=上游折行，语义相同'
```

本目录的补丁**依赖 7.4-base 的上下文**，不能直接 `am` 到 7.3.6 上（要 7.3.6 用 `patches/replay-20261210/`）。
