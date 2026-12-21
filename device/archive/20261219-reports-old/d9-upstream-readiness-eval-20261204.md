# D9 投递就绪度评估：`iommu/arm/arm-smmu: trust the masks of live SMRs`（v0 → **HOLD**）

> 台账 = `.pi/pending/ledger.jsonl` **D9**。备件 = `patches/upstream/arm-smmu-qcom-smr-mask-20261204/`。
> 本轮 = 2026-12-04 21:0x–21:2x CST，父代理自跑（未派子代理）。**零外发：未发信、未建 MR、未评论。**
> 设备侧只做**只读** 4 条读数（`ssh root@192.168.7.1 dmesg | grep -c …`），未进 bootloader、未 `fastboot boot`。
> **用户裁决（2026-12-04 21:4x）：按「逻辑自洽但生产环境无改善」处理 ⇒ 不投、备件留档、台账挂 HOLD。**

## 0. 结论（先读这段）

| 问题 | 答案 | 依据 |
|---|---|---|
| 能不能**编译** | **能，已编**：pristine `41f5cbb1b` 真交叉编 `arm-smmu.o`，`rc=0`、0 warning | §2 #1 |
| 能不能**上机** | **物理能，但判别力 = 0**：本机两条可达路径上这枚补丁都是**恒等变换**（改前改后 dmesg 逐行相同），拿不到任何阳性读数 | §3 |
| 该不该**投** | **HOLD（不投）**：没有 reproducer；且备件里唯一那行"实测报文"无出处，已删 | §5、§6 |
| 备件状态 | 已重生成：删掉无出处报文、读数可复现；代码未变（+18 行） | §2、§6 |
| 可回滚 | 补丁只在 patch 文件 + 一次性 worktree；**设备与生产件零改动** | §7 |

一句话：**代码没错、编译能过、逻辑自洽，但它在本机既不能证明有用、也无法被证伪——投出去只能挨"reproducer please"**。
现有阳性证据（22→0 / 26→35 / fastrpc cb 0→15）全部属于 **fork-local 测宽件**（`patches-userland/arm-smmu-preserve-mask-20261204/`），
语义不同，不能给这枚上游形态当背书（§4）。

## 1. 这枚补丁改了什么

`drivers/iommu/arm/arm-smmu/arm-smmu.c`，1 文件 **+18 行**：

- 新增静态函数 `arm_smmu_trust_live_smr_masks()`：把 `smmu->smrs[i].valid` 的 `mask` OR 进 `smmu->smr_mask_mask`；
- 在 `arm_smmu_test_smr_masks()` 的两处调用：①「一个空闲 SMR 都没有」的早退分支（原来直接 `return`，`smr_mask_mask` 保持空）；
  ②探测完成、覆盖式赋值之后。
- 语义 = 「固件已写进硬件的 SMR mask 位视为已实现」，不改 reset 流程、不加 DT 属性、不加平台判断。

问题本体（上游 pristine `41f5cbb1b` 直读）：

| 位置 | 事实 |
|---|---|
| `arm-smmu.c:2243/2245/2246` | probe 顺序 = RMR 装 SMR → `arm_smmu_device_reset()` → `arm_smmu_test_smr_masks()` |
| `arm-smmu.c:1008-1022` | `test_smr_masks()` 只拿**一个空闲 SMR** 测宽；全表占满就 `return`（`smr_mask_mask` 空） |
| `arm-smmu.c:1027-1033` | 探测结果**覆盖式**写入 `smr_mask_mask`，活 SMR 的 mask 不计入 |
| `arm-smmu-qcom.c:~450-529` | `qcom_smmu_cfg_probe()` **上游既有**导入 bootloader 的活 SMR（BY PASS） |
| `arm-smmu.c:2243`+`arm_smmu_write_sme()` | reset 从软件态重写 SMR ⇒ 导入的 SMR 在 reset 后仍有效 |
| `arm-smmu.c:1463-1466` | attach 校验 `mask & ~smr_mask_mask` ⇒ `SMR mask 0x%x out of range for SMMU (0x%x)` + `-EINVAL` |

⇒ 「活 SMR + 覆盖式 `smr_mask_mask`」确实是上游自己能踩到的组合。**机制成立，缺的是现场。**

## 2. 门禁读数（本轮实跑，含方法学纠正）

| # | 门 | 命令 | 读数 |
|---|---|---|---|
| 1 | 交叉编译 | fresh worktree `/tmp/d9-pristine-wt` @`41f5cbb1b` + `git apply` → `kbuild drivers/iommu/arm/arm-smmu/arm-smmu.o`（build-slot `y700-elden:d9-upstream-obj`，`-j12`） | **rc=0**，`arm-smmu.o` = 63 712 B，日志 0 warning（`reports/artifacts/d9-upstream-eval-20261204/compile-arm-smmu-o.txt`（跑时落 `out/…/logs/`，两份逐字节同）） |
| 2 | 应用 | fresh worktree `/tmp/d9-applychk` @`41f5cbb1b`，`git apply --check` | **rc=0** |
| 3 | 风格 | `perl build/daily/scripts/checkpatch.pl --strict --ignore TRAILING_WHITESPACE <patch>` | `total: 0 errors, 0 warnings, 0 checks, 72 lines checked` + `has no obvious style problems and is ready for submission`（仍会打一行聚合 NOTE `Whitespace errors detected`，同源于下面的误报；日志 `reports/artifacts/d9-upstream-eval-20261204/gate-checkpatch-strict-ignore-trailing-whitespace.txt`） |
| 4 | 文案 | `python3 scripts/msg-style-check.py <patch>` | **VERDICT: GREEN**（正文 13 行 / 最长 72 列 / 2 段） |
| 5 | 补丁 sha256 | `sha256sum` | **`bd0d9161…0d1fd9e1`**（2821 B；旧件 `eb7d6ffd…` = 2753 B，见 §6） |

**方法学纠正（必须记）**：本机 perl **5.40.1** 下 `checkpatch.pl --strict` 会把**空的上下文行**
（diff 里那种单独一个空格的 context 行）误判成 `ERROR: trailing whitespace`。证据：对任意存量补丁同样报错——
`patches-userland/dt-fixdts-20261203/0001-*.patch`（14 行小件）= 2 errors、`patches/kernel-history/elden_vk53-hw/0007-*.patch` = 2 errors，
且都被指到空 context 行。⇒ 本仓"0E/0W/0C"类读数一律要写清 `--ignore TRAILING_WHITESPACE`；否则任何补丁都过不了。
另：旧 README 记的 `36 lines checked` 与旧文件实际 `72 行` 对不上 ⇒ **那份读数不是对这份文件跑的**（见 §6）。

## 3. 为什么本机"上机"拿不到阳性结果

先把两条路径都摆出来（补丁的两个调用点都在 `arm_smmu_test_smr_masks()` 里）：

**路径 A：preserve 打开（= 本机生产 DT `qcom,preserve-boot-mappings`，`arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts:3133`）**
fork probe 在 preserve 分支里**整段跳过** `arm_smmu_test_smr_masks()` ⇒ 补丁两个调用点**不可达** ⇒ 恒等。
（本机此路径下的 `smr_mask_mask` 只剩固件活 SMR OR 出来的 `0x2`，DT 要的 `0x20/0x40/0x80` 全被拒 = 22 行；治它的是 fork-local **测宽**件，不是 OR mask。）

**路径 B：preserve 关（= 上游形态的原始路径，`rmr_install → reset → test`）**
`test_smr_masks()` 写 `FIELD_PREP(SMR_MASK, streamid_mask)` 读回，`smr_mask_mask` = 硬件实现位 ∩ 已写位。本机硬件实现的 mask 宽 = **`0x7fff`**：

```
# 实测，来自已上机 PASS 的 fork-local 测宽件
[    0.266127] arm-smmu 15000000.iommu: 	preserved SMR mask width 0x7fff
# 出处 out/t82-preserve-mask-device-20261204/dmesg.txt:571
#      reports/trials/20261203T224847Z-t82-preserve-mask-20261204/dmesg.txt:571
```

DT 里被拒的那批 mask 是 `0x20/0x40/0x80`（SID 位 5/6/7）⊂ `0x7fff`；`streamid_mask` 由同一函数测出、是连续低位掩码
（8 bit SID = `0xff`、16 bit = `0xffff`），必含 `0x20/0x40/0x80` ⇒ **路径 B 下 `smr_mask_mask` 本来就 ⊇ `0x20|0x40|0x80`，一条都不会拒**，
补丁 OR 上去的 `0x2` 是子集 ⇒ 恒等。

**路径 C：全表占满（补丁唯一能真正改变行为的分支）**
需要 `num_mapping_groups` 个活 SMR；本机固件导入的活 SMR 只占少数（其 mask OR = `0x2`，且驱动随后还能正常分配到空闲组——
现态 35 个 iommu group 全部 attach 即证），**本机不可达**（无 DT/refw 手段可造满表）。

⇒ 三条路径 A/B 恒等、C 不可达。**结论：本机上这枚补丁的可复现行为结果 = 改前改后 dmesg 逐行相同**，只能产出"无回归"，
产出不了"问题被修"。给上游投"no-op on my hardware"没有意义，所以本轮**不占设备窗**。

**顺带一条现态（与旧文档不一致，按实测为准）**：设备**当前生产件已经是修好的 vk200**
（`out/boot-elden-vk200.img` = preserve-mask 试机件逐字节同件，`archive/20261219-reports-old/vk200-preserve-mask-20261204.md`）：

```
$ ssh root@192.168.7.1 'uname -r; cat /proc/sys/kernel/random/boot_id; dmesg | grep -c "SMR mask .* out of range"'
7.3.6-debug-vk189-suspend-ga6726a2def8f
78f20fa7-0ec6-4d41-a018-b4039433b47f        # slot_suffix=_b，uptime 18 456 s
0                                            # 基线曾是 22
$ … "stream ID .* out of range" → 0 ; "Adding to iommu group" → 35 ; "preserved SMR mask width" → 1 (0x7fff)
```
即本机这个症状**已经没有了**，任何"为了修 22 行"的上机验证都失去对象。

## 4. 可复现的"阳性"属于哪一枚件（不要混用）

| 件 | 形态 | 上机读数 | 证据 |
|---|---|---|---|
| `patches-userland/arm-smmu-preserve-mask-20261204/`（fork-local，+38 行） | 在**空闲 SMR 组**上写/读回 `SMR[30:16]`、`VALID` 恒 0、写回原值 | `SMR mask out of range` **22 → 0**；`Adding to iommu group` **26 → 34/35**；fastrpc `compute-cb` **0 → 15**；context fault 0；回归 7P/0F/3S | `archive/20261219-reports-old/t82-preserve-mask-device-20261204.md`、trial `20261203T224851Z-t82-preserve-mask-20261204.json`（PASS） |
| `patches/upstream/arm-smmu-qcom-smr-mask-20261204/`（本枚，+18 行） | 信任活 SMR 的 mask | **无阳性读数**（路径 A 不可达、路径 B 恒等） | 本报告 §3 |

两枚语义不同：fork 件是"**测得**硬件宽度"，本枚是"**信任**软件副本里固件写的掩码"。前者能覆盖"`streamid_mask` 窄导致欠测"，
后者不能；反过来后者也不需要"有空闲组"这个前提。**别拿前者的 22→0 去给后者做背书。**

## 5. 要不要投（HOLD 的理由与最小可信化路径）

不投的直接理由，按硬线排：

1. **没有 reproducer**。上游邮件里要给"哪台机器、哪条 dmesg、什么配置"；本机给不出（§3），全网检索也没有现成报文（§6）。
   项目规范要求每条论断附可复现证据；`Assisted-by: LLM` 已披露的前提下，再给个无出处举例 = 自找 invalid。
2. **本机唯一同族症状已修**（生产 vk200，§3 末），再投等于"给别人的假设打补丁"。
3. 历史上同类"没现场就投"的件已被判 slop（`PITFALLS #813/#814` 那两轮），代价是维护者信任。

若将来要把它变成可投件，三条路（按代价排）：

| 路 | 做法 | 代价/前置 |
|---|---|---|
| a) 现场 | 找一台真会触发的机器：有 IORT RMR 的非 QC SMMUv2（`arm_smmu_rmr_install_bypass_smr()` 装 SMR），或 SMR 表被固件占满的 QC 机 | 需要另一台真机；本机做不到 |
| b) 改形态 | 把"信任软件副本"改成"**测宽**"：有空闲组时写 `GENMASK(30,16)`（避开 bit31=VALID 陷阱）读回，无空闲组时才 OR 活 mask —— 即 fork-local 件的通用化，**同时修掉 `streamid_mask` 窄导致的欠测** | 主机侧 ~1 h + 一轮 review；仍缺现场，但论证强度高一个档 |
| c) RFC | 只当问题陈述发（`[RFC]` + 明确"未观察到现场，机制分析如下"），把三条路径写清楚请维护者判断 | 文本 ~1 h；成功率低但风险也低 |

reviewer 必问三问与现成答案（写作时要带上）：

1. *"固件写的 mask 位一定被硬件实现吗？"* → 不一定（RAZ 位可能被丢），这正是 (b) 比现状强的地方；现文已加一句自答。
2. *"为什么不复用 `arm_smmu_test_smr_masks()` 测宽？"* → 它的第二次写把 `streamid_mask` 塞进 `ARM_SMMU_SMR_MASK`
   （`GENMASK(31,16)`，含 bit31 = `SMR.VALID`），在已使能 SMMU 上会造出"匹配所有 stream"的组——这正是 (b) 要绕开的点。
3. *"`Fixes:` 呢？"* → 压缩 payload 树查不到引入提交，宁缺毋滥（`get_maintainer.pl` 与 lore 复查留到投递前）。

## 6. 备件的两处问题（一处已删 / 一处已澄清并重生成）

1. **承报读数与文件不对应（已重生成消除不确定性）**：旧 README 记的 `36 lines checked` 与旧件实际 `72 行` 对不上，
   无法证明那次读数针对这份文件；旧件的 "3× trailing whitespace" **不是补丁缺陷**（见 §2 方法学：perl 5.40 对空 context 行的误报，
   旧/新件报的 `#34/#68/#70` 都落在空 context 行与 `-- ` 签名行上，任何存量补丁同样报）。
   ⇒ 用 `/tmp/d9-pristine-wt`（干净 `git apply`）重新 `format-patch -1`，新件 **`bd0d9161…`**
   （2821 B，`1 file changed, 18 insertions(+)`；代码与旧件**逐行同内容**，只有 message 变了）。
2. **commit message 里那行"实测报文"无出处**：旧正文写着
   `  SMR mask 0x3f00 out of range for SMMU (0x7f00)`，但全仓检索只命中该 patch 自身与子代理会话记录，
   `reports/`、`out/`、任何 trial dmesg 里都没有这行；5 个检索后端（Brave/Exa/Firecrawl/Tavily/AnySearch）也没找到上游同类报文。
   ⇒ **已删**，改成描述性表述（不留假证据）。同时把结论句改成"这些 mask 已在硬件里编程 ⇒ 位是实现的"，并补上"固件写坏位"的自答一句。

新正文（13 行 / 72 列 / 2 段）保留原 Subject 与 `Assisted-by: LLM` + `Signed-off-by` 顺序。

## 7. 可回滚 / 边界

- **零外发**：未发邮件、未建 MR/PR、未跑 `scripts/send-approval.sh`、未评论 issue。投递仍要 `TASKS/UPSTREAM.md` §7 + `send-approval` 逐次批准。
- **设备零写**：本轮只做 4 条只读 SSH 读数（`dmesg | grep -c`、`boot_id`、`uname -r`、`cmdline`），未进 bootloader、未 `fastboot`；
  生产件 = vk200（`out/boot-elden-vk200.img`，sha256 `4947b447…61cff5`），boot_id `78f20fa7…` 未变。
- **内核树零改动**：`build/replay-20261129/pristine-7.3.6` 保持 clean（全部实验在一次性 worktree `/tmp/d9-pristine-wt`、`/tmp/d9-applychk`，可 `git worktree remove`）。
- **回滚本轮的备件修改**：把 `0001-*.patch` 换回 `eb7d6ffd…` 版本即可（内容差异 = 删 1 行假报文 + 2 行空白 + 措辞）。
- 台账 D9 状态 = **open / hold**（等 reproducer），action 已按实际形态改成"通用 `arm-smmu.c` 路径"（原写"改 `arm-smmu-qcom.c` 导入循环"）。
- 若哪天要上机复验（本轮判定无必要），配方与预期读数：建 preserve-off DTB → 同一枚核 boot → 期望
  `SMR mask .* out of range` = **0**、`Adding to iommu group` = **35**、`preserved SMR mask width` = **0 条**（普通路径不打印）
  ——即"看起来正常"，仍然证明不了补丁有用（证明的只是"普通路径本来就不误拒"）。

## 8. 产物与复跑

```sh
# 补丁（新件）
sha256sum patches/upstream/arm-smmu-qcom-smr-mask-20261204/0001-*.patch   # bd0d9161…0d1fd9e1
( ulimit -v 2000000; timeout -k 5 120 perl build/daily/scripts/checkpatch.pl --strict \
    --ignore TRAILING_WHITESPACE patches/upstream/arm-smmu-qcom-smr-mask-20261204/0001-*.patch )
python3 scripts/msg-style-check.py patches/upstream/arm-smmu-qcom-smr-mask-20261204/0001-*.patch

# 编译（一次性 worktree，含日志）
git -C build/replay-20261129/pristine-7.3.6 worktree add --detach /tmp/d9-pristine-wt 41f5cbb1b
cp build/replay-20261129/pristine-7.3.6/.config /tmp/d9-pristine-wt/
git -C /tmp/d9-pristine-wt apply ../../patches/upstream/arm-smmu-qcom-smr-mask-20261204/0001-*.patch
. scripts/env-build.sh; KDIR=/tmp/d9-pristine-wt kbuild drivers/iommu/arm/arm-smmu/arm-smmu.o
# 读数与日志（已入库副本）：reports/artifacts/d9-upstream-eval-20261204/{compile-arm-smmu-o,gate-checkpatch-strict,gate-checkpatch-strict-ignore-trailing-whitespace,gate-msg-style}.txt
# gate-checkpatch-strict.txt = 不加 --ignore 的反面对照：3 条 trailing whitespace 误报，证明误报不是本补丁特有

# 设备现态（只读）
ssh root@192.168.7.1 'dmesg | grep -c "SMR mask .* out of range"; dmesg | grep -c "Adding to iommu group"; dmesg | grep "preserved SMR mask width"'
```
