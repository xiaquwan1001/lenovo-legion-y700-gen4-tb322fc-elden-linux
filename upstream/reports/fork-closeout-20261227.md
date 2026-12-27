# fork/收尾待办核对与任务板收束（2026-12-27）

- 工作树：`/home/xuqianhui/y700-elden-wt/fork-closeout-20261227b`（分支 `fork-closeout-20261227b`，基于 `outbound-20261227` `f6405553a4`）。
- 边界：只读核对远端 fork/PR/MR 与定时投递基础设施；未改投递日期、未删除任何远端分支、未改主工作区文件；本地记录仅提交到本分支。
- 凭据：`~/.config/pi-auto/tokens.env`（未打印）；GitLab 查询走 `--noproxy '*'`；本轮（08:10 UTC 前）GitHub/Codeberg API 复读遇 TLS EOF，当时 PR 现态沿用 12-27 07:33 UTC 回读报告，fork 分支 head 仍成功列出并核对一致；**通网后已于 2026-12-27T08:57–09:05 UTC 由 `verify-20261227c` 只读重新读回（见 §6），替代“不可达/沿用上轮”的过期表述**。

## 0. 数字结论

- **任务板 13 条全部核对**：6 条已完成外发执行类标 `done --gate pass`（附报告证据路径）；7 条保留 `todo` 并追加现状 note（4 条仍有未解原则项；3 条邮件排期待投递）。6 条 `done` 为 audioreach/hexagonrpc/issue33/phosh/phoc/wayland。
- **fork 分支 head 与 MR/PR 一致**：已核对的 16/16 条在飞 MR/PR 源分支（GNOME 栈 5、wayland 1、ATL 6、droid-juicer 1、GitHub 3）全部与 MR/PR head 逐位一致；另 ATL !368/!369 两条既有 open MR 分支 head 亦一致；未发现需要立即清理的冲突分支。
- **邮件定时投递正常**：`mail-schedule.timer` active/waiting（下次触发 2026-12-28 09:08:10 CST）；`send-schedule.tsv` 三条日期 dry-run 全部命中（12-28 一条、12-29 两条、12-30 一条）；4 项 `approval --status` 均 `approved` 且指纹与当前内容一致；未改计划日期。

## 1. taskboard 核对与变更清单

分类口径：外发动作已执行并有 API 回读证据的标完成；仍有未解原则项或未到投递日的不标完成，保留 `todo` 并 note。

| task id | 原状态 | 新状态 | 处理/摘要 |
|---|---|---|---|
| `t-20261226-07e863` | new | **done** (gate pass) | audioreach PR #99 外发执行：push `8237a665` + 正文 + note `8114595419`；DCO success；Builds `action_required` 未证实；重启持久化未部署。证据 `kernel/audio/reports/audioreach-99-outbound-20261227.md` |
| `t-20261226-cf2e61` | new | **done** (gate pass) | hexagonrpc PR #31：push `fa08e49b` + 正文 + note `8114618091` + resolve；Build+test `action_required` 未证实；本轮未重新上机。证据 `kernel/sensors/reports/hexagonrpc-outbound-20261227.md` |
| `t-20261226-0ea085` | new | **done** (gate pass) | issue #33 用户裁定单独 PR：PR #35 `listener-bounds` `54ff2713`（Fixes #33）；CI `action_required` 未证实；未上机。证据同上 |
| `t-20261226-3b066b` | new | **done** (gate pass) | phosh !2018：push `8218a967` + PUT 描述；pipeline `1173788` manual（draft）；物理加速度计 HIL 未证实。证据 `phosh/reports/outbound-20261227.md` |
| `t-20261226-cd9e9b` | new | **done** (gate pass) | phoc !838：push `a3178084` + 描述 + 回复两线程；pipeline `1173790` success；0002b/`rework-838-behavior` `6883eff` 仅本地备料，未推送/未开 MR（未解后续）。证据同上 |
| `t-20261226-f2b041` | new | **done** (gate pass) | wayland-protocols !561 Draft MR `71f7797d` + issue #343 note `3879020`；`can_be_merged`。证据同上 |
| `t-20261226-286e85` | new | todo + note | pms !418 外发与构建已回读（`8375d8d1`，本地 389/389）；**未解**：Option B 未构建/未上机、guidog 三问未复；pipeline `1173796` 已由 verify-c 通网后复核为 `success`（原记录“终态未证实”已更正） |
| `t-20261226-f5c106` | new | todo + note | stevia !350 外发已回读（`0079e037`，pipeline success）；**未解**：alpine `so:libxml2` 断链基线红未解；本轮未上机 |
| `t-20261226-61f58f` | new | todo + note | GTK !10837 / #8610 外发已回读（`f9e07ddc` + note `2977080`）；**未解**：删附件权限 403 未解、本轮未上机；pipeline `1173787` 已由 verify-c 通网后复核为 `failed`（`gnomeos-x86_64` 真实失败、`macos-arm64` infra；原记录“running 终态未证实”已更正） |
| `t-20261226-a4f30e` | new | todo + note | ATL 外发已回读（`atl/open-mrs-rework-20261226/SENT-20261227.md`：push 5/5、描述 3/3、回帖 3/3、resolve 3/3，CI 6/6 success）；**未解**：!383 转 ready 决策未做（保持 Draft）、commit message 待作者改、!374 拆两 MR/补 SOB 未裁、!368/!369 未动 |
| `t-20261226-1f71d7` | new | todo + note | elden-dts-v14 定档 2026-12-28，timer 已就绪，dry-run 命中，approval approved；尚未到点未投递 |
| `t-20261226-a660d9` | new | todo + note | 2026-12-29 两条（elden-dts-boot + reply-konrad），dry-run 命中，approval approved；尚未到点未投递 |
| `t-20261226-aa600b` | new | todo + note | pstore ram-initrd v2 定档 2026-12-30，dry-run 命中，approval approved；尚未到点未投递 |

说明：`new` 状态不能直接 note（taskboard 只允许持租约任务写 note），故保留类任务先 `promote`→`claim`→`note`→`release` 落为 `todo`；未拆分新子任务（未解项已写入各任务 note，等待用户/维护者决策）。

## 2. fork 分支 head 与上游 MR/PR 对照

### 2.1 GNOME / Phosh 栈（gitlab.gnome.org，fork 项目 id 见备注）

| 项 | 上游 MR head | 分支 | fork head | 一致 | MR 现态（API 回读） |
|---|---|---|---|---|---|
| phosh !2018 | `8218a967` | `rotation-suggestion` | `8218a967` | ✅ | open / draft=true / 无冲突 |
| phoc !838 | `a3178084` | `layout-transaction-per-output` | `a3178084` | ✅ | open / draft=true / 无冲突 |
| pms !418 | `8375d8d1` | `applications-panel-26` | `8375d8d1` | ✅ | open / draft=true / `draft_status` |
| stevia !350 | `0079e037` | `osk-split-layouts` | `0079e037` | ✅ | open / draft=true / 无冲突 |
| GTK !10837 | `f9e07ddc` | `fix-entrycompletion-popup-oscillation` | `f9e07ddc` | ✅ | open / draft=false / 无冲突 |

### 2.2 wayland-protocols / ATL / droid-juicer（GitLab）

| 项 | 上游 MR head | 分支（fork 项目） | fork head | 一致 | MR 现态 |
|---|---|---|---|---|---|
| wayland-protocols !561 | `71f7797d` | `draft-xx-navigation-intent-minimal`（29645） | `71f7797d` | ✅ | open / draft=true / `draft_status` |
| ATL !373 | `c123b762` | `fix/queueinput-offset-size`（89936235） | `c123b762` | ✅ | open / draft=false / mergeable |
| ATL !374 | `e82ae545` | `fix/compose-missing-stubs` | `e82ae545` | ✅ | open / draft=false / mergeable |
| ATL !375 | `ecb8a626` | `fix/openxr-null-guards` | `ecb8a626` | ✅ | open / draft=false / mergeable |
| ATL !376 | `db7bf794` | `fix/fragment-activity-created` | `db7bf794` | ✅ | open / draft=false / `unchecked` |
| ATL !379 | `e2301ce3` | `feat/webview-js-dialogs` | `e2301ce3` | ✅ | open / draft=true / `draft_status` |
| ATL !383 | `faa53196` | `feat/alertdialog-builder-setondismiss` | `faa53196` | ✅ | open / draft=true / `unchecked`（转 ready 未做） |
| droid-juicer !46 | `03966c9f` | `configs/lenovo-elden`（89267356） | `03966c9f` | ✅ | open / `unchecked`（pipeline 12-27 已 success） |

ATL 既有未动 MR 分支亦核对：`libandroid-input-accessors` `a8abcf5d`（!368 open）、`libandroid-vk-null-handles` `e1de0b74`（!369 open）。

### 2.3 GitHub fork

| 项 | 报告回读 PR head | 分支 | fork head | 一致 |
|---|---|---|---|---|
| audioreach-topology PR #99 | `8237a665` | `sm8750-lenovo-y700-gen4` | `8237a665` | ✅（verify-c 通网后复核：PR head 与 fork head 均 `8237a665c7ae`；fork 仅 `main`+该分支） |
| hexagonrpc PR #31 | `fa08e49b` | `writable-overlay` | `fa08e49b` | ✅（verify-c 通网后复核：PR head 与 fork head 均 `fa08e49ba3df`） |
| hexagonrpc PR #35 | `54ff2713` | `listener-bounds` | `54ff2713` | ✅（verify-c 通网后复核：PR head 与 fork head 均 `54ff271303ee`） |

### 2.4 遗留临时/实验分支（只读列出，未删除）

| 仓库 | 分支 | 状态/关联 | 建议 |
|---|---|---|---|
| phosh fork | `app-grid-button-mobile-friendly` `bc6975ae` | MR !2013 closed | 可删（仅建议） |
| phosh fork | `monitor-power-mode-unavailable` `c7db9f16` | MR !2005 merged | 可删（仅建议） |
| phosh fork | `gtk4-1563-rebase` `0236bc66` | 未查到对应 MR | 人工确认后可删（仅建议） |
| phoc fork | `fix-im-keyboard-grab-null-deref` `34bced58` | MR !820 merged | 可删（仅建议） |
| phoc fork | `osk-activate-on-tap` `e83264b3` | MR !830 closed | 可删（仅建议） |
| stevia fork | `keypad-backspace-delete-surrounding` `32d3f319` | MR !344 closed | 可删（仅建议） |
| ATL fork | `fix/clipboard-read-path` `622c951c` | MR !377 closed | 可删（仅建议） |
| wayland fork | `history/color-management`、`wip/text-input-next`、`wip/xdg-shell-unstable-v6` | 无我方 MR | 疑似上游/历史分支，未动 |
| ATL fork | `Mis012/*`、`aosp_scrollview`、`keyboard`、`osmand_fixes_and_regression_fixes`、`travmurav/*`、`master` | 非本次创建/上游贡献者分支 | 未动 |
| hexagonrpc fork | `rdacayan/*`、`main` | 非本次创建/上游分支 | 未动 |

保留（仍有 open MR）：phosh `rotation-suggestion`、phoc `layout-transaction-per-output` + `wip/edge-swipe-back`（!829 Draft）、stevia `osk-split-layouts`、pms `applications-panel-26`、GTK `fix-entrycompletion-popup-oscillation`、wayland `draft-xx-navigation-intent-minimal`、ATL 8 条 MR 分支、droid-juicer `configs/lenovo-elden`、GitHub audioreach `sm8750-lenovo-y700-gen4`、hexagonrpc `writable-overlay`/`listener-bounds`；各 fork 的 `main`/`master`/发布分支保留。

## 3. 邮件定时投递基础设施核对（未改日期）

- **timer/service**：`systemctl --user status mail-schedule.timer` = `active (waiting)`，自 2026-12-27 15:13:04 CST 生效，下次触发 `Mon 2026-12-28 09:08:10 CST`；已安装 timer/service 与仓内 `kernel/upstream/systemd-user/mail-schedule.{timer,service}` 经 `diff` 一致（service 仅 `@REPO@` 展开为 `/home/xuqianhui/y700-elden`）。
- **dry-run 命中（`MAIL_SCHEDULE_DATE=<day> bash kernel/upstream/scripts/mail-schedule-run.sh --dry-run`）**：
  - `2026-12-28`：`DRY series elden-dts-v14-20261221`（base `ca0eb21c2777`）
  - `2026-12-29`：`DRY series elden-dts-boot-20261216` + `DRY reply reply-konrad-elden-dts`
  - `2026-12-30`：`DRY series pstore-ram-initrd-overlap-v2-20261226`（base `8e6c3adc3a61`）
  - 三次 rc=0，均无 SKIP（send-log.tsv 当日尚无记录）。
- **台账**：`send-schedule.tsv` 4 条排期与 `send-approvals.tsv` 4 条 approved 行匹配；`approval --status` 四项均 `status: approved` 且 `current == fingerprint`（elden-dts-v14 `6a809508…`、elden-dts-boot `41def582…`、reply-konrad `f30c29a9…`、pstore-v2 `62c37ac3…`）。`send-log-overrides.tsv` 已记录 12-27 顺延改道（pstore→12-30、elden-dts-v14→12-28、elden-dts-boot→12-29）。
- **路径存在性注记**：reply 投递目录 `device/out/mail-20261216/reply-konrad-elden-dts/{SEND-REPLY.sh,reply.txt}` 位于主工作区 `/home/xuqianhui/y700-elden`（`device/out` 不入库）；service 的 `WorkingDirectory` 即该路径，不在本 worktree 下。

## 4. 遗留未解项

1. pms !418：Option B 未构建/未上机；guidog 三问未复；pipeline `1173796` 已由 verify-c 通网后复核为 `success`（原“终态未证实”已更正）。
2. stevia !350：alpine `so:libxml2` 断链基线红未解。
3. GTK !10837 / #8610：issue 附件删除权限 403 未解；pipeline `1173787` 已由 verify-c 通网后复核为 `failed`（未重跑；`gnomeos-x86_64` 真实失败、`macos-arm64` infra；原“终态未证实”已更正）。
4. ATL：!383 转 ready 决策未做（保持 Draft）；commit message 待作者逐字修改；!374 是否拆两 MR/补 Signed-off-by 未裁。
5. phoc 0002b/`rework-838-behavior` 仅本地备料，未推送/未开 MR（待 !838 合入后处理）。
6. phosh !2018 物理加速度计路径 HIL 未证实；phosh/phoc/pms/stevia/GTK/ATL 本轮未重新上机。
7. 三条定时邮件尚未到投递日，SENT 回填未完成；12-28 09:08 CST 后需复核投递结果与 send-log。
8. 本轮（08:10 UTC 前）GitHub/Codeberg API 复读遇 TLS EOF 的阻塞已在通网后解除：verify-20261227c 于 08:57–09:05 UTC 只读重新读回 PR #99/#31/#35 与 libssc #143（现态见 §6）；不再沿用上轮结果。

## 5. 本轮验证命令（摘要）

- `taskboard show` ×13；`taskboard done --force --gate pass` ×6；保留类 `promote→claim→note→release` ×7。
- GitLab API：上游 MR 回读 ×14；fork 分支列表/检索 ×11（含 ATL 分支-MR 映射查询）。
- GitHub API：fork 分支列表（audioreach/hexagonrpc）成功；PR/issue 端点本轮 TLS EOF 失败（3+ 次重试）；通网后 verify-c 补读全部成功（§6）。
- `systemctl --user status mail-schedule.timer`；`systemctl --user list-timers --all`；timer/service `diff`。
- `MAIL_SCHEDULE_DATE=2026-12-28/29/30 mail-schedule-run.sh --dry-run` ×3。
- `send/approval.sh --status` ×4。

## 6. 通网后复核 postscript（verify-20261227c，2026-12-27T08:57–09:05 UTC，只读直连无代理）

- 网络：`env -u https_proxy ... curl --noproxy '*' https://api.github.com/rate_limit` = 200，`https://codeberg.org/api/v1/version` = 200；本轮全部 API 直连（Python urllib `ProxyHandler({})`），token 从 `~/.config/pi-auto/tokens.env` 读取未打印；未改任何远端。
- 证据目录：`kernel/upstream/reports/artifacts/outbound-verify3-20261227/`（`github-api-readback.txt`、`codeberg-api-readback.txt`、`gitlab-mr-readback.tsv`、`raw/`）；GTK 重核 `phosh/reports/artifacts/gtk-10837-verify3-20261227/`。
- 结论（数字）：GitHub 3/3 目标与 issue #33 全部读回且与本地草稿一致；Codeberg PR #143 读回一致；fork 分支 head 3/3 与 PR head 一致（audioreach fork 仅 `main`+`sm8750-lenovo-y700-gen4`，hexagonrpc fork 仅 `listener-bounds`/`writable-overlay`/`main` 与既有 `rdacayan/*` 4 条，无新增未关联临时分支）；GraphQL review threads 无新增（PR#31 旧线程仍 `isResolved=true`）；GitHub Actions `Builds`/`Build+test` 三枚仍 `action_required`、`DCO` 均 `success`；GNOME/fdo/GitLab.com 全量回读无新评论、无新 CI 变化；GTK pipeline `1173787` **未重跑**。

| 目标 | 本轮 API 回读 | 一致性/备注 |
|---|---|---|
| linux-msm/audioreach-topology PR #99 | `open / draft=false / mergeable=true / mergeable_state=blocked / rebaseable=true`，head `8237a665c7ae`，1 commit / 2 files +74/-0，base `592149f1`，updated `07:13:00Z`；body 2385 B 与 `kernel/audio/drafts/audioreach-topology-99-rework-20261226/PR-BODY.md` 逐字节一致；comments=1（我方 `8114595419` 07:13Z）、reviews/threads=0、`reviewDecision=REVIEW_REQUIRED`；check-runs 仅 `DCO=success`；run `52073531338 Builds=action_required` | 一致；无新评论/CI 变化；fork 分支 `sm8750-lenovo-y700-gen4=8237a665` |
| linux-msm/hexagonrpc PR #31 | `open / draft=false / mergeable=true / mergeable_state=unstable / rebaseable=true`，head `fa08e49ba3df`，7 commits / 18 files +4453/-177，base `3702396f`，updated `07:14:21Z`；body 2900 B 与 `kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-rework-20261226/PR-BODY.md` 一致；comments=8（最新我方 `8114618091` 07:14Z）、reviews=2 / review-comments=2（11-28/29 旧）；GraphQL threads=1（`PRRT_kwDOMoib2869GJZm`，`isResolved=true/outdated=true`），无新线程/新 review；check-runs 仅 `DCO=success`；run `52073675333 Build+test=action_required` | 一致；无新评论/评审/CI 变化；fork `writable-overlay=fa08e49b` |
| linux-msm/hexagonrpc PR #35 | `open / draft=false / mergeable=true / mergeable_state=unstable / rebaseable=true`，head `54ff271303ee`，2 commits / 3 files +377/-4，base `3702396f`，created=updated `07:15:18Z`；body 2597 B 与 `/tmp/i33/PR-BODY.md` 逐字节一致（含 `Fixes #33`）；comments/reviews/threads=0；check-runs 仅 `DCO=success`；run `52073801425 Build+test=action_required` | 一致；无新评论/CI 变化；fork `listener-bounds=54ff2713` |
| linux-msm/hexagonrpc issue #33 | `open`，comments=0，updated `12-24T10:03:17Z`；timeline 仅两条 cross-referenced（PR #31 07:14:13Z、PR #35 07:15:19Z） | 一致；仍由 PR #35 `Fixes #33` 关联 |
| Codeberg `DylanVanAssche/libssc` PR #143 | `open / merged=false / mergeable=true`，title `sensor: fail pending task on SSC firmware error event (message 130)`，head `fix-message-130@3b90734d`，base `main@61d3f467`，updated `2026-12-27T08:09:43+01:00`（=07:09:43Z），9 files +207/-2；正文 1118 B 与 `sensors-userspace/drafts/libssc-upstream-20261224/pr-141-description.md` 去首行标题后逐字节一致（含 `Assisted-by`）；2 commits 均带 SOB；PR comments=0 / reviews=0；上游 `main=61d3f467` 与 fork `fix-message-130=3b90734d` 一致 | 一致；无新维护者回复；issue #141 评论仍为 4 条（最新我方 `30815915`） |
| GNOME/fdo/GitLab.com 全量（17 个 MR + 4 issue） | 逐项见 `gitlab-mr-readback.tsv` / `gitlab-issues-readback.txt`：phosh !2018 `pipeline 1173788/manual`；phoc !838 `1173790/success`；pms !418 `1173796/success`（`has_conflicts=false`，`detailed=draft_status`；`merge_status=cannot_be_merged_recheck` 为异步重算状态，base=`0407faf3`=main 现头）；stevia !350 `1173789/success`；GTK !10837 `1173787/failed`；wayland !561 `1831419/success`、#343 notes 最新仍为我方 `3879020`；droid-juicer !46 `3251683830/success`、`merge_status=unchecked`；iio #442 notes=0、!415 仍 2 未解决线程+`failed`；ATL 8 条 MR 仍 opened 且 pipeline success；phoc !829 无变化（6 未解决线程） | 各 MR 最新非系统 note 仍为我方或 12-24 之前记录，无新维护者回复；无新 CI 变化 |

### GTK pipeline 1173787 重核（是否被重跑）

- **未重跑**：`GET /projects/41979/pipelines/1173787` 仍 `failed`，`updated_at=2026-12-27T07:33:28.709Z`、`finished_at=07:33:28.702Z` 未变；28 个 job id/状态逐项与 verify-20261227b `pipeline-1173787-jobs.tsv` 相同，无 `retried` job；失败仍为 `7592520 gnomeos-x86_64`（真实失败）与 `7592527 macos-arm64`（infra 406）。
- 更正 verify-20261227b 叙述计数：实际 job 状态 = success 15 / manual 10 / failed 2 / skipped 1（合计 28）；此前文字“success 18、manual 6”为误计，证据 tsv 与本次重核一致。证据：`phosh/reports/artifacts/gtk-10837-verify3-20261227/pipeline-1173787-jobs-recheck.tsv`、`pipeline-1173787-recheck.txt`。
- 状态词：GTK CI 仍 **未证实** 绿（失败分类经回读确认）；删附件权限 403 仍 **未解**；pms Option B/guidog 三问仍 **未解**；所有设备/HIL 验证本轮 **未上机**、**未部署**。
