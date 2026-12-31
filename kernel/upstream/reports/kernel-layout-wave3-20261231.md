# kernel 布局迁移第三批：无运行依赖报告簇（2026-12-31 UTC）

**第三批迁 10 篇一级报告到 5 个 `-next` 主题叶，移除 4 个叶占位，改 5 篇现有文档的 5 个 Markdown 相对链接，新增 5 篇叶 README 与本报告。** 迁移件均无 Markdown 出链，正文与附件相对位置关系保持字节不变；被任务板、脚本或冻结台账引用的报告全部保留原位并登记映射。未改运行任务板、消费者默认规则、脚本、补丁、历史 RUN/签收台账或冻结证据，未上机、构建、联网或发信。

基线与前两批复核提交 `0c5eff7c34d16c039775b4b12b4650ced8d85fb8`；批次图见[第一批盘点](kernel-layout-migration-deps-20261231.md)，第二批见[布局迁移第二批](kernel-layout-wave2-20261231.md)。本报告不重写历史快照中的旧路径。

## 1. 迁移清单（移动路径 → 目标）

| 簇 | 旧路径 | 目标路径（保留 basename） | 叶占位 |
|---|---|---|---|
| B34 传感器取证（5 篇互引簇，同提交） | `kernel/sensors/reports/iio-b34-history-research-20261221.md` | `kernel/daily-next/platform/reports/` | 叶已有件，无 `.gitkeep` |
| 同上 | `kernel/sensors/reports/iio-b34-fix-analysis-20261221.md` | `kernel/daily-next/platform/reports/` | 同上 |
| 同上 | `kernel/sensors/reports/iio-b34-evidence-plan-20261221.md` | `kernel/daily-next/platform/reports/` | 同上 |
| 同上 | `kernel/sensors/reports/iio-b34-device-run-20261221.md` | `kernel/daily-next/platform/reports/` | 同上 |
| 同上 | `kernel/sensors/reports/iio-b34-audit-active-trigger-20261221.md` | `kernel/daily-next/platform/reports/` | 同上 |
| GPU 旧账审计 | `kernel/display/reports/gpu-old-account-audit-20261227.md` | `kernel/daily-next/display-input/reports/` | 移除 `kernel/daily-next/display-input/.gitkeep` |
| M8 mdss 人类复核（2 篇同簇） | `kernel/display/reports/m8-krzysztof-r108-20261215.md` | `kernel/mainline-next/display-input/reports/` | 移除 `kernel/mainline-next/display-input/.gitkeep` |
| 同上 | `kernel/display/reports/m8-krzysztof-r114-20261216.md` | `kernel/mainline-next/display-input/reports/` | 同上 |
| AW88461 v2 分诊 | `kernel/audio/reports/aw88461-v2-sashiko-triage-20261221.md` | `kernel/mainline-next/audio/reports/` | 移除 `kernel/mainline-next/audio/.gitkeep` |
| Iris 暖启 quiesce | `kernel/display/reports/iris-kexec-quiesce-20261227.md` | `kernel/reliability-next/iris-shutdown/reports/` | 移除 `kernel/reliability-next/iris-shutdown/.gitkeep` |

10 篇迁移件均为纯 Markdown 移动件，内部 Markdown 链接数为 0，故迁移后正文不改一字节；对应附件、脚本、补丁全部原位。新增叶 README 仅作旧路径→新路径及未迁项映射：[daily-next/platform](../../daily-next/platform/README.md)、[daily-next/display-input](../../daily-next/display-input/README.md)、[mainline-next/display-input](../../mainline-next/display-input/README.md)、[mainline-next/audio](../../mainline-next/audio/README.md)、[reliability-next/iris-shutdown](../../reliability-next/iris-shutdown/README.md)。

## 2. 入链更新（文档、行、旧 href → 新 href）

| 文档 | 行 | 旧 href | 新 href |
|---|---:|---|---|
| `kernel/README.md` | 20 | `display/reports/iris-kexec-quiesce-20261227.md` | `reliability-next/iris-shutdown/reports/iris-kexec-quiesce-20261227.md` |
| `kernel/display/drafts/iris-shutdown-b2-20261231/README.md` | 109 | `../../reports/iris-kexec-quiesce-20261227.md` | `../../../reliability-next/iris-shutdown/reports/iris-kexec-quiesce-20261227.md` |
| `kernel/upstream/reports/vk216-downstream-review-20261231.md` | 63 | `../../display/reports/iris-kexec-quiesce-20261227.md` | `../../reliability-next/iris-shutdown/reports/iris-kexec-quiesce-20261227.md` |
| `kernel/build/reports/vk214-daily-gap-20261230.md` | 19 | `../../display/reports/gpu-old-account-audit-20261227.md#L56-L63` | `../../daily-next/display-input/reports/gpu-old-account-audit-20261227.md#L56-L63` |
| `kernel/reliability-next/pstore/reports/layout-m2-20261231.md` | 5 | `../../../display/reports/gpu-old-account-audit-20261227.md#L56-L63` | `../../../daily-next/display-input/reports/gpu-old-account-audit-20261227.md#L56-L63` |

其余对迁移件的命中都是正文或代码反引号字面量，不是 Markdown 相对链接，按本轮"只改 Markdown 链接"边界不改正文；任务板与脚本中的旧路径同样不改。冻结的第一批 M1 盘点报告及 TSV 保留旧路径（含指向 `iio-b34-evidence-plan-20261221.md` 的旧链接），属于既定历史快照，不由本轮改写。

## 3. 未迁冻结项（保留原位并登记映射）

- `kernel/display/reports/m8-v8-sashiko-triage-20261218.md`：仍被冻结台账 `kernel/upstream/versions/bot-review-handled.tsv:232` 按相对路径引用，保留原位；M8 补丁、备料与发信原件也不迁。
- `kernel/sensors/reports/route-plan-20261220-hw.md`：仍被未完成任务 `t-20261226-ef6020`、`t-20261226-8c761c` 引用，保留原位。
- `kernel/audio/reports/aw88461-v4-device-test-20261223.md`：仍被 `device/scripts/lib-soft-bootloader.sh:25` 与任务板历史引用，保留原位；AW88461 备料/补丁/脚本不迁。
- 传感器 `hw-route3-exec-20261220.md`、`sensorproxy-sync-boot-policy-20261219.md`、`hexagonrpcd-692-investigation-20261219.md` 及 hexagonrpc PR31 报告簇：被脚本、未完成任务、历史 artifacts 或跨主题文档引用，全部保留原位；B34 簇仅迁自身 5 篇。
- USB H2 C1/A1 簇仍被未完成任务引用、USB v18 簇含代码注释引用；相机、Wi-Fi ath12k、DTS、build、upstream 共享锚点分别受冻结 artifacts、脚本/补丁字面量、任务板或共享发现规则约束，均不纳入本批。

## 4. 验证与逐步回滚

从本分支仓根、同一 Bash 会话顺序执行：

```sh
git diff --check 0c5eff7c34d16c039775b4b12b4650ced8d85fb8 HEAD
python3 -B kernel/upstream/scripts/tests/test-kernel-layout.py
git diff --find-renames=20% --stat 0c5eff7c34d16c039775b4b12b4650ced8d85fb8 HEAD
```

结果为 `git diff --check` 无输出、布局夹具通过（本批提交时为 `4/4 OK`，合入 M4/M4-B 消费者候选用例后为 `9/9 OK`）、10 个报告移动识别为改名且正文无差异；受影响与迁移 Markdown 的本地链接解析无新增断链（5 篇入链文档 + 5 篇新 README 全部可解析；冻结 M1 快照的旧路径不计为活动断链）。

逐步回滚：

1. 单批整撤：`git revert --no-edit <本批提交>`，同时恢复 10 个旧路径、5 处旧 href、4 个 `.gitkeep`，并撤销 5 篇叶 README 与本报告；随后核对 `git diff --name-status 0c5eff7c34 HEAD` 为空。
2. 若只撤一个子簇：先按 §2 把对应入链改回旧 href，再把该簇报告 `git mv` 回 §1 旧目录；若该叶因此变空，恢复对应 `.gitkeep` 并删除空 `reports/` 与叶 README；最后重跑上面的链接检查和夹具。先撤 Iris/GPU 反链，再撤 M8/AW88461/B34，避免中间态断链。
3. 回滚不触碰附件、补丁、任务板记录或冻结台账；若发现叶下有新增运行输入，停止回滚并先确认其归属。
