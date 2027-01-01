# stevia !350 外发放行回读 — 2026-12-31（task t-20261226-f5c106）

- 来源任务：`t-20261226-f5c106`（push 分支 + 改 MR 描述 + pipeline 回读 + 记录 alpine 基线红）。
- 结论（数字）：fork 分支 head `0079e037` == MR 350 sha；MR 描述已更新为
  `drafts/stevia-350-four-orientation-20261228/final-mr-350-description-20261229.md`（1193 字节，
  与线上逐字一致；标题仍 `Draft: osk-widget: Add split (two thumb) layouts`，Draft 态未动）；
  pipeline `1173789` 总体 **success**，10 job 中 2 个 `allow_failure=true` 失败。

## 1 外发状态（只读回读，本轮未再写 GitLab）

- 远端 `refs/heads/osk-split-layouts` = `0079e0375fa38e5cdf8f2ae330293088093a61d9` =
  本地 `/tmp/stevia-rework-2626 mr350-rework` HEAD（提交 `a8336ec` + `0079e037`，基于 main `581b3e9`）。
  较早的 rework 报告 §8 里的 `d9e43aa6`/`1e2295d` 已被 2026-12-27 后续整改与推送取代。
- MR 350：`state=opened`、`draft=true`、`merge_status=can_be_merged`、`has_conflicts=false`、
  `updated_at=2026-12-29T07:50:17Z`；`description` 与 12-29 定稿文件逐字一致（长度 1193）。
- 未发设计回帖（`REPLY-design-20261226.md` 仍未外发）；5 条 guidog 线程未 resolve（沿用前报）。

## 2 pipeline 回读（fork 项目 `xuqianhui1001/stevia`，pipeline 1173789）

- URL：https://gitlab.gnome.org/xuqianhui1001/stevia/-/pipelines/1173789
  （sha `0079e037`，created 2026-12-27T07:16:48Z，status **success**）。
- 成功且必过：`sanity`、`check-po`、`check-meson`、`test-layouts`、`doc`、
  `build:native-debian-forky`、`test:native-debian-forky`、`asan-test-native-debian-forky`。
- 失败（均 `allow_failure=true`，故 pipeline 仍 success）：
  - `build:native-alpinelinux-edge`（job 7592566）— **alpine 基线红**：`apk add` 依赖解析失败，
    `python3-3.15.3-r0 breaks ibus-1.5.35-r0[python3~3.14]`（与 r107/r111 的
    `so:libxml2.so.2` 断链不同，同为 alpine:edge 滚动基线/基础设施问题，非本 MR 改动引入）；
    trace 存 `phosh/stevia/reports/artifacts/stevia-350-release-pipeline-20261231/job-alpine-trace.log`。
  - `format-check`（job 7592573）— 仅 main 既有 `src/pos-osk-widget.c` `parse_rows` 签名折行
    （`@@ -613,7 +613,8 @@`），本 MR 未改该行；trace 存同目录 `job-format-trace.log`。

## 3 状态词

- 已外发：分支 push、MR 描述更新（由后续会话完成，本轮回读确认）。
- 未解：alpine 基线红（`python3`/`ibus` 包冲突）、`format-check` 的 main 既有行、5 条 guidog 线程 resolve。
- 未外发：设计回帖、线程 resolve。
