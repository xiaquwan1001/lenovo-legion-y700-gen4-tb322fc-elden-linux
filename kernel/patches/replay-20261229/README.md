# patches/replay-20261229 — elden payload v3（基点 linux-7.3.6）

R1.0「内核可重放资产」固化件（2026-11-29，P1 lane）。三枚有序补丁，在
**pristine linux-7.3.6** 上 `git am` 全绿即得与在机 7.3.1 功能等价的树。

## 基点

- tarball：`linux-7.3.6.tar.xz`（USTC 镜像），sha256
  `8183d475a76a0faffa92d6cd500af421f589dfd0300a0f1060bb875e11d45723`
- 本地 tag：`v7.3.6-base`（commit `41f5cbb1b`，仓库
  `build/replay-20261129/pristine-7.3.6/`，不推任何远端）

## 复现命令

```sh
# 1. 基点（一次性）
tar xf linux-7.3.6.tar.xz && cd linux-7.3.6
git init && git add -A && git commit -m "pristine linux-7.3.6 (sha256 8183d475…)" && git tag v7.3.6-base

# 2. payload 序列（干净 worktree 复验 rc 全 0）
git am patches/replay-20261229/0001-elden-payload-v2-downstream-vk64-tree-state-cambist-.patch
git am patches/replay-20261229/0002-drm-msm-dsi-phy-program-PLL_SYSTEM_MUXES-on-the-firs.patch
git am patches/replay-20261229/0003-elden-dirty-16-iris-vdec-G4-elden-board-DTS-coresigh.patch

# 3. 快验
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- qcom/sm8750-lenovo-elden.dtb
```

## 补丁序列

| # | 内容 | 来源 |
|---|---|---|
| 0001 | elden payload v2（148 文件 +15513/−700）+ 冲突裁决 | `patches/replay-2026-10-17/0001` |
| 0002 | DSI PLL_SYSTEM_MUXES 首次使能修复（9 行） | `patches/replay-2026-10-17/0002`，逐字重放 |
| 0003 | dirty-16：iris vdec G4（12 文件）+ elden 板 DTS ×2 + coresight ×2 | `build/daily` 工作区 2026-11-27 dirty diff（只读取） |

## 冲突裁决表（0001 对 7.3.2–7.3.6 stable 漂移，7 处；0003 对 7.3.6，1 处）

| 文件 | 裁决 | 理由 |
|---|---|---|
| `drivers/pci/controller/dwc/pcie-qcom.c` | **上游优先** | 7.3.6 已有更通用的 iommu-map 变长 cell 解析（含 4-cell legacy 回退），是下游改动的超集 |
| `sound/soc/qcom/qdsp6/q6apm.c` hunk hw_ptr/pos_mask/unmap-token | **上游优先** | pos_buf / APM_MMAP_TOKEN 机制 7.3.6 已上游化，等价 |
| `sound/soc/qcom/qdsp6/q6apm-dai.c` pointer | **上游优先** | 7.3.6 重写为 push/pull pos-buffer 路径 + `% runtime->periods`，取代下游旧公式 |
| `drivers/gpu/drm/panel/Kconfig`（NT36536 select 行） | **上游优先** | select DRM_DISPLAY_DSC_HELPER/HELPER 7.3.6 已有；仅差一句 module help 文本，丢弃 |
| `drivers/bluetooth/btqca.c` | **取 elden** | WCN7861 不置 inband-sleep 位（`soc_type != QCA_WCN7861` 守卫）；上游 7.3.6 无 WCN7861 特判，但已含 elden DEEP_SLEEP 注释块（随补丁落地） |
| `Documentation/.../qcom,sm8750-gcc.yaml` | **取 elden** | payload 的 `sm8750.dtsi` 给 gcc 挂 CX+MX，binding 须 `minItems:1` + 两 item 才自洽 |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_encoder_phys_vid.c` | **取 elden** | DSC 行宽改由 `dce_bytes_per_line` 推导（修 DSI/DPU 每行差一拍）；上游仍是旧公式 |
| `sound/soc/qcom/qdsp6/q6apm.c` apm_probe | **双方保留** | 保留上游 `q6apm_get_apm_state()`，并加 elden `audioreach_set_apm_src_port(gdev->svc.id)`（SM8750 ADSP 只答下游静态端口；7.3.6 有 setter 无 caller，且 API 名从 `svc_id` 改为 `svc.id`） |
| `drivers/media/platform/qcom/iris/iris_vidc.c`（dirty 0003） | **上游优先** | `plat:`→`platform:` hunk 已被 7.3.6 吸收（故 0003 为 +363/−35，非 +364/−36） |

## 与 payload v2（patches/replay-2026-10-17/0001）的差异

1. 落点从「7.3.1 下游 fork 树」变为「pristine 7.3.6」：stable 已吸收 pcie-qcom/q6apm/panel 等 5 处，payload 不再携带（见上表「上游优先」行）。
2. elden 特有 4 处（btqca / gcc-binding / dpu-DSC / q6apm src-port）手工重落，其中 q6apm probe 适配 7.3.6 API（`gdev->svc.id`）。
3. `patches/local/` 12 目录与 `patches/` 根 13 枚编号补丁**未**并入本序列（工单范围只到 payload v2 + dirty-16；重组留给 R1.1 `kernel-replay.sh`）。

## 复验记录（2026-11-29）

- 干净 worktree（v7.3.6-base）`git am` 0001/0002/0003 全部 rc=0，结果树与裁决树逐文件一致。
- `make defconfig` rc=0；`make qcom/sm8750-lenovo-elden.dtb` rc=0，产物 **153136 B**。
- `git fsck --connectivity-only` rc=0。
