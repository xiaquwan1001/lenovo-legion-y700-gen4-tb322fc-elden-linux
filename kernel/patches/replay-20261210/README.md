# patches/replay-20261210 — elden 内核重放序列（按功能桶拆分，基点 linux-7.3.6）

2026-12-10 立（S0，见 `reports/upstream-divergence-plan-20261210.md` §4 S0）。
动机：旧系列 `patches/replay-20261211/` 把 **148 文件 / +15443 −674** 压在一枚 payload 提交里
（占整个下游增量的 96%），导致"想换上游/想删/想改一件"都要跟整枚提交纠缠、抬基线无法按桶分批验证、
上机翻车无法二分定位（事故先例：`reports/divergence-convergence-20261211.md` §8.1 的 arm-smmu 漏件）。
本目录 = 同一棵树按 **13 个功能桶**切开，**每枚可独立取舍**；13 枚全放后与在机树**逐字节相同**。

## 基点

- tarball `linux-7.3.6.tar.xz`（USTC 镜像），sha256 `8183d475a76a0faffa92d6cd500af421f589dfd0300a0f1060bb875e11d45723`
- 本地 tag `v7.3.6-base`（commit `41f5cbb1b`），仓 `build/replay-20261129/pristine-7.3.6`
- 目标树 = `b479fc447`（分支 `daily-736-clean`，= 在机内核 `7.3.6-debug-vk189-suspend-gb479fc4471fd`），
  其 tree hash = **`932ccecb9dfc70ba1a10300f266ee81312f90e80`**

## 复现

```sh
tar xf linux-7.3.6.tar.xz && cd linux-7.3.6
git init && git add -A && git commit -m "pristine linux-7.3.6" && git tag v7.3.6-base
for p in patches/replay-20261210/00*.patch; do git am "$p" || break; done
git rev-parse HEAD^{tree}     # 必须 = 932ccecb9dfc70ba1a10300f266ee81312f90e80
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- qcom/sm8750-lenovo-elden.dtb
```

## 13 枚（顺序即编号；桶内路径互斥，故顺序不重要，但按编号放最省事）

| # | 桶 | 文件 | 净行 | 上游 7.4-rc6 状态（逐文件比 blob sha，见报告 §1） |
|---|---|---|---|---|
| 0001 | arch/arm64 板级 DTS / defconfig 片段 / 板 compatible binding | 17 | +3891 −14 | `sm8750-lenovo-elden.dts` 上游无；`sm8750.dtsi`、`defconfig`、dts `Makefile` 上游已改 |
| 0002 | drm-msm DPU / DSI / panel | 26 | +1368 −205 | 上游大量已改（dpu catalog、`dsi_host.c`、`dsi_phy_7nm.c`、panel） |
| 0003 | GPU adreno（a830 chip id） | 2 | +314 −0 | 上游 7.4 已是 `0x44050001`；本树按 7.3.6 基线取 `0x44050000` |
| 0004 | iris 视频解码（未合系列 1222157 backport + colorspace） | 12 | +338 −35 | 上游无对应件；7.4 改的是另一主题（`formats[]` 去索引 + UBWC 门控） |
| 0005 | camss + 相机传感器（gc08a8 / s5kjns / gt9764） | 21 | +4088 −62 | `camss-csid-980.c` 上游无；camss v2 在飞 |
| 0006 | 触屏 nt36536 | 4 | +1009 −0 | 驱动与 binding 上游均无（T86 在飞） |
| 0007 | 触觉 aw86927 | 2 | +385 −45 | 上游 7.4 已改；M4-b v5 在飞 |
| 0008 | 音频 q6apm / qdsp6 / aw88461 | 11 | +647 −18 | q6apm 已按上游回移（GPR dest domain）；`aw88461.c` 上游无 |
| 0009 | ath12k / WCN 无线（三条 workaround） | 11 | +895 −14 | 上游 7.4 已改（异步 probe）；workaround 属永久本地 |
| 0010 | WCN7861 pwrseq + Bluetooth | 7 | +1174 −16 | 上游 pwrseq 只有 wcn7850；M3-6 已裁关闭 ⇒ 永久本地 |
| 0011 | USB dwc3 / roles / typec | 15 | +495 −86 | 上游 7.4 已改；M3 dwc3 v17 在飞 |
| 0012 | 电源 / PMIC / 稳压器 / PHY / PCIe | 14 | +505 −3 | `wl2868c` 到 7.5 才有；`ptn3222`、`pwrctrl-pwrseq`、`pcie-qcom` 上游已改 |
| 0013 | 时钟 / coresight / iommu / flash-led / PSCI 等杂项 | 19 | +751 −215 | `arm-smmu` 测宽、PSCI vendor reset、flash-led NTC 上游无 ⇒ 永久本地或待上游化 |

合计 **161 文件 / +15860 −713**（= `git diff --numstat v7.3.6-base..HEAD`，与 13 枚之和一致）。

**为什么某些文件"消失"**：`rpmhpd.c` 在 `029229cf2` 里被删掉本树独有的 `presync_floor` 死码后**回到 pristine**，
所以在累计 diff 里不存在、也不属于任何桶 —— 这是预期的，不是漏件。arm-smmu 测宽（`b479fc447`）在 0013 桶内。

## 验收读数（2026-12-10 22:1x CST，本机）

| 判据 | 读数 |
|---|---|
| 13 枚逐枚 `git am` | **rc=0 ×13**（干净 worktree，基点 `v7.3.6-base`） |
| 放完后树 hash | `932ccecb9dfc70ba1a10300f266ee81312f90e80` = 目标树 **MATCH** |
| 与在机 HEAD 的差异 | `git diff --stat HEAD b479fc447` = **空** |
| `make defconfig` | rc=0 |
| `qcom/sm8750-lenovo-elden.dtb` | rc=0，产物 153 136 B |
| 槽位 | `slots run s0:dtb-gate` -j6 / 4096 MB，结束自动释放 |

## 与旧系列的关系

- `patches/replay-20261211/`（7 枚：payload + DSI-PHY + dirty-16 + battmgr + q6apm + rpmhpd + arm-smmu）
  **仍可复现同一棵树**，保留作沿革；新工作（抬基线、按桶取舍、quilt 化）一律用本目录的 13 枚。
- 与 `patches/replay-20261229/`（3 枚）的关系：那套**不能**复现树（漏 battmgr/a830/q6apm/rpmhpd/arm-smmu），已由 `-20261211` 取代。
- 细分到 quilt 形态（~15–20 枚新驱动 + ~30–40 枚增量）的判据见
  `reports/mobian-7.3-rebase-preflight-r73-20261210.md` §6；本目录只做**粗切 13 桶**。

## 用法：按桶取舍

```sh
# 例：抬 7.4 时想先只保留"上游已有、我们只是增量"的桶，丢掉已能换上游的两件
git am patches/replay-20261210/000{1,2,4,5,6,7,8,9,10,11,13}-*.patch   # 跳过 0003(将随基线)、0012 需按上游重裁
```
