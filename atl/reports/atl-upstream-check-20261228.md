# ATL 上游只读现查（2026-12-28 19:39–19:42 +08:00）：#131 仍 opened/0 评论 · master 未前进 · 建议继续等

> 任务：taskboard `t-20261228-511ece`（重派；来源 `atl/api-impl/drafts/atl-upstream-20261228-r139-sdk-guard/README.md`）。
> 纪律：**纯只读、零外发、零设备、零主仓 commit/push**；未 push / 未建改 MR / 未评论 / 未发邮件 / 未动设备；
> 未改任何指纹/前缀/历史证据；仅刷新 `MR-DESCRIPTION-DRAFT.md` 的 base pin/TODO/建议并新增本报告与证据快照。
> 网络：出口可达 `gitlab.com`（API/GraphQL/git ls-remote 均 200/rc=0），本轮未遇 429/超时。

## 0. 数字结论（先说结论）

| 项 | 读数（现查时间 +08:00） | 证据 |
|---|---|---|
| ATL 上游 issue **#131** | **opened / 0 评论**：`state=opened`、`user_notes_count=0`、`updated_at=2026-12-20T10:50:08.124Z`（= created_at，无新动态）；GraphQL `discussions.nodes=[]`、`participants=[xiaquwan1001]`、`linkedItems=[]`、`merge_requests_count=0`、`assignees=[]`、labels 空 | `issue-131.json`、`graphql-131.json`、`graphql-131-linked.json` |
| 维护者回复 | **无（0 条）** ⇒ 方向仍**未证实**；无适配方案需要落地（沿用备料 guarded 形态待定） | 同上 |
| 上游 master base pin | **未前进**：`git ls-remote` HEAD/`refs/heads/master` = `2db81583224fa23503ef38ada9dcc25340a5652a`（2026-12-12T14:56:45Z）——与备料时 pin 相同 | `git-ls-remote.log`、`master-commits.json` |
| 仿写/同题上游 MR | **0 条**：`search=RESOURCES_SDK_INT` 0、`search=targetSdk` 0（scope=all,state=all） | `search-mrs-resources-sdk.json`、`search-mrs-targetsdk.json` |
| 项目状态 | `open MR` **95**（x-total；页内 guitcastro 55 / xiaquwan1001 8 / heavilyusingai 5 …），总 MR **435**；`last_activity_at=2026-12-28T02:41:10.499Z`；star 354 / forks 125 / default `master`；新 issue **#132**（guitcastro，`2026-12-26T14:03:48Z` 创建，`2026-12-28T01:18:33Z` 更新，3 评论，主题为「MR 洪水/审核负担」讨论，与 #131 无关） | `project-mrs.http-headers.txt`、`project-mrs.json`、`gitlab-project.json`、`project-issues-recent.json` |
| 我方在飞 MR | **8 条 opened**：!368（notes 2，mergeable）、!369（0，mergeable）、!373（4，mergeable）、!374（3，mergeable）、!375（4，mergeable）、!376（0，unchecked）、!379（1，draft）、!383（0，draft）；8 条 head pipeline 全 `success`；最后动态均为 **2026-12-27T07:07–07:10Z 我方自行改描述/补 commit/resolve thread**（无新维护者回复；最近维护者评论仍是 2026-12-18） | `graphql-our-mrs.json`、`graphql-368-369.json`、`mr-*.json` |
| 是否可进入外发门 | **否，继续等 #131**。建议：不投 r139 guarded MR、不催问 #131（保持零外发）；待维护者回复后再按其方向定稿并走 `upstream-gate` + 用户二次核对 + SOB | 本报告 §4 |

---

## 1. 探测命令 / 时间 / 结果（全量留档）

- 工作目录：`atl/reports/artifacts/atl-upstream-check-20261228/`；探测脚本 `probe.sh`，日志 `net-probe.log`、`search.log`、`git-ls-remote.log`、`graphql.log`、`web.log`。
- 关键命令与读数（时间均为 +08:00）：

| 时间 | 命令 / 端点 | 结果 |
|---|---|---|
| 19:39:04 | `curl GET /api/v4/projects/android_translation_layer%2Fandroid_translation_layer` | HTTP 200（1.04s） |
| 19:39:25 | `GET .../issues/131` | HTTP 200（1.60s）→ `issue-131.json` |
| 19:39:27 | `GET .../issues/131/notes?per_page=100` | HTTP 401（未鉴权 notes 端点不可读）→ 改用 GraphQL 复核 |
| 19:39:28 | `GET .../issues/131/resource_state_events` | HTTP 401（同上） |
| 19:39:29 | `GET .../issues/131/discussions` | HTTP 401（同上） |
| 19:39:30 | `GET .../merge_requests?state=opened&per_page=100&order_by=updated_at&sort=desc` | HTTP 200；`x-total: 95`，`x-total-pages: 1` |
| 19:39:32 | `GET .../merge_requests?per_page=100&order_by=updated_at&sort=desc` | HTTP 200；`x-total: 435`（5 页，取第 1 页） |
| 19:39:34 | `GET .../issues?per_page=50&order_by=updated_at&sort=desc` | HTTP 200（含 #131、#132） |
| 19:39:58 | `git ls-remote https://gitlab.com/android_translation_layer/android_translation_layer.git HEAD refs/heads/master` | rc=0；两行同为 `2db81583224fa23503ef38ada9dcc25340a5652a` |
| 19:40:00 | `GET .../merge_requests?scope=all&state=all&search=RESOURCES_SDK_INT`、`search=targetSdk` | 均 HTTP 200，`[]`（0 条） |
| 19:40:20 | GraphQL `project.workItems(iid:"131")` notes/participants/linkedItems | HTTP 200：`discussions.nodes=[]`、`participants=[xiaquwan1001]`、`linkedItems=[]`、`assignees=[]` |
| 19:40+ | GraphQL `mergeRequest(iid: 368/369/373/374/375/379/383)` notes | HTTP 200（见 §2） |
| 19:40+ | `GET .../repository/commits?ref_name=master&per_page=8` | HTTP 200；HEAD `2db81583` 2026-12-12T14:56:45Z |

- 说明：REST `notes`/`discussions` 端点匿名访问返回 401（与 2026-12-28T17:25 上一轮一致）；本轮用 **GraphQL 匿名只读**拿到 #131 讨论列表（空）与我方 MR 的完整 note 列表（可读），交叉印证 `user_notes_count`。

## 2. 相关 MR 列表（我方 8 条 in-flight，全部 opened）

| MR | 标题 | draft | notes | merge 状态 | head pipeline | updated_at |
|---|---|---|---|---|---|---|
| !368 | libandroid: add AKeyEvent_getAction and AInputEvent_getDeviceId | no | 2 | mergeable | success | 2026-12-19T03:05:26Z |
| !369 | libandroid: refuse a Vulkan surface without native handles | no | 0 | mergeable | success | 2026-12-19T03:05:38Z |
| !373 | media: honour the (offset, size) payload of queueInputBuffer | no | 4 | mergeable | success | 2026-12-27T07:09:41Z |
| !374 | api-impl: add ViewGroup.setTransitionGroup and WindowInsets.inset stubs | no | 3 | mergeable | success | 2026-12-27T07:09:58Z |
| !375 | libandroid: fail cleanly when no OpenXR runtime is present | no | 4 | mergeable | success | 2026-12-27T07:09:58Z |
| !376 | FragmentTransaction: defer onActivityCreated to Activity.onPostCreate | no | 0 | unchecked | success | 2026-12-27T07:09:00Z |
| !379 | Draft: api-impl: implement WebChromeClient JavaScript dialog callbacks | yes | 1 | draft_status | success | 2026-12-27T07:09:43Z |
| !383 | Draft: api-impl: add AlertDialog.Builder.setOnDismissListener | yes | 0 | unchecked | success | 2026-12-27T07:07:26Z |

- 逐条 note 复核（GraphQL）：维护者/贡献者最后实质回复停留在 2026-12-18（Mis012/julianwi 对 !373/!374/!375/!368 的审阅意见）；我方 12-27 的 commit/描述更新后**尚无新回复**，!376/!383 尚无任何人评论。
- 上游 open MR 95 条中 64 条在 2026-12-26 后有更新（主要为 guitcastro 的 `estacao/*` 系列 55 条 + 我方 8 条 + 他人），新最近一条 !435 `TextView: render ForegroundColorSpan ranges as Pango foreground attribute`（2026-12-28T02:41:11Z）。
- 与 `RESOURCES_SDK_INT`/targetSdk 主题重复或冲突的上游 MR：**0 条**。

## 3. issue #131 逐项读数（现查）

- `id=215692486`，`iid=131`，`project_id=23475119`，`title="api-impl: should RESOURCES_SDK_INT follow targetSdkVersion so -vNN resource qualifiers match?"`，`state=opened`，`issue_type=issue`，`confidential=false`。
- `created_at = updated_at = 2026-12-20T10:50:08.124Z`（无任何编辑/状态变化），`closed_at=None`，`labels=[]`，`assignees=[]`。
- `user_notes_count=0`；GraphQL `NOTES` widget `discussions.nodes=[]`；`PARTICIPANTS=[xiaquwan1001]`（仅作者）；`LINKED_ITEMS=[]`；`merge_requests_count=0`。
- `web_url=https://gitlab.com/android_translation_layer/android_translation_layer/-/work_items/131`。
- 结论：**0 条维护者回复、无 linked MR、无 assignee/label、方向未证实**；无需逐条转述或适配方案（无回复可转述）。

## 4. 建议：是否进入外发门

**明确建议：继续等 #131，暂不进入外发门（不投 MR、不催问、不评论）。**

理由（基于本轮现查）：
1. #131 仍 `opened`、0 评论、updated_at 未变 ⇒ 维护者未表态；备料 MR 描述中自陈的两条风险（minSdk≥14 启发式阈值；刻意让 `RESOURCES_SDK_INT != SDK_INT` 与 `Build.java` 警告相悖，§"Risks / open questions"）正依赖维护者口径裁决；此时投 MR 等于代替维护者定方向。
2. master 未前进（base pin `2db81583` 自 2026-12-12 未变）⇒ 备料补丁与 base pin **仍有效**，无 rebase 需求；晚投无 rebase 成本。
3. 上游当前 open MR 95 条（近两日新增/更新 64 条，含 guitcastro 55 条并已有 issue #132 讨论审核负担）⇒ 此时叠加一条「方向未定」的 MR 更易被淹没/引发额外审阅负担。
4. 我方 8 条 in-flight MR 中 !373/!374/!375/!368 已有维护者审阅但最后动态为我方 12-27 回复/更新；本轮**零外发**下不新增动作。

若后续维护者回复 #131，对应预案（不预先投递）：
- 回复「取 targetSdk 方向可行」⇒ 按备料 `upstream-master-sdk-guard.patch`（guarded，minSdk≥14）定稿，补 `Signed-off-by`、过 `upstream-gate check --channel gitlab --kind mr --repo android_translation_layer/android_translation_layer` + 用户二次核对 + `send-gate.sh` 后再投 MR。
- 回复「跟 SDK_INT / 平台常量」⇒ 撤回 0002 方向，改按维护者指定源重做；不投当前草案。
- 无线索或仅泛泛评论 ⇒ 答复后仍按零外发观察，不主动催问。

## 5. 本轮改动

- 刷新 `atl/api-impl/drafts/atl-upstream-20261228-r139-sdk-guard/MR-DESCRIPTION-DRAFT.md`：
  base pin 行补现查复核（2026-12-28T19:39:58+08:00 `git ls-remote` 仍为 `2db81583…`）；状态行补 #131 本轮现查读数与「继续等」建议；门禁 TODO 明确 3 项不勾选。
- 未改：`upstream-master-sdk-guard.patch`、`delta-vs-r138-unguarded.patch`、`README.md`、`RATIONALE.md`、任何历史报告/证据/前缀；零 commit/push。

## 6. 边界 / 未证实 / 未解

- **未证实**：① #131 维护者方向（0 回复）；② r139 两枚 APK（`spic-v1.4.0`、`Moonlight.V+.12.14.18`）实测读数（仍 `missing`，2026-12-28T17:25 结论不变）；③ 真机行为（全部读数 host-only，未上机）。
- **未解**：REST notes/discussions 匿名 401（已改用 GraphQL 复核）；#132 社区 MR 洪水讨论的后续走向与本任务无关，仅登记。
- **残留进程**：无后台进程（全部为同步 curl/git，最长 30s 超时）；零外发。

## 7. 证据指针

- 快照目录：`atl/reports/artifacts/atl-upstream-check-20261228/`
  - 探测：`probe.sh`、`net-probe.log`、`search.log`、`git-ls-remote.log`、`graphql.log`、`web.log`
  - #131：`issue-131.json`、`issue-131.http-headers.txt`、`issue-131-notes.json`(401)、`issue-131-discussions.json`(401)、`graphql-131.json`、`graphql-131-linked.json`、`issue-131-web.html`
  - MR/项目：`project-mrs.json`、`project-mrs-all.json`、`project-issues-recent.json`、`gitlab-project.json`、`mr-{368,369,373,374,375,376,379,383}.json`、`graphql-our-mrs.json`、`graphql-368-369.json`、`master-commits.json`、`search-mrs-resources-sdk.json`、`search-mrs-targetsdk.json`
- 备料目录：`atl/api-impl/drafts/atl-upstream-20261228-r139-sdk-guard/{README.md,MR-DESCRIPTION-DRAFT.md,RATIONALE.md}`
- 上一轮收盘：#131 只读现查见 `atl/reports/atl-r139-close-20261228.md` §3；本报告为 2026-12-28 19:39+08:00 刷新。
