# D9 备料报告：`iommu/arm/arm-smmu: trust the masks of live SMRs`（v0，未发）

> 台账 = `.pi/pending/ledger.jsonl` **D9**。本报告替代 lane f 子代理的失败产出（该子代理把整棵树当成 diff
> 生成了一枚 1.7 GB 的 patch 并让 `checkpatch` 跑到 4.5 GB 内存后挂死，父代理已 kill 并接手重做）。
> 时间 = 2026-12-04 20:4x–20:5x CST。**零外发：未发信、未建 MR、未评论。**

## 1. 结论

这条是真问题、可上游、改动小：**上游 `arm_smmu_test_smr_masks()` 只用一枚空闲 SMR 测 mask 位宽，
不把 probe 期已经活在硬件里的 SMR mask 并进 `smr_mask_mask`**，于是 `arm_smmu_probe_device()` 的
`mask & ~smr_mask_mask` 校验会拒掉固件已经在用的合法 mask。备件 = 1 文件 +18 行（新增静态辅助函数 + 两处调用）。

## 2. 上游现状（pristine `41f5cbb1b` 直读，行号为该树）

| 位置 | 事实 |
|---|---|
| `arm-smmu.c:992-1035` | `arm_smmu_test_smr_masks()`：`goto smr_ok` 找一枚无效 SMR 测宽；**全部 SMR 都有效时直接 `return`**，`smr_mask_mask` 保持空 |
| 同函数 `:1024-1025` | 探测结果**覆盖式**赋值 `smmu->smr_mask_mask = FIELD_GET(...)`，活 SMR 的 mask 不计入 |
| 同函数注释 | 自陈 "If we've had to accommodate firmware memory regions, we may have live SMRs by now; tread carefully..." |
| `arm-smmu.c:1463-1466` | attach 校验 `if (mask & ~smmu->smr_mask_mask)` ⇒ `SMR mask 0x%x out of range for SMMU (0x%x)` + `-EINVAL` |
| `arm-smmu-qcom.c:450-529` | `qcom_smmu_cfg_probe()` **上游既有**：读回 bootloader 的有效 SMR（`smrs[i].id/mask/valid`，`s2crs[i].type = S2CR_TYPE_BYPASS`） |
| `arm-smmu.c:2085-2115` | `arm_smmu_rmr_install_bypass_smr()`：任何 SMMU 只要有 IORT RMR 也会装 SMR |
| `arm-smmu.c:1658-1672` | `arm_smmu_device_reset()` 经 `arm_smmu_write_sme()` 从软件态重写寄存器 ⇒ 导入的 SMR 在 reset 后仍有效 |

⇒ 「活 SMR + 覆盖式 `smr_mask_mask`」是上游**自己就能踩到**的组合，不是本机 fork 特有。

## 3. 备件

- 路径：`patches/upstream/arm-smmu-qcom-smr-mask-20261204/`
  - `0001-iommu-arm-smmu-trust-the-masks-of-live-SMRs.patch`（`sha256` 见 §6；72 行）
  - `README.md`（三问门 + punch list）
- 改动形态：新增 `arm_smmu_trust_live_smr_masks()`，在 `arm_smmu_test_smr_masks()` 的
  ①「无空闲 SMR ⇒ 早退」分支与 ②探测完成之后各调用一次，把 `smrs[i].valid` 的 `mask` OR 进 `smr_mask_mask`。
- 选 (b) 而非 (a)（在 `qcom_smmu_cfg_probe()` 导入循环里 OR）的理由：RMR 路径（非 QC 平台）也会装活 SMR，
  只改 QC 侧会漏掉一半；且 (b) 不引入平台判断，符合「通用代码里不出现平台特例」的风格硬线。

## 4. 门禁读数（本轮实跑）

| 门 | 命令 | 读数 |
|---|---|---|
| 应用 | `git -C /tmp/up-pristine-736 apply --check <patch>` | **rc=0**（`APPLY_OK`） |
| 风格 | `( ulimit -v 2000000; timeout -k 5 120 perl scripts/checkpatch.pl --strict <patch> )` | `total: 0 errors, 0 warnings, 0 checks, 36 lines checked` |
| 文案 | `python3 scripts/msg-style-check.py <patch>` | **VERDICT: GREEN**（正文 12 行 / 最长 73 列 / 3 段） |
| 编译 | — | **未做**（主机 LOAD BUSY、用户在跑游戏；补丁只引用既有字段）⇒ punch list #1 |

## 5. 测试计划与已知未验证项

- **本机**：vk200 内核里有同语义的 fork 补丁（`arm_smmu_measure_smr_mask_width()`）已实测 `SMR mask … out of range`
  22→0、iommu group 26→35、fastrpc cb 0→15 ⇒ 语义方向已证；上游形态仍需一次零写盘 `fastboot boot` 复验（punch list #2）。
- **非 QC 平台**：有 RMR 的机器（`arm_smmu_rmr_install_bypass_smr()` 会装 SMR）应**只会变好**（`smr_mask_mask` 变宽，
  不会新增拒绝）；无 RMR 无 boot SMR 的机器新增调用是空操作。两台对照本机做不到 ⇒ 在 cover/正文诚实声明「未验证」。
- **reviewer 可能追问**：① 固件 SMR 的 mask 位是否真由硬件实现（本改动的前提）；② 是否该在 `arm_smmu_find_sme()` 侧处理；
  ③ 是否需要 `Fixes:`（本树是压缩 payload，查不到引入提交 ⇒ 宁缺毋滥，正文改成描述现象）。

## 6. 产物哈希

```sh
sha256sum patches/upstream/arm-smmu-qcom-smr-mask-20261204/0001-*.patch
```

（复跑时现取；本报告不写死。）

## 7. 事故记录（为什么本轮换人做）

lane f 子代理在 `/tmp/up-pristine-736` 里 `git add -A` 后 `format-patch --root`，把**整棵树**当 diff 输出成
1 718 994 834 B 的 patch；随后 `checkpatch.pl` 处理该文件时 RSS 涨到 4.5 GB、CPU 100% 挂死（30 min 无返回）。
父代理 kill 后清理该 1.7 GB 文件、重做备件。教训已按本仓纪律写进 reports（不在 PITFALLS 编号，属工具用法）：
**生成备件必须 `git format-patch -1`（单提交）并先看行数；checkpatch 一律套 `timeout` + `ulimit -v`，不接 `head` 管道。**
