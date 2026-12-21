# arm-smmu-preserve-mask-20261204 — T82 preserve 路径 SMR mask 带宽测量（fork-local 内核件）

> **这不是上游系列，不进 `patches/upstream/`、不外发。** 它依赖 fork 私有 ABI
> `qcom,preserve-boot-mappings`（驱动 `arm-smmu.c:2125-2126`，fork 提交 `3a3f694f2`），
> 只有在带着这个本地属性的树上才成立；commit message 末段也明写了这一点。

> 轮次：2026-12-04 第六轮 lane I（worker，**纯主机侧出件，零设备写**）。
> 定因链、方案取舍、四道门原始读数、上机判据 = `archive/20261219-reports-old/t82-preserve-mask-20261204.md`；
> 上游侧的系统性前提 = `archive/20261219-reports-old/t82-0002-smmu-smr-20261204.md` §5.3 ③ 与台账 D37。
> 生成基线 = `build/replay-20261129/pristine-7.3.6` 的 HEAD `a6726a2def8f12b625e851930149c6be8fa82146`。

## 0. 一枚补丁

| 文件 | 改动 | 为什么 |
|---|---|---|
| `0001-iommu-arm-smmu-measure-smr-mask-width.patch` | `drivers/iommu/arm/arm-smmu/arm-smmu.c`（+38 行，1 文件） | preserve 分支原来整段跳过 `arm_smmu_test_smr_masks()`，`smr_mask_mask` 只剩固件现存 SMR 的 mask OR（本机 `0x2`）⇒ DT 里 mask `0x40/0x20/0x80` 的 master 全被判 `SMR mask … out of range` 并整台丢 IOMMU 附件（基线 22 行）。补丁在**一个无固件映射的 stream matching group** 上写/读回 `SMR[30:16]`，把硬件实现的 mask 带宽并进 `smr_mask_mask`，全程 `VALID=0` 且写回原值。 |

明确**不**复用的原因（也是这枚补丁的核心）：`arm_smmu_test_smr_masks()` 的第二次写把
`streamid_mask` 塞进 `ARM_SMMU_SMR_MASK = GENMASK(31, 16)`，该宏覆盖 bit31 = `SMR.VALID`，
在已使能的 SMMU 上会把该 group 变成「匹配所有 stream」并路由到固件留下的 S2CR。

## 1. 怎么用

```bash
cd <内核树>              # 必须含本板 DTS + preserve ABI 的树（HEAD ≥ a6726a2de）
git apply --check /home/xuqianhui/y700-elden/patches-userland/arm-smmu-preserve-mask-20261204/0001-*.patch
git apply         /home/xuqianhui/y700-elden/patches-userland/arm-smmu-preserve-mask-20261204/0001-*.patch
```

- 只有 1 个 hunk 段落在 `arm_smmu_device_probe()`，1 个新函数，无头文件改动。
- 与 `dt-fixdts-20261203/0004`（同文件、`arm_smmu_probe_device()` 附近）**不重叠**，可同打；
  与 `0003`（板 DTS）无关。
- **不 commit、不 push**：设备窗用 `fastboot boot`（零写盘），重启用生产件。

## 2. 门禁（本目录这枚补丁的读数，详见报告 §4）

| 门 | 命令 | 结果 |
|---|---|---|
| `git apply --check` | 一次性 worktree @ `a6726a2de` | rc=0 |
| `checkpatch.pl --strict` | `build/daily/scripts/checkpatch.pl` | 0 errors / 0 warnings / 2 CAMELCASE checks（`ARM_SMMU_GR0_sCR0`、`ARM_SMMU_sCR0_EXIDENABLE`，树内既有宏名，`--ignore CAMELCASE` 后 rc=0） |
| `msg-style-check.py` | `python3 scripts/msg-style-check.py` | GREEN，rc=0 |
| 交叉编译 | `aarch64-linux-gnu-`，`-j4`，`arm-smmu.o` + `arm-smmu-qcom.o` | rc=0 |

sha256 = `bfb99f3b700bcae09e2d15ed54fd61e7a37cd63600f0682cb89ff30bec2b64f7`。

## 3. 成对 boot 件

`out/boot-elden-t82-preserve-mask-20261204.img`（85,848,064 B，sha256 `4947b447…`），
只打本补丁、ramdisk = 生产同代 `out/ramdisk-vk189-extracted.cpio.gz`，
UTS = `7.3.6-debug-vk189-suspend-ga6726a2def8f`（= 在机 `/lib/modules` 目录名）。
manifest = `out/boot-elden-t82-preserve-mask-20261204.manifest`（含 lane I appendix）。
