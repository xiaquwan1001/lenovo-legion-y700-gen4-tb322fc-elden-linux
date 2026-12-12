# mobian-sm8750-7.2 退役快照（2026-12-12）

原仓（**已删**）：`~/elden-cache/build/replay-20261129/pristine-7.2.15/`（12 G，`.git` 7.7 G）
原分支 / HEAD：`mobian-sm8750-7.2` @ `ea73ed5609cf`；base = `497791a0a96b`（`Linux 7.2.15`）
同内容另两份拷贝（**同时删除**）：`build/mobian-mr-20261129/qcom-linux`（4.9 G，历史被重建、5 个提交在该仓里是**悬挂对象**，不在任何分支上）、`build/mobian-lts-deb2-20261203/pristine-7.2.15`（3.8 G，打包活件）。

## 为什么可以删（判据 = `reports/kernel-72-and-cloud-check-20261212.md` §1）

5 个本地提交的功能内容**全部**在现役 7.4 树（`~/elden-cache/wt/lts-74` @ `06781135f`）有落点：

| 提交 | 落点 |
|---|---|
| `af711f67` dsi phy `PLL_SYSTEM_MUXES` | `drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c`（反向应用 1/1 通过） |
| `ea73ed56` 面板注册 + 去 7.3-only DSC 标志 | `panel/Kconfig:693`、`panel/Makefile:69`；7.4 `panel-novatek-nt36536.c:532` 直接用 DSC 宏（旧降级手段过时） |
| `fa13c024` dirty-16 | 17 文件 16 条反向通过；`iris_vdec.c` 的 colorspace 4 行在树 |
| `48bccc69` debian 7.2.15-1 | 被 `7.2.15-2` 取代（该版本文件在本目录 0004 内） |
| `63b11105` payload v2 | 120 文件反向通过；a830 reglist 由上游 `a8xx_catalog.c` 取代；`rpmhpd.presync_floor` 是我们判死码主动删的（`reports/divergence-convergence-20261211.md` §2） |

## 本目录内容

`git format-patch --no-signature 497791a0a96b..mobian-sm8750-7.2` 的**逐字导出**（5 枚，合计 1.3 MB）＝这 5 个提交的唯一文本留档。校验：

```sh
git -C <任一 7.2 基线树> am --3way 0001-*.patch 0002-*.patch 0003-*.patch 0004-*.patch 0005-*.patch
```

（需要 `497791a0a96b`（Linux 7.2.15）为父的树；纯上游 7.2.15 tarball 即可重建，见 `~/elden-cache/build/replay-20261129/downloads/linux-7.2.15.tar.xz`。）

**不含**：任何二进制、任何构建产物、远端 fork 的历史（该仓 `git remote -v` 原本为空，只剩 `fork/mobian-sm8750-7.2` 这个 remote-tracking ref，其中 4/5 个提交曾推到 fork）。
