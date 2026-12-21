# T82 preserve 路径 `smr_mask_mask` 定宽：补丁 `0001` + 单变量 boot 件（t82-preserve-mask-20261204）

> 轮次：2026-12-04 第六轮 lane I（worker，**纯主机侧出件，零设备写**）。零 ssh/adb/fastboot、零外发、
> 未改 `patches/upstream/`、未改 `TASKS/` 状态行、未 commit、未 push 主仓。
> 树 = `build/replay-20261129/pristine-7.3.6` @ `a6726a2def8f12b625e851930149c6be8fa82146`（下称**树**，
> 全部 `file:line` 对此树）。
> 前置：`archive/20261219-reports-old/t82-0002-smmu-smr-20261204.md`（定因 + §5.3 ③ 点名本项）、
> `archive/20261219-reports-old/t82-0003-0004-build-20261204.md`（成对件配方）。

## 0. 一句话

`smr_mask_mask` 在 preserve 路径下**不能**靠"固件现存 SMR 的 mask OR"定宽（本机 = `0x2`），也**不能**
原样复用 `arm_smmu_test_smr_masks()`（它的第二次写把 `streamid_mask` 塞进 `ARM_SMMU_SMR_MASK`，而这个宏
`GENMASK(31,16)` **覆盖 bit31 = `SMR.VALID`**，在已使能的 SMMU 上会把该 group 变成"匹配所有 stream"）。
本轮出一枚 fork-local 补丁：在**一个无固件映射的 group** 上只写/读回 `SMR[30:16]`、全程 `VALID=0`、再写回原值，
把测得的带宽 **OR** 进 `smr_mask_mask`；四道门全过（`apply --check` rc=0、checkpatch 0E/0W、
`msg-style-check` GREEN、`arm-smmu.o`+`arm-smmu-qcom.o` 交叉编译 rc=0），并出**只打这一枚**的单变量 boot 件
`out/boot-elden-t82-preserve-mask-20261204.img`（85,848,064 B，sha256 `4947b447…`，UTS `…-ga6726a2def8f`）。

## 1. 定因链（照抄 0002 报告 + 本轮新增两环）

| # | 事实 | 证据 | 类型 |
|---|---|---|---|
| 1 | preserve 让 `arm_smmu_device_reset()` **和** `arm_smmu_test_smr_masks()` 一起被跳过 | `arm-smmu.c:2294-2297`：`if (!smmu->preserve_boot_mappings) { reset(); test_smr_masks(); }` | 代码（直接） |
| 2 | 板 DTS 打开 preserve | 树 `sm8750-lenovo-elden.dts:3133`；**本轮在打好的镜像 DTB 里复核**：`out/t82-preserve-mask-20261204/artifacts/…dtb` → `dtc -I dtb -O dts` 第 5768 行 `qcom,preserve-boot-mappings;` | 代码 + 件内实测 |
| 3 | preserve 分支只把固件现存 SMR 的 mask OR 进来 | `arm-smmu-qcom.c:548-552`：`smmu->smr_mask_mask \|= smmu->smrs[i].mask;` | 代码（直接） |
| 4 | `smr_mask_mask` 全树只有 3 处（1 写/1 读/1 写） | `grep -rn smr_mask_mask drivers/iommu/arm/arm-smmu/` = `arm-smmu.c:1025`（写）、`:1524`（读）、`arm-smmu-qcom.c:552`（写） | grep |
| 5 | 本机 `smr_mask_mask = 0x2`，于是 mask 含 bit2..6 的 master 全部 `-EINVAL` | `arm-smmu.c:1524-1528`（`mask & ~smr_mask_mask` → `goto out_free`）；基线 dmesg `(0x2)` | 代码 + dmesg |
| 6 | 后果 = **整台 master** 丢 IOMMU 附件，不是逐条跳过 | `arm-smmu.c:1514-1533` 的循环在 `cfg = kzalloc()`（`:1532`）与 `arm_smmu_master_alloc_smes()`（`:1546`）之前 ⇒ 一条不合规即整台 `-EINVAL` | 代码（直接） |
| 7 | 基线读数：22 行、11 个 cb、全部来自 CDSP（`32300000`） | `out/t82-coldboot-20261203-124301/dmesg.txt`：`grep -c 'out of range for SMMU'` = **22**；`grep -c '32300000.*compute-cb.*out of range'` = **22**；去重 cb = `@1 @2 @3 @4 @5 @6 @7 @8 @12 @13 @14`（11 个） | dmesg（原始） |
| 8 | 同一 dmesg 里 `32300000` 的 cb **一条 group 行都没有**（= 无附件）；`6800000`（ADSP）的 cb 有 | `grep -c '32300000.*compute-cb.*Adding to iommu group'` = **0**；`grep -c 'Adding to iommu group'` 全篇 = **26** | dmesg（原始） |
| 9 | **新增环（本轮）**：`ARM_SMMU_SMR_MASK = GENMASK(31,16)` **与 `SMR.VALID = BIT(31)` 重叠** | `arm-smmu.h:101-103` 原文三行相邻 | 代码（直接，本轮的关键发现） |
| 10 | **新增环（本轮）**：`arm_smmu_test_smr_masks()` 的第二次写会因此把 `VALID` 置 1（当 `streamid_mask` bit15=1 时） | `arm-smmu.c:1022-1023` + #9；`streamid_mask` 来自 `IDR0.NUMSIDB`（`:1868`），本机 NUMSIDB 未读（离线不可得） | 代码 + 条件推理（标注未证） |
| 11 | 固件现存映射的 S2CR **不受** preserve 分支规范化 | `arm-smmu-qcom.c:529-547` 只**读** S2CR 填 `smmu->s2crs[]`，不写回；`arm_smmu_device_reset()`（唯一把空槽 S2CR 写成 BYPASS 的地方，`:1728-1733`）被跳过 | 代码（直接） |

⇒ 结论：`smr_mask_mask` 的**正确值 = 硬件实现了的 `SMR.MASK` 位宽**，而它**只能靠写/读回测**（见 §3.2 为什么反推不行），
且**测的时候不能碰 `VALID`、不能碰现存活映射的 SMR/S2CR**。

## 2. `arm_smmu_test_smr_masks()` 到底写什么（逐行；任务要求）

函数体 `arm-smmu.c:992-1026`，逐行：

| 行 | 语句 | 读/写硬件？ |
|---|---|---|
| `:992` | 函数头 | — |
| `:997` | `if (!smmu->smrs) return;` | 否（`smrs` 只在 stream matching 时分配，`:1879`） |
| `:1007-1009` | 找第一个 `!smmu->smrs[i].valid` 的槽 | 否（只读内存） |
| `:1010` | 全 valid ⇒ `return`（"没有空闲槽" = 不需要测） | 否 |
| `:1017` | `smr = FIELD_PREP(ARM_SMMU_SMR_ID, smmu->streamid_mask)`（`MASK=0`、`VALID=0`） | 否 |
| `:1018` | **写 1**：`arm_smmu_gr0_write(smmu, ARM_SMMU_GR0_SMR(i), smr)` | **是，写 `SMR[i]`**（只写 ID 字段，`VALID` 仍 0） |
| `:1019-1020` | 读回并收窄 `smmu->streamid_mask` | 是，读 `SMR[i]`；**副作用 = 收窄 ID 带宽** |
| `:1022` | `smr = FIELD_PREP(ARM_SMMU_SMR_MASK, smmu->streamid_mask)` | 否 |
| `:1023` | **写 2**：`arm_smmu_gr0_write(smmu, ARM_SMMU_GR0_SMR(i), smr)` | **是，写 `SMR[i]`**；按 #9，若 `streamid_mask` bit15=1 ⇒ **`VALID=1` 且 `MASK[15:0]=streamid_mask`** |
| `:1024-1025` | 读回 ⇒ `smmu->smr_mask_mask = FIELD_GET(ARM_SMMU_SMR_MASK, smr)`（**赋值**，含 bit31→bit15） | 是，读 `SMR[i]` |

**不含**：写 `S2CR`、写 `sCR0`、写 CB 寄存器、TLB 失效 —— 只碰 `GR0_SMR(i)` 一个寄存器。
**但**它的安全性**依赖**「这次 probe 之前刚跑过 `arm_smmu_device_reset()`」这个隐含前提：
reset 会把所有槽的 S2CR 写成 BOOT bypass（`:1728-1733` → `arm_smmu_write_sme()` → `arm_smmu_write_s2cr()`），
于是「`VALID=1` 且 `MASK` 全 1 ⇒ 匹配所有 stream ⇒ 落到 bypass」这个瞬时态是**无害**的（bypass 就是默认态）。
preserve 路径把这个前提拿掉了：那个空槽的 S2CR 是**固件留下的任意值**（#11），可能是 `TYPE_TRANS` + 一个还活着的
`CBNDX` ⇒ 瞬时把所有 stream 导进某个真实 context bank。**这是不能原样复用的第一位理由**（与运行时间尺度无关：
哪怕只是几条指令的窗口，硬件翻译是不间断的）。

## 3. 候选与取舍

### 3.1 (a) preserve 分支里仍对一个**空槽**跑 `arm_smmu_test_smr_masks()` —— **否决**

（任务书写的"临时/未使用的 **CB**"更正一下：这里被写的是 **stream matching group（`SMRn`）**，
不是 context bank；CB 由 S2CR 指向。本轮补丁也不碰任何 CB。）

否决理由三条，按硬度排：

1. **写 2 会置 `VALID`**（§2 `:1023` + `arm-smmu.h:101-103`）：`ARM_SMMU_SMR_MASK` 覆盖 bit31，
   `streamid_mask` bit15 = NUMSIDB≥16。本机 NUMSIDB 离线未读（IDR0 不打印，设备窗才有），
   所以"这条一定不会置 VALID"**证不出来**——在拿不到证据的前提下按"可能置 VALID"设计。
2. **一旦 `VALID=1`，落点是固件遗留的 S2CR**（#11），不是 bypass ⇒ 可能瞬时把全 stream 导进一个活 CB。
3. **副作用不可接受**：`:1019-1020` 会**收窄 `streamid_mask`**（preserve 下这个值本该由 IDR0 定，已是正确值）；
   若走到 EXID 模式（`sCR0.EXIDENABLE=1`，此时 `SMR` 字段不参与匹配，读回可能是 0）⇒ `streamid_mask=0`
   ⇒ **所有 master** 打 `stream ID 0x… out of range`；同时 `:1025` 的**赋值**会把 preserve 分支刚 OR 出来的
   固件 mask 位（本机 `0x2`，正是显示那条 `iommus = <&apps_smmu 0x800 0x2>`）**覆盖掉** ⇒ 显示 master 也可能掉附件。
   这两条都是"修一个 bug 引入两个"的形状。

### 3.2 (b) 从硬件 `SMRn` 表反推带宽 —— **不够**

- **能说明什么**：把 `num_mapping_groups` 里所有 `SMRn.MASK` 读出来 OR，能说明**固件真的在用**哪些 mask 位
  （这是"这些位至少在硬件里被写过并活到了现在"的证据，= 实现带宽的**下界**）。本机这个下界 = `0x2`，
  也就是现状代码在做的事（`arm-smmu-qcom.c:552`）。
- **不能说明什么**（这也是它不够用的原因）：没有活流用到的位**永远不会出现**在表里；
  "硬件实现了但固件没用" 与 "硬件没实现" 在 `SMRn` 表上**观测等价**。硬件 mask 带宽是
  **IMPLEMENTATION DEFINED**，`IDR0/IDR1/IDR2` 里**没有任何字段**描述它（对比：ID 带宽有 `IDR0.NUMSIDB`，
  `:1868` 就是这么读的）⇒ 唯一可判的手段就是写/读回。

### 3.3 (c) 选定：专用测量函数，只写 `SMR[30:16]`、`VALID` 恒 0、写回原值、结果 **OR** 进 `smr_mask_mask`

`patches-userland/arm-smmu-preserve-mask-20261204/0001-iommu-arm-smmu-measure-smr-mask-width.patch`
（+38 行，1 文件）：

1. 新增 `arm_smmu_measure_smr_mask_width()`；`arm_smmu_device_probe()` 的 `else` 分支调用它
   （`:2330-2333`：`if (!preserve) { reset(); test_smr_masks(); } else { measure(); }`）。
2. 早退三条：无 `smrs`（非 stream matching）；`sCR0.EXIDENABLE=1`（此时 `SMR` 字段不参与匹配，
   "mask 带宽"没有语义，也避免拿 EXID 下的读回值去动 `streamid_mask`）；**没有空槽**
   （全 valid ⇒ 与 upstream `:1010` 同一保底语义：不测，保留固件的 OR）。
3. 命中空槽后：`old = read SMR[i]` → `write SMR[i] = GENMASK(30,16)`（**bit31 恒 0 ⇒ `VALID=0`**）
   → `val = read SMR[i]` → `write SMR[i] = old`（原值写回）。
4. `smmu->smr_mask_mask |= (val & GENMASK(30,16)) >> 16;` —— **OR 不是赋值**，
   所以"固件已证明在用"的位（本机 `0x2`）永不被丢掉，最坏情况退化成现状而不是更糟。
5. 不给 `streamid_mask` 赋值（ID 带宽完全由 `IDR0` 决定，preserve 下无需再测）。
6. 一条 `dev_notice`：`"\tpreserved SMR mask width 0x%x\n"` —— 设备窗唯一能直接看到"测到多少"的读数
   （父代理判据 §6 要用）。

**为什么"写到空槽"是安全的**（逐条，非推测）：`VALID=0` 的 SMR 不参与任何匹配（命中由 SMR 匹配决定，
S2CR 只在命中后生效）⇒ 写它的 `ID/MASK` 不改变任何在飞翻译；我们**不碰** S2CR/CB/sCR0/TLB；
写回原值让"一次性探针"对固件状态**零残留**（唯一的持久变化是内存里的 `smr_mask_mask`）。

**其它被考虑并否决的形状**：

| 形状 | 否决理由 |
|---|---|
| 把空槽 S2CR 临时改成 BYPASS 再复用 `test_smr_masks()` | 要**写固件 S2CR**（写-恢复窗口内固件流的路由被改），且 `:1019-1020` 收窄 `streamid_mask` 的问题仍在 |
| 直接 `smr_mask_mask |= streamid_mask`（`archive/20261219-reports-old/t82-0002-smmu-smr-20261204.md` §5.3 曾列的候选） | **过度推断**：ID 带宽 ≥ mask 带宽只是常见实现，不是规范保证；若硬件丢弃高位 mask，DT 里 `0x80` 会被"接受"但硬件按精确 ID 匹配 ⇒ 该 SID 不命中 ⇒ 落默认 S2CR（本机 cmdline `arm-smmu.disable_bypass=0` ⇒ **bypass**）⇒ 静默绕过翻译，属内存安全问题 |
| 放开 `arm_smmu_probe_device()` 的 mask 校验（只告警不返回错） | 把"校验"变成"不校验"，同一类静默绕过；且影响面远超本 bug |
| 不做内核件、只回到 DT 侧（0002 那条路） | `archive/20261219-reports-old/t82-0002-smmu-smr-20261204.md` §5.2 已证 DT 侧无解（`maxItems`+`mask & ~0x2` 双约束下最多 2 条） |

### 3.4 行为变化面（诚实列出）

- **修好**：mask ≤ 测得带宽的 master 恢复附件——本机预期 = CDSP 那 11 个 cb（22 行归零）；
  若将来 DT 用 `0x1001 0x80` 形态，q6apm-dai 也会通过（本件**未**改 DT，板覆盖仍是 4 条精确 ID，
  见 §5 的件内 DTB 复核）。
- **新风险**：这 11 个 cb **首次**在活的 SMMU 上真正申请 SMR / 建 group。若固件 SMR 与它们的 mask 形态冲突，
  `arm_smmu_find_sme()`（`:1035-1059`）可能复用槽或 `-ENOSPC`；若它们此前事实上走 bypass，改成翻译后
  可能出 context fault。**这两条只能上机判**（§6 判据 4/5）。
- **不影响**：非 preserve 的 SMMU（`else` 分支之外行为逐字不变：`:2331-2332` 与原 `:2295-2296` 相同顺序）。

## 4. 四道门（原始读数）

日志目录 = `out/t82-preserve-mask-20261204/logs/`。补丁 sha256 =
`bfb99f3b700bcae09e2d15ed54fd61e7a37cd63600f0682cb89ff30bec2b64f7`。

### 4.1 `git apply --check`（一次性 worktree @ `a6726a2de`）

worktree = `/tmp/t82pm-check`（`git worktree add --detach HEAD`，用后 `worktree remove --force` 删除）。
原文（`gate1-git-apply-check.txt`）：

```
正在检查补丁 drivers/iommu/arm/arm-smmu/arm-smmu.c...
rc=0
```

### 4.2 `checkpatch.pl --strict`（`build/daily/scripts/checkpatch.pl`）

原文（`gate2-checkpatch-strict.txt`）：

```
CHECK: Avoid CamelCase: <ARM_SMMU_GR0_sCR0>
#54: FILE: drivers/iommu/arm/arm-smmu/arm-smmu.c:1045:
+	if (arm_smmu_gr0_read(smmu, ARM_SMMU_GR0_sCR0) & ARM_SMMU_sCR0_EXIDENABLE)

CHECK: Avoid CamelCase: <ARM_SMMU_sCR0_EXIDENABLE>
#54: FILE: drivers/iommu/arm/arm-smmu/arm-smmu.c:1045:
+	if (arm_smmu_gr0_read(smmu, ARM_SMMU_GR0_sCR0) & ARM_SMMU_sCR0_EXIDENABLE)

total: 0 errors, 0 warnings, 2 checks, 50 lines checked
```

⇒ **0 errors / 0 warnings**；两条 CHECK 是**树内既有寄存器宏名**（SMMU 规范大小写），任何碰 `sCR0` 的新增行都会命中：
树里同样的名字在 `arm-smmu.c:1745,1771,1778,2153,2155,2337`、`arm-smmu-impl.c:16`、`arm-smmu-qcom.c:520-521`
都是**既有行**。按"只忽略这一类误报"再跑一次（`gate2b-checkpatch-strict-ignore-camelcase.txt`）：

```
total: 0 errors, 0 warnings, 0 checks, 50 lines checked
… has no obvious style problems and is ready for submission.
rc=0
```

（checkpatch 的 rc=1 是因为存在 CHECK 项，不是因为 error/warning。）

### 4.3 `python3 scripts/msg-style-check.py`（`gate3-msg-style-check.txt`）

```
   subject: iommu/arm-smmu: measure SMR mask width with preserved maps
   长度: 正文 15 行(不含 2 行 trailer) / 最长行 75 列 / 3 段
   OK
VERDICT: GREEN
rc=0
```

commit message 末段明写 **fork-local / 不是上游提交**（"Fork-local change for the local
preserve-boot-mappings ABI, not an upstream submission."）。

### 4.4 `arm-smmu.o` + `arm-smmu-qcom.o` 交叉编译（`aarch64-linux-gnu-`，`-j4`）

```
build-slot take y700-elden:t82-preserve-mask --jobs 4
  TAKE id=064439-1008122-y700-elden_t82-preserve-mask -j4（预算 26，剩余 22）
make -C /tmp/t82pm-build -j4 … drivers/iommu/arm/arm-smmu/arm-smmu.o drivers/iommu/arm/arm-smmu/arm-smmu-qcom.o
  CC      drivers/iommu/arm/arm-smmu/arm-smmu.o
  CC      drivers/iommu/arm/arm-smmu/arm-smmu-qcom.o
  make rc=0
build-slot drop --owner y700-elden:t82-preserve-mask   → DROP … drop rc=0
```

「补丁真的进了目标文件」的独立证据（`arm-smmu-o-evidence.txt`）：

```
strings /tmp/t82pm-build/drivers/iommu/arm/arm-smmu/arm-smmu.o | grep -i "preserved SMR mask width"
	preserved SMR mask width 0x%x
strings <树内 pristine arm-smmu.o> | grep -c "preserved SMR mask width"   → 0
sha256 新 = fd6ca994a6ba67d98728c3077d09399dcbbdccb9ef7631c2223244fdeacb17fb
sha256 旧 = b9e4701e096d749ae09de428de590883d8a2a90e418cbaa0e9deff33bfc1b9df
```

（`nm` 里没有 `arm_smmu_measure_smr_mask_width`：它 `static` 且只有一个调用点 ⇒ 被内联；用字符串定位。
另外这条 `dev_notice` 在整枚内核镜像里也只出现 1 次，见 §5 件内复核。）

## 5. 成对件（父代理上机用）

按 `archive/20261219-reports-old/t82-0003-0004-build-20261204.md` §6 的配方，**只打这一枚补丁**（**未打** 0001/0002/0003/0004）：

```bash
cd /home/xuqianhui/y700-elden
WT=/tmp/t82pm-build
git -C build/replay-20261129/pristine-7.3.6 worktree add --detach $WT HEAD
cp build/replay-20261129/pristine-7.3.6/.config $WT/.config        # sha 22cc3294d057…（源）
git -C $WT apply "$PWD"/patches-userland/arm-smmu-preserve-mask-20261204/0001-*.patch
git -C $WT update-index --assume-unchanged drivers/iommu/arm/arm-smmu/arm-smmu.c
. scripts/env-build.sh
make -C $WT ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" syncconfig
( cd $WT && make -s ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" kernelrelease )  # 7.3.6-debug-vk189-suspend-ga6726a2def8f
build-slot take y700-elden:t82-preserve-mask-img --jobs 12
JOBS=12 KDIR=$WT bash scripts/build-kernel.sh
VERSION=t82-preserve-mask-20261204 KDIR=$WT RAMDISK="$PWD/out/ramdisk-vk189-extracted.cpio.gz" bash scripts/build-boot.sh
build-slot drop --owner y700-elden:t82-preserve-mask-img
```

| 项 | 值 |
|---|---|
| 镜像 | `out/boot-elden-t82-preserve-mask-20261204.img`，85,848,064 B |
| sha256 | **`4947b447b399ec97f0c353ccfaa294b9e17dbb5520a71d82366462c78761cff5`**（脚本 O_DIRECT 直读） |
| kernelrelease | **`7.3.6-debug-vk189-suspend-ga6726a2def8f`**（= 在机 `/lib/modules` 目录名；`assume-unchanged` 钉住，踩坑同 0003/0004 报告 §2） |
| `Image.gz` | 21,087,099 B，sha256 `7525da06b5805cd05a273ea4260c088c4c221f38d6045019dbb5e71406b5b30f` |
| DTB | 153,136 B，sha256 `8d1468a4d6e0b29a1bd9e9f7b7b76d447cd422bf576bb1c7dc5aa77d89ed8968`（留档 `out/t82-preserve-mask-20261204/artifacts/…dtb`；worktree 删除前的唯一副本） |
| ramdisk | `out/ramdisk-vk189-extracted.cpio.gz`（生产同代，62M/64,595,425 B，sha256 `3282ae6c0c4dbf2de55ad1be3b04f9a4ec1db9478ce2b8c6b1c5b38cf9b0706e`） |
| manifest | `out/boot-elden-t82-preserve-mask-20261204.manifest`（脚本生成 + lane I appendix） |
| cmdline | `console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 elden_root=LABEL=linux androidboot.slot_suffix=_b` |

打包闸门（`build-boot.log` 原文）：

```
[assert] ✅ ABI 敏感项一致（27 项）
[assert] ✅ 内核闸门通过：config 锚点 / System.map 符号 / UTS 对齐 / 非陈旧（/tmp/t82pm-build/arch/arm64/boot/Image.gz）
wrote …/boot-elden-t82-preserve-mask-20261204.img (85848064 bytes)
```

独立复跑：`KDIR=/tmp/t82pm-build bash scripts/assert-kernel-sane.sh` → **rc=0**（`assert-kernel-sane-standalone.txt`）。

段级对账（`image-segment-reconcile.txt`，`mkbootimg.py --unpack` 回读 + `cmp`）：

| 段 | 段 sha256 | 对照 | 逐字节 |
|---|---|---|---|
| kernel 21,087,099 B | `7525da06…5b30f` | worktree `arch/arm64/boot/Image.gz` | **IDENTICAL** |
| dtb 153,136 B | `8d1468a4…8968` | worktree 合并 DTB | **IDENTICAL** |
| ramdisk 64,595,425 B | `3282ae6c…706e` | `out/ramdisk-vk189-extracted.cpio.gz` | **IDENTICAL** |

件内复核（`image-content-check.txt`）：

- `zcat kernel | strings | grep -c "preserved SMR mask width"` = **1**（补丁在件里）；
- 件内 DTB：`qcom,preserve-boot-mappings;` 在（第 5768 行）⇒ **preserve 路径真的会被走到**；
- 件内 DTB 的 `q6apm-dais`：`iommus = <0x29 0x1001 0x00 0x29 0x1081 0x00 0x29 0x1041 0x00 0x29 0x1061 0x00>`
  （= 板覆盖 4 条精确 ID，mask=0 ⇒ 本件上它们**本来就通过**校验，音频侧是"不回退"判据，不是"修好"判据）；
- 件内 DTB 的 `compute-cb@1`：`iommus = <0x29 0x19c1 0x00 0x29 0xc21 0x00 0x29 0xc01 0x40>`
  （mask `0x40` ⇒ 本件的**目标变量**）。

主机侧共享件保护：`build-boot.sh` 会 `cp -a` 到别名 `out/boot-elden.img`；本轮打包后**已还原**为打包前原件
（`2c876cf89ac626132c1c3889a09440a44701a0d8ec78a3e3429490c59e223870`，与 `logs/out-snapshot-before.txt` 一致）；
`out/initramfs-slim.cpio.gz` 被脚本重建但**字节相同**（`6f34e111…`，未变）。

### 5.1 单变量 vs 与 0003+0004 同打（任务要求的取舍）

**默认已按单变量执行**，理由：

1. 0003+0004 是**显示面**改动，且 0003 已在设备窗判过 FAIL（新增 10 条 context fault，
   `patches-userland/dt-fixdts-20261203/README.md` 首段）。同打时任何显示/cb 侧异常都无法在"mask 定宽"
   与"mdss 换 master"之间归因 ⇒ 一次设备窗花掉两条假设。
2. 本 bug 的判据（22 行归零 + 11 个 cb 建组）**不需要**显示改动就能被判；
3. 单变量件 = 与生产件**只差 38 行**，异常时回滚语义干净。

若父代理另有目的要"一次看到 mask 定宽 + 显示 master 修正"的同打件，**应当另出一张**
（0003+0004+0001；`arm-smmu.c` 上 0004 在 `arm_smmu_probe_device()` 附近、0001 在 `arm_smmu_device_probe()`，
hunk 不重叠，可同打），判据要**分开记**（显示面按 0003 报告的判据、SMR 面按本报告 §6），
本 lane 未出该件。

## 6. 上机判据（设备操作归父代理；本 lane 零设备动作）

冷起（`fastboot boot out/boot-elden-t82-preserve-mask-20261204.img`，零写盘），全部判据对**同一次启动**的 dmesg：

| # | 判据 | 期望 | 基线对照（`out/t82-coldboot-20261203-124301/dmesg.txt`） |
|---|---|---|---|
| 1 | `grep -c 'out of range for SMMU'` | **0** | 22 |
| 2 | `grep -c '32300000.*compute-cb.*Adding to iommu group'` | **≥ 11**（去重 cb = `@1 @2 @3 @4 @5 @6 @7 @8 @12 @13 @14`） | 0 |
| 3 | `grep 'preserved SMR mask width'` | **有且仅 1 行**，值 = 硬件带宽（见下「读数含义」） | 无此行（= 补丁没生效） |
| 4 | `grep -c 'Unhandled context fault'` | **0** | 0 |
| 5 | `grep -c 'Adding to iommu group'`（全篇） | **≥ 26 + 11 = 37**（26 = 基线，11 = 新增 cb；允许更多，不允许少） | 26 |
| 6 | 音频：`grep -c 'dais: Adding to iommu group'` + 实际放音 | **1（不回退）+ 出声**；不应新增 `q6apm-dai … out of range` | 1，出声正常 |
| 7 | 显示：冷起后屏上正常出桌面/无花屏撕裂；`dmesg` 无 `arm-smmu 15000000.iommu: Unhandled context fault`、无 `ae01000.display-controller` 相关 iommu 错 | 与生产件同 | 生产态 |
| 8 | 回归面：`dmesg` 里 `arm-smmu` 相关**无新增** `WARNING/BUG/Unable to handle`；`iommu group` 数不少于基线 | 同上 | — |

**读数 3 的含义（这条最容易误判）**：

- 值 **> `0x2`**（例如 `0x7fff`）= 硬件 mask 带宽确实比固件 OR 宽，判据 1/2 的归零就归因于本补丁；
- 值 **= `0x2`** = "测出来真的只有 bit1" ⇒ 补丁**没解决问题**（fastrpc 仍应报 22 行），
  此时应对照 `0x2` 反思：可能是空槽选择不对（例如全表 valid）、或 `sCR0.EXIDENABLE=1` 走了早退、
  或硬件真的不实现高位 mask ⇒ 结论应改成"fastrpc 的 mask 形态在本机不受支持"，回到 DT 侧讨论（不在本 lane）；
- **没有这一行** = 函数早退（`!smrs` / EXIDENABLE / 无空槽）或补丁没进镜像（§5 已证在件里）。

另外两条**取证建议**（可选，能一次闭合 §8 的两个未证）：`dmesg | grep -c 'stream matching with'` 确认
`15000000.iommu` 仍是 132 组；若能从 SMMU 私有寄存器读回（本 lane 无设备权限）读 `SMRn` 表可核对
"测得带宽 vs 固件在用位"——不做也不影响上面 8 条判据。

## 7. 回滚

- **零写盘**：本件只经 `fastboot boot`（RAM 起，不刷任何分区）。回滚 = **重启** ⇒ 直接回到生产 slot 件。
- 判"是否已回到生产件"：本件的 UTS **故意与生产件同串**（`…ga6726a2def8f`），所以**不能**用 `uname -r` 区分；
  用两条：(1) `dmesg | grep -c 'preserved SMR mask width'` = 0（此串只存在于本件的内核里）；
  (2) `sha256sum /dev/block/by-name/boot_b` = 生产件 `2c876cf8…`——本 lane 未刷写，分区内容**未被触碰**。
- 若用 kexec 热重载（`scripts/kexec-boot.sh`），回滚同样是硬重启。

## 8. 风险 / 未证

1. **NUMSIDB 未读**（§1 #10）：`streamid_mask` bit15 是否= 1 未证 ⇒ "原样复用 `test_smr_masks()` 会置 `VALID`"
   是**条件结论**。本补丁不依赖它（我们根本不写 bit31），但否决 (a) 的理由因此写作"证不出来"而非"一定发生"。
2. **`sCR0.EXIDENABLE` 未读**：本机大概率为 0（qcom SMMU-500 惯例），但离线不可证。运行时由补丁自己读该位决定是否测。
3. **固件 valid SMR 条数未读**：空槽存在性依赖它。若固件把 132 组全占满 ⇒ 早退，行为退回现状（22 行仍在，
   但不会更糟）；设备窗判据 3 会立刻暴露。
4. **新附件的 11 个 cb 可能引入 context fault**（§3.4）：这是本件最需要设备窗证的面；判据 4/5 覆盖。
5. **与固件 SMR 的 mask 冲突**（`arm_smmu_find_sme()` 复用/`-ENOSPC`）：需要实测；`-ENOSPC` 会打
   `arm_smmu_master_alloc_smes: not enough stream mappings` 之类，注意 `grep iommu` 时别漏。
6. **`assume-unchanged` 的假象**：manifest 的 `kernel_git_state=clean` 是被索引位屏蔽出来的；真实改动 =
   `patched_files_diff_stat`（+38 行，1 文件）。若日后要正式提交，必须先落真 commit 再编，否则 UTS 永远撞 `-dirty`。
7. **`.config` 漂移**：`make syncconfig` 回写 11 行 `CONFIG_RUSTC_*`（`CONFIG_RUST=n`，不在 `ABI_KEYS`），
   `config_sha256` 因此 `22cc3294… → fa7701a7…`；ABI 门实测通过（27 项）。
8. **未做**：QEMU 对照（本件判据全是 SMMU 寄存器/固件状态，QEMU virt 无 `qcom,preserve-boot-mappings` 形态，
   参考链无意义）、`CHECK_DTBS`、`gate-board-dts-pure-upstream.sh`（本件不动 DT）、上游化评估（§9）。

## 9. 与上游的关系

本件是 **fork-local**，**不进 `patches/upstream/`、不外发**。它的存在本身是本地 ABI 的后果：
`qcom,preserve-boot-mappings` 是私有属性（binding 里靠本地放宽，见 `archive/20261219-reports-old/local-binding-audit-20261201.md:83-85`
`keep-local` + 「arm-smmu preserve 系列立项」，台账 D37）。真正收口要两步、且都需 §7 M 系列口径的独立批准：

1. 把 "preserve 下如何确定 `smr_mask_mask`" 做成上游能讨论的形状（本补丁是**候选实现**，
   但语义挂着私有属性 ⇒ 上游化前必须先把属性变成可讨论的形态，例如"保留固件 mapping"进入 IOMMU 主线的某条既定机制）；
2. `arm_smmu_test_smr_masks()` 自身 `ARM_SMMU_SMR_MASK` 覆盖 `VALID` 的重叠，**是一枚独立的上游小补丁候选**
   （与本机 bug 无关，纯正确性；本轮只记录，不立项、不出件）。

## 10. 本轮边界

- 未 ssh/adb/fastboot、未刷任何分区、未外发、未 commit/push 主仓、未改 `patches/upstream/`、未改 `TASKS/` 状态行、
  未改 `versions/` 台账。
- 新增文件：`patches-userland/arm-smmu-preserve-mask-20261204/{0001-*.patch,README.md}`、
  `out/boot-elden-t82-preserve-mask-20261204.img`、`…manifest`、`out/t82-preserve-mask-20261204/logs/`（13 份）、
  `out/t82-preserve-mask-20261204/artifacts/…dtb`、本报告。
- 主树 `build/replay-20261129/pristine-7.3.6` `git status --porcelain` = **空**（补丁在一次性 worktree 里打/编，
  该 worktree `/tmp/t82pm-build` 收尾已删）。
