# elden-dts-v12 备料（2026-12-01）

> 任务：把本轮 DTS 侧修正（pcie `vdda-supply` 删行）整成可投的后续系列草案。
> 输入：`archive/20261219-reports-old/t82-pcie-vdda-fix-20261201.md`（§6 父代理更正必读）、
> `archive/20261219-reports-old/t82-fixdts-deviceplan-20261201.md`、`patches/upstream/elden-dts-v11-20261126/`（体例）。
> 唯一写入 = `patches/upstream/elden-dts-v12-20261201/**` + 本文件。零 commit、零投递、日常线树未动、v11 目录未动。

## 1. v12 收录判定

**只收不需要新上机验证就能改的项 —— 现查结果 = 恰好 1 条**：

| 项 | 理由一行 | 依据 |
|---|---|---|
| **收**：pcie0 删 `vdda-supply`（v12-0001，1 行删除） | 同轨 `vreg_l1f_0p88` 由 `&pcie0_phy` 的 `vdda-phy-supply` 继续申请，删行是供电无操作；与上游全部板级 DT 约定一致 | `archive/20261219-reports-old/t82-pcie-vdda-fix-20261201.md` §2（父代理 §6 复核「成立」）；上游 `qcom,pcie-sm8550.yaml` v7.3.5/7.3.6 无 supply 字样；`pcie-qcom.c:1007-1013` + dummy regulator 回退 |
| **不收**：D03（gcc power-domains 裁 MX） | 裁错会打挂 UFS/PCIE/GPU 时钟链，**需设备窗** | fix-dts 计划 §D03/§6 |
| **不收**：D15/D16（q6apm dais iommus 4→2） | 改 ADSP 音频 SMMU stream 映射，**需设备窗**（放音频验 context fault） | 同上 §D15/16/§6 |
| **不收**：D28/D29（mdss iommus 归位） | 改显示链 SMMU 附件与故障域，**需设备窗**（冷起 fbcon 判据） | 同上 §D28/29/§6 |
| **不收**：D37（preserve-boot-mappings） | 删属性动 WiFi/modem 存活面，**需设备窗**（两轮冷起对照） | 同上 §D37/§6 |
| **不收**：D41（battery-current-inverted） | 删属性动电量符号解释（静默错读），**需设备窗**（sysfs 取证） | 同上 §D41/§6 |

fix-dts 计划 §0 的总论「7 条全部 = 需上机设备窗」逐条核对后无一例外 ⇒ v12 实质改动仅 v12-0001 一枚。
（D38 在台账旧值是 `fix-binding`/0001，t82-pcie 报告已裁决改走 DT 删行，台账口径以该报告为准。）

## 2. 落地形状与「为何是 v12 而非单件」

t82-pcie §6：`sm8750-lenovo-elden.dts` 不在 mainline，0005 单发对干净 v7.3.6 `git apply --check` rc=1 ⇒
**必须 fold 进板级系列（v12+ 命名空间）或先修日常线树，不得单发**。补充现查：在飞的 v10 2/2 板文件是
136 行骨架（cover「Scope…」明写 pcie 属后续 console/storage 档），**在飞系列里也没有这一行可删**；
所以 v12-0001 的真实身份 = (a) 未来板文件扩到 pcie 那一代的 fixup 语义载体（新增节点不写 `vdda-supply`），
或 (b) 日常线树先行修正。本目录现在**不可投**，与 binding 0001（已发）互斥（t82-pcie §4 二选一）。

## 3. 产物

`patches/upstream/elden-dts-v12-20261201/`：

| 文件 | 说明 |
|---|---|
| `README.md` | 三问门 + 为何是 v12 而非单件 + 投递前还缺什么 + Cc 名单 |
| `v12-0001-…drop-undeclared-vdda-supply-from-pcie0.patch` | 唯一补丁（`[PATCH v12 1/1]`，删 1 行），`git format-patch` 生成于 /tmp worktree，基线 `a6726a2de` |
| `GATES.md` | 门禁账 |
| `logs/{config-prep,dtbs-check-before,dtbs-check-after}.log` | 原始输出 |

## 4. Verify 结果（对应任务四条）

1. **apply --check**：干净 `a6726a2de` 树 rc=0，无 offset/fuzz。
2. **dtbs_check**（binding 回退 `v7.3.6-base` 后，`CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb`）：
   前 **2** 条（`pcie@1c00000 'vdda-supply' was unexpected` + tnoc periphid）→ 后 **1** 条（仅 tnoc）；
   净减恰 D38 一条，零新增。
3. **checkpatch --strict --no-signoff**：0E/0W/0C（7 行）。
4. **`git status --porcelain`（主仓）**：见下节自证，仅新增 v12 目录 + 本报告。

## 5. 收尾自证与残留风险

- build-slot：take `y700-elden:dts12`（id 205952-3280839-y700-elden_dts12）→ 本轮收工 `drop`。
- `/tmp/dts12-wt`、`/tmp/dts12-obj` 验证产物已 `git worktree remove --force` / 删除。
- 残留风险：
  1. v12-0001 与已发 binding 0001 互斥，裁决权在 reviewer 回信（t82-pcie §4）；裁决前本补丁不投。
  2. 「fold 进 v12」目前无补丁可落的宿主（在飞板文件无 pcie 节点）；若板文件系列在 pcie 落点前
     先出 v12（如带 SPMI/RPMh power 系列），本枚顺延为 v13+ 或随 power 后那代走。
  3. D38 台账行（`versions/dt-conformance-ledger.tsv`）现值仍是 `fix-binding`/0001，与本裁决不一致；
     本轮硬约束禁改 `TASKS/`，台账行修正留给有写权限的轮次。
