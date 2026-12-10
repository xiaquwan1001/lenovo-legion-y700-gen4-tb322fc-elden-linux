# patches/replay-20261211 — elden 内核可重放资产（基点 linux-7.3.6，取代 `replay-20261229/`）

2026-12-11 立。动机：旧系列 `patches/replay-20261229/` 只有 3 枚，**不能**从 pristine 复现出在机树
（漏了 `battmgr` 合并与 `a830` 两枚）；本轮同时做了分叉收敛（q6apm 回移、rpmhpd 删死码），一并固化。

## 基点

- tarball `linux-7.3.6.tar.xz`（USTC 镜像），sha256 `8183d475a76a0faffa92d6cd500af421f589dfd0300a0f1060bb875e11d45723`
- 本地 tag `v7.3.6-base`（commit `41f5cbb1b`），仓 `build/replay-20261129/pristine-7.3.6`
- 分支 = `daily-736-clean`（= `41f5cbb1b` + **7 枚**，= 在机内核 `7.3.6-debug-vk189-suspend-gb479fc4471fd`）
- 注意：0001 payload 里**不含** 0007 的 arm-smmu 测宽（它原先只活在临时 worktree）⇒ 该件曾漏收、由 `check-doctor` 的
  `smr-out-of-range` 判据抓回，过程见 `reports/divergence-convergence-20261211.md` §8.1

## 复现

```sh
tar xf linux-7.3.6.tar.xz && cd linux-7.3.6
git init && git add -A && git commit -m "pristine linux-7.3.6" && git tag v7.3.6-base
for p in patches/replay-20261211/000*.patch; do git am "$p" || break; done
BOARD=arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- $BOARD   # 应先过
```

## 补丁序列（6 枚）

| # | 内容 | 来源 |
|---|---|---|
| 0001 | elden payload v2（下游 vk64 树状态 + cambist upstream parity），148 文件 | 历史 payload 固化件（`replay-20261229/0001` 同件） |
| 0002 | DSI-PHY 首次 enable 补写 `PLL_SYSTEM_MUXES`（M6，**上游未合**） | `replay-20261229/0002` |
| 0003 | dirty-16：iris vdec 系列 backport + 板 DTS + coresight | `replay-20261229/0003` |
| 0004 | battmgr：合并 `USB_ADAP_TYPE` 重复 case | 在机内核新增件（旧系列漏收） |
| 0005 | **新增** q6apm：GPR dest domain 按设备域解析（上游 ≥7.4 已含，回移） | `reports/divergence-convergence-20261211.md` §1 |
| 0006 | **新增** rpmhpd：删本树独有的 `presync_floor` 死码（文件回 pristine） | 同上 §2 |
| 0007 | **新增补遗** arm-smmu：preserve-boot-mappings 路径下实测 SMR mask 位宽（`arm_smmu_measure_smr_mask_width()`，+38） | `patches-userland/arm-smmu-preserve-mask-20261204/0001-*`；**fork-local**，勿当上游件投 |

## 与在机内核的关系

在机 `7.3.6-debug-vk189-suspend-gba87323e8009` = 本系列 + 一枚**已撤销**的 a830 chip id 前移
（`a6726a2de` 与它的 revert `ba87323e8` 内容相抵，故不进系列）。a830 的取值口径见
`reports/divergence-convergence-20261211.md` §3：7.3.6 基线取上游值 `0x44050000`，基线抬到 ≥7.4 时再切 `0x44050001`。
