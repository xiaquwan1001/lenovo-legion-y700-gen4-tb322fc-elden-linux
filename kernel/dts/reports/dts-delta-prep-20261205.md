# elden DTS v10 `2/2` delta 备料报告（2026-12-05，lane d，**未发**）

> 任务 = 第二十轮 lane d：把 v10 2/2 相对已 applied 件（`ca0eb21c2777` = v7 内容）的真增量
> （`+vin12/vin34/vin5/vin7-supply` 4 行 + VSYS 注释改写）备成 **1 枚 delta 系列**（cover + 1 patch），
> 四道门实测 + `SEND.sh --dry-run`，**只备料不发**。产出目录 =
> `patches/upstream/elden-dts-v10-delta-20261205/`（README 为主账，本文件是轮账）。

## 1. 基线（现查，不猜）

| 项 | 读数 |
|---|---|
| applied 1/2 | `65f5541efa94ef8b505a85d402576e8d0b1338a2`（Bjorn，qcom for-next；for-next `qcom.yaml` `grep -c elden` = **1**，2026-12-05 实测） |
| applied 2/2 | `ca0eb21c27772d08352fa34281a7991ab1aaa898`（**v7 内容**，dts 129 行新增文件） |
| for-next dts 现态 | `?h=for-next` plain 文件与 `ca0.patch` 重建内容**逐字节相同**（`diff -q` 空）⇒ ca0 之后 for-next 无他人改动，delta 基线成立（本机 `linux/` 精简 checkout 不含上游提交，`git log -- <file>` 不可用，判据走 plain 逐字节比对，已写进系列 README） |
| delta 内容 | 与 v10 2/2 − v7 2/2 的逐行比对结论一致：只 +4 条 `vin*-supply` + 注释改写，**无其他漂移** |

## 2. 系列

```
0000-cover-letter.patch   一页 cover：what/why-now/基线 sha/测试环境/AI 披露；无 changelog 墙
0001-arm64-dts-qcom-sm8750-lenovo-elden-describe-camera-P.patch
                          delta：arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts

```
$ git diff --stat   # delta（applied 状态 → v10 2/2 内容）
 arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts | 13 ++++++++++---
 1 file changed, 10 insertions(+), 3 deletions(-)
```
README.md  SEND.sh  logs/
```

commit message 引 `ca0eb21c2777`（checkpatch 0E/0W/0C 需树内含该提交，已 `git fetch --depth=1`
qcom 树该 sha 消除 WARNING；无树时是环境性 WARNING 非 ERROR）。

## 3. 四道门读数（2026-12-05，原始输出在系列 `logs/`）

| 门 | 命令 | 读数 |
|---|---|---|
| G0 `git apply --check` | 对 applied 状态重建树（scratch git repo，baseline=ca0 重建内容）`git apply --check -v` | **rc=0**，无 offset/fuzz |
| G1 checkpatch | `perl linux/scripts/checkpatch.pl --strict --no-tree --no-signoff -`（stdin，PITFALLS #725） | delta **0E/0W/0C**（25 行）；cover 的 `unified-diff` ERROR = cover 无 diff 段的常规形态（gate 逐枚检查不含 cover，v10 同口径） |
| G2 msg-style | `python3 scripts/msg-style-check.py patches/upstream/elden-dts-v10-delta-20261205/`（目录模式 = cover+patch 全判） | **VERDICT: GREEN，rc=0**。参数 = 系列目录；cover 曾判红（段落 5>3 / 4>3），按判据收紧为 3 段（why-now / base+checks / disclosure）后转绿；patch subject 同步改短（`describe camera PMIC inputs`）避免 header 折行被计为独立段 |
| G3 `dt_binding_check` | — | **诚实 SKIP**：本系列 0 binding 变更（只动 board dts 一个文件，`grep -c '^diff --git'` = 1），无 binding 可查 |
| G4 `dtbs_check` | 7.4-rc3（`aebb72744764`）worktree + ca0 → defconfig → `CHECK_DTBS=1 qcom/sm8750-lenovo-elden.dtb`，再 apply delta 重编 | 基线与 delta 后诊断**逐条相同**（各 2 条既有：`lenovo,elden` 根节点缺 schema〔树里还没有 1/2〕、`willsemi,wl2868c` 缺 schema）⇒ **新增诊断 0**；delta 后 DTB md5 = `50f7cede1d01a45f9c1eb647b4577cc4` = **v10 GATES.md G7 记录值逐字节相同** ⇒ delta 产出 DTB ≡ 完整 v10 2/2 DTB |

构建环境：aarch64-linux-gnu + ccache（`scripts/env-build.sh`），build-slot
`155737-722485-y700-elden_elden-dts-delta` `-j8` take→drop 已闭环；worktree 已 remove。
未上机（DT 属性件，无启动断言）。

## 4. `SEND.sh --dry-run`（已跑，原文在系列 `logs/dry-run-20261205-155936.txt`）

```
== 1) 件数 / 形状（cover + 1 delta）… ✅（2 封；delta 断言：单文件、4 条 vin*-supply 齐、无 vin6）
== 3) cover 必含（ca0eb21c2777 / 65f5541efa94 / for-next / v7.4-rc3 / checkpatch / dtbs_check / LLM 披露）✅
== 4) 无 SENT 件 ✅   == 5) 行宽/纯 ASCII ✅
  To: andersson@kernel.org, konradybcio@kernel.org
  Cc: robh@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org, devicetree@…, linux-arm-msm@…, linux-kernel@…
  Subject: [PATCH 0/1] arm64: dts: qcom: sm8750-lenovo-elden: camera PMIC inputs   Result: OK
  Subject: [PATCH 1/1] arm64: dts: qcom: sm8750-lenovo-elden: describe camera PMIC inputs   Result: OK
  send-email dry-run rc=0
```

收件人沿用 v10 SENT 集（本机 `linux/` 精简 checkout 缺 `get_maintainer.pl`，未重算；同子系统
同维护者，已记系列 README）。

## 5. 发信审批调用（**本轮不执行**）

```sh
bash scripts/send-approval.sh --request --series patches/upstream/elden-dts-v10-delta-20261205/
```

呈报摘要要点（≤6 行）：
1. 补什么：elden 板 DTS 补相机 PMIC 四条 VIN 输入 wiring + 注释改写（delta 10+/3−，单文件）。
2. 为何现在补：1/2 已 applied（`65f5541efa94`）；applied 2/2（`ca0eb21c2777`）是 v7 内容，缺这 4 条。
3. 基线：qcom for-next 现态与 applied 状态逐字节一致（12-05 实测），无 rebase 风险。
4. 门禁：apply rc=0 / checkpatch 0E0W0C / msg-style GREEN / dtbs_check 新增诊断 0（DTB md5 = v10 记录值）。
5. dry-run：2 封 `Result: OK`，收件人 = v10 同集。
6. 发送前流程：用户 `--approve` → send-preflight → `SEND.sh --send`（其 --send 分支现硬编码拒绝）。

## 6. 回滚

撤目录即净：`rm -rf patches/upstream/elden-dts-v10-delta-20261205/`（+ 本报告）。无 git 状态残留（未 commit、无 worktree/slot 残留）。

## 7. 未发声明

**2026-12-05 零外发**：未发送任何邮件/补丁/MR，未跑 `send-approval --request`（调用方式仅备档），
系列目录无 `SENT.md`/`sent/`，`SEND.sh --send` 分支硬编码 exit 99。
