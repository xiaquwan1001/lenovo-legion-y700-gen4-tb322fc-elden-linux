# T82 · pcie vdda drop 项落地包（2026-12-01）

> 结论先行：**D38 = DT 写了 binding 未声明的属性**（不是 binding 缺口），选**路线①改 DT**：删 `vdda-supply` 一行，草案 = `patches/upstream/board-dts-conformance-20261201/0005-arm64-dts-qcom-sm8750-lenovo-elden-drop-undeclared-vdda-supply-from-pcie0.patch`。0001（已发）留作备选，应对口径见 §4。本轮零 commit、零投递，唯一写入 = 0005 草案 + 本报告。

## 1. 定真名（三方证据）

| 主体 | 事实 | 原文位置 |
|---|---|---|
| 上游 binding v7.3.5/7.3.6 | `qcom,pcie-sm8550.yaml` **完全没有 `supply` 字样**（v7.3–v7.3.5 四个 tag 逐一下载比对，md5 一致）；唯一允许的 PCIe 供电 = `$ref: qcom,pcie-common.yaml#` 里的 `vddpe-3v3-supply`（common L95-96） | `git show v7.3.6-base:Documentation/devicetree/bindings/pci/qcom,pcie-sm8550.yaml`（base tag = pristine linux-7.3.6）grep `vdda\|supply` = 空 |
| 驱动 | sm8750 走 `qcom,pcie-sm8750` →（无专表，fallback 见下）1.9.0 ops → `qcom_pcie_get_resources_2_7_0`：`res->supplies[0].supply = "vdda"; res->supplies[1].supply = "vddpe-3v3";` + `devm_regulator_bulk_get`（**非 optional**，但 DT 缺属性时 core 走 dummy regulator 回退，`drivers/regulator/core.c` `_regulator_get_common` NORMAL_GET 分支 L2447-2460） | `drivers/pci/controller/dwc/pcie-qcom.c:1007-1013`（2_7_0 get_resources）；ops 映射 `:1556-1565`（ops_1_9_0.get_resources = get_resources_2_7_0）；`:2540` `{ .compatible = "qcom,pcie-sm8550", .data = &cfg_1_9_0 }`；`:481/:619` 的 `vdda` 读数属 2_1_0/1_0_0 老平台路径，与本板无关 |
| 本板 DT | `&pcie0 { vdda-supply = <&vreg_l1f_0p88>; vddpe-3v3-supply = <&vreg_l3g_1p2>; … }` | `build/replay-20261129/pristine-7.3.6/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` **L2470**（`vdda-supply`）、L2471（`vddpe-3v3-supply`，合法）；节点在 `sm8750.dtsi:5966` `pcie0: pcie@1c00000`，compatible = `"qcom,pcie-sm8750", "qcom,pcie-sm8550"` |

关键佐证：**上游没有任何板级 DT 在 PCIe controller 节点写 `vdda-supply`**（抽查 v7.3.5 `sm8550-mtp.dts`/`sm8550-hdk.dts`/`sc7280-herobrine.dtsi`——herobrine 只写 `vddpe-3v3-supply`）。上游约定 = 这条供电根本不声明，靠 dummy regulator 回退。

## 2. 路线裁决

- **选①（改 DT，删行）**，理由：
  1. 语义无损失：同一轨 `vreg_l1f_0p88` 由 `&pcie0_phy` 的 `vdda-phy-supply`（L2480）继续申请使能，删 controller 节点这行不改变供电状态；
  2. 与上游全部板级 DT 约定一致（见 §1）；
  3. 是 local-binding 审计 #10「drop」项的正解：删本地 binding 增量后 C38 回归 → 本草案把它闭嘴，binding delta 归零。
- ②（保 DT 名投 binding = 已发的 0001）降为备选：它给上游 binding 加一条**上游在树内无人使用**的属性，维护者有正当理由拒收。
- 不能「改名圆过去」：binding 允许的 controller 节点供电只有 `vddpe-3v3-supply`（且本板已写、是另一颗轨 L3G 1.2V），`vdda` 轨无合法别名。

## 3. Verify 记录

```
worktree = /tmp/pcievd-wt（pristine-7.3.6 仓库 HEAD a6726a2de = v7.3.6-base-5-g…）
  + binding 回退：git checkout v7.3.6-base -- Documentation/…/qcom,pcie-sm8550.yaml（回到无 vdda-supply 的上游原件）
  O=/tmp/pcievd-obj（复用日常 .config → olddefconfig）
① 驱动 reads 行：pcie-qcom.c:1007-1013（"vdda"+"vddpe-3v3" + devm_regulator_bulk_get）；binding required 行：
   上游 sm8550 yaml grep supply = 空；common.yaml:95-96 vddpe-3v3-supply
② 前后诊断（make O=… CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb，grep "elden.dtb:"）：
   前 2 条：pcie@1c00000 Unevaluated 'vdda-supply'（=D38 复现） + tnoc periphid regex（既有，不相关）
   后 1 条：仅剩 tnoc 那条；diff = 恰好删去 D38，零新增
③ 草案 apply --check（对干净 worktree，binding 回退态）：rc=0
④ git status --porcelain（主仓）：本轮仅新增 0005 草案一个文件；
   其余 dirty（.pi/plans/…、gate 脚本、versions/*、t84 报告）为轮前已存在，非本轮改动
⑤ /tmp worktree 已 git worktree remove，残留态 CLEAN
```

## 4. 0001 被维护者拒收的应对口径（本轮不做动作）

- 若 reviewer 论点 =「上游没有 DT 用它 / driver 对缺失 supply 有 dummy 回退」：**接受拒收**，改走 0005（删板 DT 行），local-binding delta 同样归零；回复口径 = 如实披露曾投 0001、说明本板同轨供电由 pcie0_phy `vdda-phy-supply` 承接、撤回该方向。
- 若 reviewer 论点 =「但驱动确实 bulk_get "vdda"，binding 应如实声明」：这是可辩护面（apq8064/msm8996 老 binding 有同款先例）；维持 0001，则 0005 **不投**，本地保留 vdda-supply 声明直至 0001 落版。
- 两条互斥：任何时刻只允许一条落地；0005 文件头已注明 draft-only 与互斥关系。
- 触发复核的时点 = 0001 收到第一封 reviewer 回信时（按外发策略：允许 agent 代拟回信，三件前提照旧）。

## 5. 遗留

- 0005 属于 `board-dts-conformance-20261201` 系列命名空间但**不追加进已发的 1/3–3/3 序列**；若走 0005 路线应单发（编号顺延或独立 v1），投递仍按 §7 逐次批准。
- 本机日常线树（daily）的 DT/L binding 未动；`scripts/gate-board-dts-pure-upstream.sh` 在 0005 实际应用后才需要把 `qcom,pcie-sm8550.yaml` 从 LOCAL_MODIFIED_BINDINGS 移除（本轮不改脚本，遵守硬约束）。

---

## 6. 父代理复核更正（2026-12-01，**本节覆盖 §3 的 apply 结论**）

1. **0005 不能作为独立补丁投上游**：`sm8750-lenovo-elden.dts` **不在 mainline**（`v7.3.6` 树里 `arch/arm64/boot/dts/qcom/` 无此文件，父代理 `ls` 现查），
   对**干净 `v7.3.6` worktree** `git apply --check` 是 **rc=1**（`No such file or directory`）。§3 的「apply --check rc=0」是在**日常线树**上得到的，不能当投递门证据。
   ⇒ 0005 的正确归位 = **fold 进 `elden-dts-v12+` 板级系列**（作为一枚 fixup），或先用于修正日常线树；**不得单发**。
2. **D38 的上游化解法随板文件一起走**：binding 0001（已发）是在给上游加一条「上游无人使用」的属性，被拒概率高；正解 = 板文件进上游时不写 `vdda-supply`（本草案那一行），
   届时 0001 可主动 withdraw 或按维护者意见改造。
3. 其余结论（真名/上游约定/dummy regulator 回退/删行不改变供电）经父代理抽读 `pcie-qcom.c:1007-1013` 与 `v7.3.6` binding **成立**，保留。
