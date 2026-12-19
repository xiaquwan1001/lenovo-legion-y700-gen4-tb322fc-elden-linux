# 2026-12-19 旧轮次计划归档（14 件）

> 证据层 · 只增不改。权威登记条目在 `../../PITFALLS/sessions/15-过时废弃功能缺陷登记.md` §15.1。
> 判据来源：`reports/agent-degradation-audit-20261219.md` §2 D10（`.pi/plans/` 旧计划与现行决策并列、无状态字段 ⇒
> 「>30 天且非 lane 的旧计划移 archive」）。本轮只收**同时满足**下列三条的件，其余全部留在原位：

1. 单层日期前缀计划 md，日期 ≤ 2026-11-20（距 2026-12-19 ≥ 29 天，全是已闭环轮次：Q28/Q24 已结、M1 已裁、UEFI 已转非主线、文档整理轮已收口）；
2. 全仓活跃面零引用（`git grep -F <文件名>` 排除 `archive/`、`reports/`、`HISTORY/`、`*/sessions/`、`.pi/sessions`、`.pi/plans` 后为 0）；
3. 不是常设 lane 目录、不是被 `TASKS/`/`RESOURCES/`/`scripts/`/`versions/` 引用的计划（见下「未动」）。

逐件字节/行数/sha256 = `MANIFEST.tsv`；复原 = `mv archive/2026-12-19-retired-plans/<名> .pi/plans/`（README 的「已归档」节同批更新）。

## 同批复核后「未动」的旧计划（有活引用，必须留）

- `2026-10-06-用户态查漏补缺.md`（`TASKS/G1.md`）、`2026-10-07-造轮子审计.md`（`RESOURCES/README.md` + `scripts/doctor/06-hygiene.sh` + `scripts/lib-device-lock.sh`）、
  `2026-10-10-M1-资产树清单.md`（`TASKS/UPSTREAM.md`）、`2026-10-12-下一步测试任务-Q28-Q24.md`（`versions/vk-registry.tsv`）、
  `2026-10-15_081500-内存盘构建区规划.md`（`RESOURCES/README.md` + `scripts/rambuild.sh` + `scripts/README.md`）、
  `2026-11-03-项目整理.md` / `2026-11-09-整理候选清单.md`（`RESOURCES/README.md`）、`2026-11-05-项目整理第二轮.md`（`versions/trim3-20261205.tsv`）、
  `2026-11-06-项目整理第四轮.md`（`versions/trim2-20261205.tsv`）、`2026-11-15-uefi-grub-initrd-next.md`（`.pi/reports/cleanup-20261119.md`）、
  `2026-11-25-{device-power-management,gesture-visual-feedback,keyboard-settings-gui,phosh-edge-swipe-back}.md`（`TASKS/dim/D11,D13,D18` 与 `packaging/elden-userland/files/**`）、
  `2026-11-26-TASKS拆分.md`（`TASKS/README.md` + `scripts/doctor/30-tasks-routing.py`）、
  `2026-11-30-T79-上游风格与设备自动化.md`（`TASKS/next/T80.md`）、`2026-11-30-userland-ui-credentials.md`（`TASKS/next/T74.md`、`T76.md`）。
- 零引用但未到 30 天判据的仍留 `.pi/plans/`：`2026-11-25-派发-调查四项.md`（以及 2026-11-26 后的全部近期轮次单）。
