# ATL 上游化备料 · r139（r74/0002 guarded 形态，2026-12-28）— **备料完成 / 零外发**

> 性质：**备料**（零外发）。本轮**未外发**：未 push、未建/改 MR 或 issue、未评论、未发邮件、未动设备。
> 任何发出前须用户二次核对 + `upstream-gate`；且上游 issue **#131**（`RESOURCES_SDK_INT` 是否应取 targetSdkVersion）
> 于 2026-12-20 投出、0 评论（triage 只读快照）⇒ 维护者方向**未证实**，本目录仅备料。

## 文件

| 文件 | 内容 |
|---|---|
| `upstream-master-sdk-guard.patch` | 相对上游 master 树的综合补丁（= `atl/api-impl/patches/atl-r74-20261210/0002-resources-sdk-from-targetSdk.patch`）：`EarlyPackageParser.parseTargetSdkInt()` + `Build.java` guarded `RESOURCES_SDK_INT`（minSdk≥14 才抬）与 `--sdk-int` 分支修复（`resourcesSdkTmp = SDK_INT_tmp`） |
| `delta-vs-r138-unguarded.patch` | 相对 r138 unguarded 0002 的 guard-only 增量（仅 `Build.java`） |
| `RATIONALE.md` | 变更理由 + 前后判据 + 实测读数（`--sdk-int` 探针 4/4、16 枚语料 matrix 指针）+ 边界/未证实 |
| `MR-DESCRIPTION-DRAFT.md` | 英文 MR 标题/描述草稿 + 测试读数 + AI 披露 + 投递前门禁清单（含 TODO Signed-off-by） |

## 实测读数（指针）

- `--sdk-int` 探针 `--check`：**4/4 PASS**（guarded default 14/29、`--sdk-int 20` 20/20、`--sdk-int 9` 9/9；
  r138 基线 `--sdk-int 20` = 20/9 旧撕裂）→ `atl/reports/artifacts/atl-sdk-guard-r139-20261228/sdk-int-check.log`
- 16 枚语料：14/16 实测（multitouch 回 `5-window/ran_ok`；flower/demo/gd 不回归；spic/Moonlight 两枚 APK 输入在
  复跑期间从盘上消失 ⇒ `missing`/未证实）→ `atl/reports/atl-sdk-guard-r139-20261228.md` §3，
  `atl/reports/artifacts/atl-sdk-guard-r139-20261228/matrix-full-16of16.tsv`

## 证据指针

- 取舍 triage：`atl/reports/atl-r74-0002-triage-20261228.md`
- r138 审计/基线：`atl/reports/atl-gap-audit-r138-20261228.md`
- r139 落地报告：`atl/reports/atl-sdk-guard-r139-20261228.md`
- 原型 A/B：`atl/reports/artifacts/atl-r74-0002-triage-20261228/verdicts-ab-prototype.txt`
- 上游 #131 备料/发送记录：`atl/runtime/drafts/atl-resources-sdk-issue-20261220/{DRAFT.md,SENT.md}`
