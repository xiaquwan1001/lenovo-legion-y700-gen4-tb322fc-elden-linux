# elden 板 DTS v12 备料（**未投递**、未 commit、日常线树未动）

> 轮次：2026-12-01。输入：`archive/20261219-reports-old/t82-pcie-vdda-fix-20261201.md`（**§6 父代理更正**：0005 不能单发）、
> `archive/20261219-reports-old/t82-fixdts-deviceplan-20261201.md`（7 条 fix-dts 全部需设备窗）、上一代
> `../elden-dts-v10-20261126/`（已投）与 `../elden-dts-v11-20261126/`（纯 cover 文本备料）。

## 三问门

1. **改什么**：只收「不需要新上机验证就能改」的项 = **恰好 1 条**：
   - **pcie0 删 `vdda-supply`（v12-0001）**。理由：同一轨 `vreg_l1f_0p88` 由 `&pcie0_phy` 的
     `vdda-phy-supply`（daily 板文件 L2479）继续申请使能，删 controller 节点这一行是供电无操作
     （`archive/20261219-reports-old/t82-pcie-vdda-fix-20261201.md` §2，父代理 §6 复核「成立」）；
     依据 = 上游 `qcom,pcie-sm8550.yaml`（v7.3.5/7.3.6 逐 tag 比对）无任何 supply 声明 +
     上游全部板级 DT 无人在 PCIe controller 节点写 `vdda-supply`（herobrine 等只写
     `vddpe-3v3-supply`）+ 驱动侧缺失 supply 走 dummy regulator 回退
     （`pcie-qcom.c:1007-1013`、`regulator/core.c` NORMAL_GET 分支）。
2. **不收什么（及为什么）**：fix-dts 计划（2026-12-01）的 7 条 **D03/D15/D16/D28/D29/D37/D41 全部不收**
   ——该报告 §0/§6 的结论是 7 条的**硬件行为半边 QEMU 均无判据面，全部需上机设备窗**
   （D03 裁 MX 会动摇 UFS/PCIE/GPU 时钟链、D15/16 裁 SMMU stream 影响音频、D28/29 挪 SMMU 附件
   影响显示链、D37/D41 是行为属性删除）。**没有一条满足「纯 DT 可改且不需上机」**，故 v12 实质改动
   只有 v12-0001 一枚。
3. **何时投**：见下节「为何是 v12 而非单件」与文件尾「投递前还缺什么」——**本目录现在不可投**，
   等板文件系列走到包含 pcie 节点的那一代再把它折进去（或先落日常线树）。

## 为何是 v12 而非单件（t82-pcie §6 的直接结论）

`sm8750-lenovo-elden.dts` **不在 mainline**（v7.3.6 树无此文件），对干净 `v7.3.6` worktree
`git apply --check` rc=1 ⇒ 本补丁**不能作为独立补丁投上游**，只能：
(a) fold 进 elden 板级 DTS 系列的未来某代（即本 v12+ 命名空间）作为 fixup —— **注意**：在飞的
   v10 2/2 板文件是 136 行骨架（board clocks / reserved GPIO / camera PMIC，**无 pcie 节点**，
   cover「Scope of this series, and what follows」明写 pcie 属 console/storage 一档的后续系列），
   所以**在飞系列本身也没有可改的行**；真正落点 = 未来板文件扩到 pcie 那一代，届时**新增内容里
   根本不写 `vdda-supply`**（本补丁即该语义的载体/证据），或
(b) 先用于修正日常线树（本目录不动日常线树，按硬约束留给落地轮执行）。
另：v12-0001 与已发的 binding 0001（`../board-dts-conformance-20261201/0001-…document-vdda-supply…`）
**互斥**，任何时刻只允许一条落地（应对口径见 t82-pcie §4）。

## 文件

| 文件 | 说明 |
|---|---|
| `v12-0001-…drop-undeclared-vdda-supply-from-pcie0.patch` | 唯一补丁：板文件删 1 行（`[PATCH v12 1/1]`，v10 体例：From/Date/Subject/Signed-off-by 不带 trailer 之外的花样） |
| `GATES.md` | 门禁账（apply --check / dtbs_check 前后诊断数 / checkpatch / 基线与 worktree 记录） |
| `logs/` | 各门原始输出（before/after dtbs_check、config prep） |

## 生成方式（可复现）

- 基线 = 日常线树 `build/replay-20261129/pristine-7.3.6` 仓库 `a6726a2de`（与 t82-pcie 验证轮同一 HEAD）。
- 一次性 worktree `/tmp/dts12-wt`：删 `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` L2470
  （`vdda-supply = <&vreg_l1f_0p88>;`）→ worktree 内临时 commit → `git format-patch -1` →
  Subject 改 `[PATCH v12 1/1]` → 落本目录。**主仓未 commit**，日常线树零改动。

## 门禁结论（细节见 `GATES.md`）

| 门 | 结果 |
|---|---|
| `git apply --check`（干净 a6726a2de 树） | **rc=0**，无 offset/fuzz |
| `CHECK_DTBS=1 W=1`（日常线 binding 回退 `v7.3.6-base` 后） | 前 **2** 条 → 后 **1** 条（恰删 D38 的 `pcie@1c00000 Unevaluated 'vdda-supply'`；剩 tnoc periphid 既有项，零新增） |
| `checkpatch.pl --strict --no-signoff` | **0E/0W/0C**（7 行） |

## 投递前还缺什么

1. **落点**：板文件系列走到「console/storage（含 pcie0）」那一代时，新增 pcie0 节点**不得带**
   `vdda-supply`；本补丁届时作为该代 fixup 或直接体现为「从未写过」。在那之前本目录只是备料。
2. **设备窗项（不阻塞 v12-0001，但阻塞其余 DTS 修正）**：D03/D15/D16/D28/D29/D37/D41 共
   ≈3–4 轮冷起（`archive/20261219-reports-old/t82-fixdts-deviceplan-20261201.md` §6 总表），各条探针命令在该表。
3. **DTC 警告面**：本补丁本身不引入任何 DTC 警告（dtbs_check 后诊断净减 1）；daily 板文件既有的
   `splash_region` unit_address_vs_reg、`dsi@ae96000` avoid_unnecessary_addr_size、
   tnoc periphid 三条与 pcie 无关，本轮不动。
4. **互斥裁决**：binding 0001 若收到 reviewer 回信须按 t82-pcie §4 二选一；在裁决前**本补丁不投**。
5. **谁来 Ack / Cc**（`get_maintainer.pl --no-rolestats` 现查）：To `andersson@kernel.org`
   （Bjorn，沿用 v10 收件口径）；Cc `konradybcio@kernel.org`、`robh@kernel.org`、
   `krzk+dt@kernel.org`、`conor+dt@kernel.org`、`linux-arm-msm@`、`devicetree@`、`linux-kernel@`。
   1/2（binding）的 `Acked-by: Krzysztof` 已在飞；本枚属 arm64 dts 面，无既有 Ack 可继承。

## 纪律

- **未发信**（连 dry-run 都未跑）、**未 commit 主仓**、**未改日常线树**、**未动 v10/v11/board-dts-conformance 目录**。
- `/tmp/dts12-wt`、`/tmp/dts12-obj` 为本轮一次性验证产物，收工即清理。
