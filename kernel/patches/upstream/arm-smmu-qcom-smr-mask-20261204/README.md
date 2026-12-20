# arm-smmu: trust the masks of live SMRs（v0 备件，**未发**）

> 台账条目：`.pi/pending/ledger.jsonl` **D9**。结论来源 = `archive/20261219-reports-old/preserve-abi-upstream-research-20261204.md` §更正C
> 与 `archive/20261219-reports-old/m-series-preserve-mask-prep-20261204.md` §更正1/3（父代理 20:3x 复核发现上游已有 QC 保 boot SMR 的导入循环）。
> **状态：只备料，未发信/未建 MR**（投递需 `TASKS/UPSTREAM.md` §7 + `scripts/send-approval.sh` 逐次批准）。
> **2026-12-04 21:2x 评估结论 = HOLD（不投）**：编译已过、上机无判别力、无 reproducer。
> 全文 = `archive/20261219-reports-old/d9-upstream-readiness-eval-20261204.md`（含 §6 两处缺陷修正与 §5 三条最小可信化路径）。

## 三问门

### 1. 为什么要改（问题是真的吗）

上游 `arm_smmu_test_smr_masks()`（`drivers/iommu/arm/arm-smmu/arm-smmu.c`，pristine `41f5cbb1b` 行 992-1035）
用**一个空闲 SMR** 测出硬件能保留的 SMR.MASK 位宽，并把结果写进 `smmu->smr_mask_mask`（覆盖式赋值）。
而 probe 期间可能已经有**活着的 SMR**：

- `qcom_smmu_cfg_probe()`（`arm-smmu-qcom.c` 行 ~450-529，**上游既有**）读回 bootloader 留下的有效 SMR
  （`smrs[i].id/mask/valid` + `s2crs[i].type = S2CR_TYPE_BYPASS`）；
- `arm_smmu_rmr_install_bypass_smr()`（`arm-smmu.c:2085-2115`）为 IORT RMR 装 bypass SMR（任何 SMMU 都可能走这条）。

`arm_smmu_device_reset()` 通过 `arm_smmu_write_sme()` 从**软件态**重写寄存器，所以这些 SMR 在 reset 后仍然有效。
随后 attach 时的校验是：

```c
if (mask & ~smmu->smr_mask_mask) {   /* arm-smmu.c:1463-1466 */
        dev_err(..., "SMR mask 0x%x out of range for SMMU (0x%x)\n", mask, smmu->smr_mask_mask);
        return -EINVAL;
}
```

即：**固件已经在用的合法 mask 位，只要探测用的临时 SMR 没测出来，就会被内核自己拒掉**。上游函数注释自己就承认
"we may have live SMRs by now; tread carefully..."，但那条路径只是「跳过一次探测」，没有把活 SMR 的 mask 并进
`smr_mask_mask`；「一个空闲 SMR 都不剩」时更直接 `return`，`smr_mask_mask` 保持空值。

本机实测（fork 的 preserve 分支，见 `archive/20261219-reports-old/vk200-preserve-mask-20261204.md`）同一族判据给出 22 条
`SMR mask … out of range for SMMU`；把导入的 mask 并进 `smr_mask_mask` 后 **22→0**、iommu group 26→35、
fastrpc compute-cb 0→15。本备件是把同一件事按**上游既有代码路径**重写（不含 fork 的 DT 属性、不含任何平台判断）。

### 2. 影响面与风险

- 只改 `arm_smmu_test_smr_masks()`：新增一个静态辅助函数 + 两处调用（探测前无空闲 SMR 的分支、探测之后）。
- 语义上只是「把**已经写进硬件**的 SMR mask 也视为可实现」——这些位按定义就是硬件接受的，不是放宽校验。
- 非 Qualcomm 平台：`smmu->smrs[i].valid` 只有在 cfg_probe/RMR 装过 SMR 时才为真，普通平台行为不变；
  没有 RMR、没有 boot SMR 时新增的两处调用是空操作。
- 不引入新 DT 属性、不跳过 reset、不改 ABI；`smr_mask_mask` 仍是「硬件能保留的位」这一语义。
- 风险点：若某固件装了**错误的** SMR（mask 位其实是硬件丢掉的），本改动会把它当成合法——但那台机器本来
  就在跑这条 SMR，改动前后都不会再重新分配它；报告中已列为 reviewer 可能追问项。

### 3. 判据与复跑

```sh
# 1) 在 pristine 7.3.6 上干净应用
git -C /tmp/up-pristine-736 reset -q --hard 41f5cbb1b
git -C /tmp/up-pristine-736 apply --check <本目录>/0001-*.patch    # 期望 rc=0

# 2) 风格门（注意：不要把输出接 head/tail 管道，checkpatch 在超大 patch 上会爆内存）
( ulimit -v 2000000; timeout -k 5 120 perl /tmp/up-pristine-736/scripts/checkpatch.pl --strict \
    <本目录>/0001-*.patch )                                        # 期望 0 errors, 0 warnings

python3 scripts/msg-style-check.py <本目录>/0001-*.patch            # 期望 VERDICT: GREEN
```

**实测读数（2026-12-04 21:1x CST，重生成后的 `bd0d9161…` 件）**：
`checkpatch --strict --ignore TRAILING_WHITESPACE` = `total: 0 errors, 0 warnings, 0 checks, 72 lines checked`；
`git apply --check`（fresh worktree @`41f5cbb1b`）= rc=0；`msg-style-check` = **GREEN**（正文 13 行 / 最长 72 列 / 2 段）。
`arm-smmu.o` 交叉编译 = **rc=0**（见 punch list #1）。

⚠️ 方法学：本机 perl 5.40.1 下 `checkpatch.pl --strict` 会把 diff 里**空的上下文行**误报成 `ERROR: trailing whitespace`
（任意存量补丁都中，实试 `patches-userland/dt-fixdts-20261203/0001-*.patch` = 2 errors）⇒ 本仓“0E/0W/0C”读数必须带 `--ignore TRAILING_WHITESPACE`。
旧版本记的 `36 lines checked` 与旧件实际 `72 行` 对不上，即那次读数不是对这份文件跑的（详见报告 §2/§6）。

## punch list（要投还差什么）

| # | 事项 | 状态 / 代价 |
|---|---|---|
| 1 | 交叉编译 `arm-smmu.o`（`ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-`，单独对象） | **已做 rc=0**（`/tmp/d9-pristine-wt` @41f5cbb1b，63 712 B，0 warning，日志 `out/d9-upstream-eval-20261204/logs/compile-arm-smmu-o.txt`） |
| 2 | 本机上机验证（vk200 内核已有同语义 fork 补丁；上游形态需另一枚内核） | **判无必要**：preserve 路径下补丁的调用点不可达、普通路径下 `smr_mask_mask` 本已 ⊇ DT 要的 mask ⇒ 恒等（报告 §3，硬件宽 `0x7fff` 实测）；要阳性必须先有 reproducer（报告 §5） |
| 3 | 非 QC 平台回归（有 RMR 的机器 + 无 RMR 的机器各一台，看 `smr_mask_mask` 与 attach 是否变化） | 无法本机做；写进 cover/正文作为「未验证项」诚实声明 |
| 4 | `Fixes:` 标签：pristine 树是压缩 payload（1 个提交），查不到引入 `qcom_smmu_cfg_probe()` 读回 SMR 的那个上游提交 | 已**不写** `Fixes:`（宁缺毋滥），正文改为描述现象 |
| 5 | 收件人 | `Joerg Roedel` / `Will Deacon` / `Robin Murphy`，Cc `linux-arm-msm`、`linux-kernel`；投递前用 `get_maintainer.pl` 现查 |

## 变更记录

| 时间（CST） | 旧件 | 新件 | 改了什么 | 为什么 |
|---|---|---|---|---|
| 2026-12-04 21:04 | `eb7d6ffd…`（2753 B） | `bd0d9161…0d1fd9e1`（2821 B） | commit message 删掉一行“实测报文” `SMR mask 0x3f00 out of range for SMMU (0x7f00)`，改为描述 + 一句自答（固件写坏的位）；补上“全表占满时 `smr_mask_mask` 为空”的事实。**代码逐行未变**（`1 file changed, 18 insertions(+)`） | ① 那行报文全仓/全网都查不到出处（`reports/`、`out/`、trial dmesg 零命中）⇒ 属无证据举例，硬线不允许；② 重生成以消除“承报 `36 lines checked` 与文件 72 行对不上”的不确定性（旧件与新件都报同样的 3 条 trailing whitespace = perl 5.40 对空 context 行的**误报**，不是补丁缺陷，见上节方法学） |

复跑（新件）：`sha256sum` + `checkpatch --strict --ignore TRAILING_WHITESPACE` + `scripts/msg-style-check.py` 全绿；命令见
`archive/20261219-reports-old/d9-upstream-readiness-eval-20261204.md` §8。评估结论（HOLD）与上机无判别力的证据链见同一篇 §3/§5。
