# 在飞 MR/PR 复核（2026-12-27，三个只读子代理）

网络恢复后只读 API 复核（无 push/注释/文件改动）；凭据取自 `~/.config/pi-auto/tokens.env`，未打印。
覆盖：ATL 8 open MR、GNOME/Phosh 栈 5 MR + wayland-protocols #343、kernel/sensor 侧 5 项。

## 0. 数字结论

- **已 rebase 到上游最新**：ATL 8/8（`diff_refs.base_sha == master 2db81583`，behind 0，无冲突）；本仓 rework 分支仅 GTK `!10837` 的本地 commit `f9e07ddc` 在现 main `9fae511e77`（0 drift）。
- **未 rebase / 落后上游**：phosh !2018 behind 70（本地 rework 落后 6，po-only 无重叠）；phoc !838 behind 4（本地 base 与 main 一致）；pms !418 behind 39（本地落后 3，po-only）；stevia !350 behind 5（本地落后 2，且新 main 改 `tests/test-osk-widget.c`，rebase 可能冲突）；GTK 上游 MR behind 61；audioreach #99 behind 41 且 `dirty/non-rebaseable`。
- **本地 12-26 rework 全部未 push**（ATL 8 个 live head 仍是 12-19/12-22 提交；GNOME 5 项 live head 仍是旧件；audioreach/hexagonrpc 本地 clean rework 未推）。
- **提交主题干净度**：ATL 8 个均为独立主题但 !379/!383 commit message 12–14 行、宽 75；phosh !2018 6 个迭代 commit 含被取代项；phoc !838 第 2 个 commit 正是 guidog 要求拆出的行为改动；stevia !350 含已承诺删的 NULL-symbol 修复 + refactor；pms !418/GTK !10837 单 commit 干净。
- **实机/测试结果已在上游描述/评论中**：phosh !2018（旧 head 的 P0/P1 设备结果）、pms !418（设备 toggle/reset）；**缺失**：phoc !838、stevia !350、GTK !10837、audioreach #99、hexagonrpc #31（评论声称已测但 head 还是旧代码）、ATL 8（!383 真机弹窗路径 PASS 未进 MR）；libssc #143 按维护者要求未带 AI 披露但正文缺 `Assisted-by`（本地草稿有）。
- **dedup 404 根因**：不是接口故障，而是 `~/.pi/agent/bin/upstream-gate` 与 `cpg` 符号链接指向已不存在的 `agent-utility/pi-related/...`（本机工具链断链）；GitLab 搜索 API 直连 200 可用（已用直连 API 产出各主题三同义词查重事实，无重复；pms 有已关 !78 可引）。

## 1. ATL 8 open MR（project android_translation_layer）

- 上游 master head `2db81583`；8/8 MR `base_sha == master`，behind 0、无冲突；ahead 1/1/1/1/1/1/2/2；pipeline 全 success。
- `!373` 尚有 2 discussion / 3 notes 未 resolve；`!375` 有 1 条未 resolve（Mis012 2026-12-18「commit messages must be fully human-written」）；`!379`、`!383` 仍 Draft；`!383` live diff 仍含 `System.out.println`（AlertDialog.java:155），且 12-26 arm64 弹窗路径 PASS 未进任何 description/note；`!374` message 9 行/2 段、描述缺 Signed-off-by。
- 本地 12-26 整改未 push；外发门任务 `t-20261226-a4f30e` 仍待放行。

## 2. GNOME / Phosh 栈

| 项 | 上游状态 | 本地 rework vs 上游 | 阻断/动作 |
|---|---|---|---|
| phosh !2018 | opened draft=false，head `7da0e3d7`，behind 70 | 本地 `b92b97a5` 落后 6（po-only）；设备 7/7 PASS + 夹具 F0-F8 PASS | 需 rebase、PUT Draft/描述（带设备行）、补 dedup、push 放行；物理加速度计标注未上机 |
| phoc !838 | Draft，head `9311df36`，behind 4 | 本地纯 0001 `a3178084` / 0002b `6883eff2` 未 push | guidog 两问未答：必须去掉 0002b 行为改动（拆后续 MR）与缩进 churn；描述补设备证据；多输出/热插拔未上机 |
| pms !418 | Draft，head `5915b106`，behind 39；`cannot_be_merged_recheck` | 本地 `4e27a1b2` 落后 3（po-only），修设备发现 toast CRITICAL，未 push | rebase+push 刷新 merge_status、描述更新、回维护者 |
| stevia !350 | Draft，head `d9e43aa6`，behind 5；5 条未 resolve | 本地 2-commit rewrite 未 push；新 main 改 `tests/test-osk-widget.c` 可能冲突 | 先 design reply，rebase 验冲突，再 force-push+新描述；alpine CI 红未解 |
| GTK !10837 + #8610 | !10837 head `640a0634`，behind 61，17 天 0 review | 本地 `f9e07ddc` 在现 main `9fae511e77`（0 drift，diff 同上游） | 3 项 CONTRIBUTING 违规（无 AI 披露、issue 附件、See: 语法）drafts 未发；运行读数仍未证实 |
| wayland-protocols #343 | issue open，agx 自 12-09 静默；无 Draft MR | 备料 `phosh/ux/nav-343/patches/wayland-343-minimal-mr-20261220/` | 等用户批准发 Draft MR + 描述修正 |

## 3. kernel / sensor 侧

- **audioreach-topology PR #99**：open 但 `mergeable_state=dirty`、`rebaseable=false`、behind 41、0 review/CI；本地 `rework-99-y700 @ 8237a66`（2 files +74/−0，clean on `592149f`）未 push；设备读数在本地报告未进 PR；boot 镜像 initramfs 持久加载路径仍未上机。
- **hexagonrpc PR #31**：上游 head 仍 `7eeb885`（base=current main `3702396`），而 12-24 评论称 rework+设备测试——代码与评论矛盾；本地 clean 5-commit `0caaeaa` 未 push，第 5 个 commit 混两个子主题；1 条 review thread 未 resolve；issue #33 open/0 comments 未修。
- **libssc PR #143**：open/mergeable，base == main `61d3f467`，2 个带 SOB commit；但 **PR 标题是分支名 `fix-message-130`**，正文缺本地草稿的 `Assisted-by`（维护者要求 human-only/不接受 LLM projects，需用户裁定披露口径）。
- **droid-juicer !46**：mergeable，2 个干净 commit，pipeline success；仍含 P1 错误 `destination="qcom/sm8750"`（`gen80000_{gmu,sqe,aqe}` 应为 `qcom`）；设备无 droid-juicer 可执行面，未上机。
- **iio-sensor-proxy**：issue #437/#441 open；MR !415 `discussions_not_resolved` + pipeline failed；25s claim-release 超时 issue 因外发门未开从未提交。

## 4. 工具链阻断（跨项）

- `~/.pi/agent/bin/upstream-gate` 与 `~/.pi/agent/bin/cpg` 均为悬空软链（目标 `~/agent-utility/pi-related/...` 不存在）⇒ 本机无法跑 `upstream-gate`/send-gate 的 G10 与 dedup 门；需恢复工具或更新路径后再跑外发前门禁（receipt TTL 4h，所有旧 receipt 已过期）。

## 5. 子代理原始产物

- ATL：`~/.pi/agent/sessions/--home-xuqianhui-y700-elden--/subagent-artifacts/outputs/c3d8f914-b451-4d28-a369-1adac8773853/task-1.md`
- GNOME/Phosh：同上 `task-2.md`
- kernel/sensor：同上 `task-3.md`
