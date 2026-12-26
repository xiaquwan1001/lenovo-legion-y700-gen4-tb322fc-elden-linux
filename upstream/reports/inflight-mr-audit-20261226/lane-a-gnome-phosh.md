# Lane A 在途 MR 审计：gitlab.gnome.org World/Phosh 子组

- 审计时间：2026-12-26T01:27Z（UTC）
- 审计账号：`xuqianhui1001`（`GET /api/v4/user` 返回 id=176517；与本地/令牌一致）
- 审计范围：World/Phosh 子组（phosh、phoc、phosh-mobile-settings、stevia、gmobile）中作者为本账号的全部 **open** MR，以及我方参与的 open issue 的最新维护者评论
- 执行方式：只读 GitLab API，实测拉取每个 MR 的 `merge_requests/:iid`（含 `merge_status` 重算 `?with_merge_status_recheck=true`）、`commits`、`changes`、`discussions`、`notes`、`pipelines`、`approvals`、`closes_issues`、head pipeline 的 `jobs` 与失败 job 的 `trace`；并取 `repository/branches/main` 与 `repository/compare` 判断分支陈旧度。未修改代码/补丁/MR/远端/设备，未打印 token。
- 枚举命令：`GET /groups/World%2FPhosh/merge_requests?state=opened&author_username=xuqianhui1001&scope=all&per_page=100`；逐项目复核 `GET /projects/{16747,16763,21486,19269}/merge_requests?state=opened&author_username=xuqianhui1001`；全局复核 `GET /merge_requests?scope=all&state=opened&author_username=xuqianhui1001` 共 6 项，其中 5 项在 Lane A 范围，另 1 项 `GNOME/gtk!10837` 不在 Lane A 范围（本报告不审计，记为范围外/未证实）。

## 0. 数字结论

- **审计在途 MR 数：5**
  - phoc!838（Draft，对照基线）
  - phosh!2018（非 Draft）
  - phoc!829（Draft）
  - phosh-mobile-settings!418（Draft）
  - stevia!350（Draft）
  - gmobile：我方 open MR = 0、参与中的 open issue = 0（`!131` 已于 2026-11-30 合入，见 `upstream/versions/upstream-watch.tsv:8`）
- **命中任一风险 R1..R5 的 MR 数：5 / 5**
- **按风险类型命中数**
  - **R1（无关格式/缩进/类型夹带）**：3 —— phoc!838（强）、phosh!2018（强）、stevia!350（轻微 1 处）
  - **R2（范围不聚焦/混入无关改动）**：3 —— phoc!838、phosh!2018、stevia!350
  - **R3（评审未闭环/未 resolve 讨论/披露与文风）**：4 —— phoc!838、phosh!2018、phoc!829、stevia!350
  - **R4（CI 失败被 allow_failure 掩盖、就绪度/分支过时）**：5 —— 5 个 MR 全部存在至少一项（其中 4 个存在 `allow_failure=True` 的失败 job；phoc!829 为分支/CI 陈旧）
  - **R5（行为改动与维护者口径冲突/未获上游要求/低可信待确认）**：5 —— phoc!838、phosh!2018、phoc!829、stevia!350（强）；phosh-mobile-settings!418（低）
- **未 resolve 的可 resolve 讨论**：phoc!838 1 条；phoc!829 6 条；stevia!350 5 条；phosh!2018 / pms!418 0 条
- **head pipeline 带 allow_failure 失败 job 的 MR**：phosh!2018（check-style + asan）、phoc!838（2 个 alpine build）、pms!418（format-check ×2）、stevia!350（alpine build）；phoc!829 为全绿但基于 11-28 的陈旧 SHA
- **维护者（guidog）最新评审未处理的 MR**：phoc!838（2026-12-25 note 2976364/2976365）、phoc!829（2026-12-15 6 条行内 + 2 条总结）、stevia!350（2026-12-16 note 2968109 后无新提交/回复）；pms!418 的 9 条讨论已全部 resolve，待复审；phosh!2018 尚无维护者评审，我方 2026-12-24 note 2975580 的 A/B/C 设计问题未获回复

## 1. 风险矩阵（逐 MR）

| MR | 状态 | R1 | R2 | R3 | R4 | R5 | 一句话判据 |
|---|---|---|---|---|---|---|---|
| World/Phosh/phoc!838 | Draft, opened, can_be_merged/draft_status | ✅ | ✅ | ✅ | ✅ | ✅ | 已知对照：layer-surface.c 去花括号 + 结构体列对齐 + `gint64→int64_t`；第二个 commit 叠行为改动；guidog 两条评审未闭环；2 个 alpine CI 失败被掩 |
| World/Phosh/phosh!2018 | opened, **非 Draft**, unchecked | ✅ | ✅ | ✅ | ✅ | ✅ | 15 文件/6 commit 混入多主题 + 多处既有行缩进/列对齐/wrap 改动；check-style 失败被掩、asan 失败被掩、ABI 手工 job 未跑、落后 main 64 commit；设计问题未答 |
| World/Phosh/phoc!829 | Draft, opened, can_be_merged/draft_status | ❌ | ❌ | ✅ | ✅ | ✅ | 6 条 guidog 行内意见未 resolve，作者 12-15 承诺重做为“纯 gesture”但无新提交（head 仍 11-28）；分支/CI 陈旧；协议前置未定 |
| World/Phosh/phosh-mobile-settings!418 | Draft, opened, **cannot_be_merged_recheck** | ❌ | ❌ | ❌（提示） | ✅ | ✅（低） | format-check 两次失败被掩；落后 main 36 commit 且 merge status 需 recheck；讨论已全部 resolve 待复审；面板/启发式与 #26 口径需确认 |
| World/Phosh/stevia!350 | Draft, opened, unchecked | ✅（轻） | ✅ | ✅ | ✅ | ✅ | 5 条 guidog 讨论未 resolve；无关注释修复仍在 MR 且“derived class”与 12-20 自述方向相反；alpine build 失败被掩；依赖未合入的 !351 |

## 2. 逐 MR 证据与建议动作

### 2.1 World/Phosh/phoc!838 — Draft: layout-transaction: Track transactions per output（对照基线）

- URL: https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/838
- 状态：opened / **Draft**；`merge_status=can_be_merged`，`detailed_merge_status=draft_status`，`has_conflicts=false`；`blocking_discussions_resolved=true`（但存在 1 个 `resolvable, resolved=false` 的线程，见下）；head sha `9311df36`（2 commits，6 files）。
- 分支陈旧：base `51808950` vs main `01b6fde7`，落后 main 4 commit（最新 main 提交 2026-12-22，标题含 wlroots/libinput 与 testlib 修复）。

**R1（已知：无关格式/类型 churn）**
- `src/layer-surface.c`，hunk `@@ -251,9 +275,8 @@`：old L254-256（new L278-280）删掉 `if (surface->WLR_PRIVATE.previous.width != ... || previous.height != ...) { ... }` 的花括号，纯格式改动、与 feature 无关；guidog 的未 resolve 线程正是锚在 `old_line=256`。
- `src/layer-surface.h`，hunk `@@ -37,12 +37,13 @@`：old/new L40-43 结构体成员列对齐由 `float              alpha;` / `GSList            *child_surfaces;` 改为 `float    alpha;` / `GSList  *child_surfaces;` 等（同一 hunk 夹带新字段 `pending_generation`）。
- `src/layout-transaction.c`，hunk `@@ -29,11 +29,14 @@`：old L32-36（new L32-39）结构体列对齐重排，并把 `gint64 starttime;` 改为 `int64_t starttime;`（无关类型 churn，与 guidog 点名 R1 例子一致）。

**R2（范围不聚焦：行为改动混入）**
- commit `0434b668` “Track layout transactions per output” 是主题；commit `9311df36` “Do not wait for configures that never get acked” 引入额外行为改动：
  - `src/layer-surface.c` hunk `@@ -734,12 +760,27 @@`（new L775-780）：仅 `self->mapped` 的 surface 加入事务；新增 `pending_generation` 判定。
  - `src/layer-surface.c` hunk `@@ -379,6 +401,8 @@`（new L404-405 `handle_unmap`）与 `@@ -399,6 +423,8 @@`（new L426-427 `handle_destroy`）：unmap/destroy 时离开事务。
  - `src/layout-transaction.c` hunk `@@ -53,6 +56,7 @@`（new L59）：abort 时 `self->generation++`。
- guidog 评价（note 2976365，2026-12-25T18:19:29Z，非 resolvable）：“…but you also change behavior. I'd make the MR really about one thing only: making transactions per output.”

**R3（评审未闭环）**
- 未 resolve 可 resolve 线程：note 2976364（2026-12-25T18:18:09Z，`src/layer-surface.c` `old_line=256`）：“unrelated indent changes (remember what we talked about on the Phosh side)?” —— 与 phosh!2018 的 R1 同型，跨 MR 重复发生。
- 两条评审之后本地无任何回复或新提交（MR `updated_at=2026-12-25T18:19:29Z`）。

**R4（CI 被 allow_failure 掩盖 + 分支过时）**
- head pipeline 1167227（fork `xuqianhui1001/phoc`，2026-12-17，整体 success-with-warnings）：
  - `build-without-xwayland-alpinelinux-edge` job 7543446 **failed**，`allow_failure=true`；
  - `build-with-xwayland-alpinelinux-edge` job 7543445 **failed**，`allow_failure=true`；
  - `check-format` 7543453 success 但 `allow_failure=true`；
  - `asan-test-native-debian-forky` 7543448 success 且 `allow_failure=true`；`package-deb-debian-forky:sanitizers:arm64` 7543458 manual 未跑。
  - 证据 URL：https://gitlab.gnome.org/xuqianhui1001/phoc/-/pipelines/1167227
- 分支落后 main 4 commit（base 51808950 → main 01b6fde7）；MR 描述自述本地只用 `-Dtests=false -Dxwayland=disabled` 构建验证。
- MR 创建 12-17，至今仍 Draft（合理，但需清理后转正或明确阻塞点）。

**R5（行为改动超出维护者口径/缺上游依据）**
- phoc#438 中 guidog 仅说 “You also likely need to split the transactions per output”（note 2968452，2026-12-16T18:07:39Z）；额外引入的 unmapped/destroyed 提前离开事务 + generation 失效语义没有维护者要求或设计确认，却在同一 MR 内夹带，与 guidog “one thing only” 口径冲突（R2/R5 同源）。建议把第二 commit 拆到独立 MR 或至少在 #438 先确认设计；本地未跑 tests（MR 描述）→ 需要 QEMU/单测补齐证据再请求复审。

**建议动作**：① 撤销 3 处 R1 churn（layer-surface.c 花括号、layer-surface.h 列对齐、layout-transaction.c 列对齐+`int64_t`）；② 拆出 commit 9311df36 为独立 MR（或先问 #438）；③ 回复并 resolve note 2976364/2976365；④ 补齐两个 alpine build 失败原因（或说明环境基线）；⑤ rebase 到 main `01b6fde7` 并重跑 pipeline。

---

### 2.2 World/Phosh/phosh!2018 — rotation-manager: add a sensor-suggest mode

- URL: https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2018 ；Closes #1165（https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/1165）
- 状态：opened / **非 Draft**；`merge_status=unchecked`（重算后仍 unchecked）；`changes_count=15`，6 commits，head `7da0e3d7`；`user_notes_count=1`（只有我方 1 条非系统评论）；approvals 为空。源 fork 项目 41528，目标 16747。
- **API 陷阱**：`/merge_requests/2018/changes` 对 `src/rotation-manager.c` 返回 `collapsed=true, diff=""`（`/repository/compare` 同样 collapsed），本报告对该文件用 base/head raw 文件自行 diff 取证。

**R1（强：多处既有行格式/缩进/列对齐 churn，自动归一化扫描确认 whitespace-only）**
自动扫描（去掉空白与花括号后文本相同的 ± 变更块）命中：
- `src/quick-settings.c`：old L125 / new L125（hunk `@@ -122,10 +122,11 @@`）既有三元续行 `PHOSH_MONITOR_TRANSFORM_NORMAL : PHOSH_MONITOR_TRANSFORM_270;` 重排缩进。
- `src/rotateinfo.c`：old L91 / new L92（hunk `@@ -88,7 +89,7 @@`）`g_warn_if_reached();` → `g_warn_if_reached ();`；old L104 / new L105-106（hunk `@@ -101,7 +102,8 @@`）既有 `phosh_status_icon_set_icon_name (..., "screen-rotation-landscape-symbolic");` 被折行。
- `src/shell.c`：old L158 / new L161、old L217-230 / new L220-233（hunk `@@ -149,13 +151,14 @@`、`@@ -214,20 +217,20 @@`）`PhoshShellPrivate` 多个既有字段（`overview_visible`、`osd_continue`、`startup_finished`、`action_map`、`locked`、`docked`、`shell_state`、`settings`）列对齐整体重排；old L434 / new L539-540（hunk `@@ -431,10 +536,14 @@`）既有 `phosh_wayland_get_zphoc_layer_shell_effects_v1 (wl)` 调用折行。
- `src/rotation-manager.c`（raw diff）：old L83 / new L96-97 `apply_transform` 中既有 `PhoshMonitorManager *monitor_manager = ...` 折行；old L318-320 / new L487-489 `on_shell_state_changed` 参数签名列对齐；old L345-347 / new L515-516 `fixup_lockscreen_orientation` 调用去掉花括号；old L699-700 / new L953-954 `phosh_rotation_manager_set_transform` 参数签名列对齐；另 old L46-62 结构体 `PhoshRotationManager` 全体列对齐重排（同 commit `563876e6` 引入字段）。
- 这正是 phoc!838 note 2976364 “remember what we talked about on the Phosh side?” 所指的同型问题。

**R2（范围不聚焦：多主题混入同一个 MR）**
6 commits / 15 files（+1560 行左右），至少 5 条主题线混在一起：
1. `1cc84de6` rotation-suggestion 助手（新文件 `src/rotation-suggestion.c/h` + tests）；
2. `dff82dd3`/`aed8d787` 新模式 `PHOSH_ROTATION_MANAGER_MODE_SENSOR_SUGGEST` 与 `orientation-locked` 语义改动；
3. `3bdf7906` `PhoshRotateButton` layer surface UI（`src/rotate-button.c` + `rotate-button-geometry.c` + tests）；
4. `563876e6` “Drive suggestion claim from intent and guard async state”：除了 `suggestion-inhibited`，还重写 Claim/Release 异步路径（`ClaimRequest` weak ref + `claim_serial` + `desired_claim`，`src/rotation-manager.c` 新 L35-43、L192-230、L256-380 区间），并改 `on_sensor_proxy_manager_has_accelerometer_changed` 不再覆盖用户模式（`src/rotation-manager.c` old L226-241 → new L396-412）；
5. `7da0e3d7` shell 全屏横屏策略 `suggestion-inhibited`（`src/shell.c` 新增约 100 行 `update_rotation_suggestion_inhibited` 等）。

**R3（披露与文风；评审未闭环风险）**
- 披露本身合规：6 个 commit 全部含 `Signed-off-by` + `Assisted-by`；MR 描述含 `Assisted-by: pi coding agent (LLM) — reviewed by author.`；note 2975580 也带 `Assisted-by`。
- 但文风违反 guidog 在 phoc!829 note 2949005 的明确要求（“reduce the verbosity in MRs, commit messages to a bearable amount”）：MR 描述 1199 字符；6 条 commit message 739–1370 字符（`7da0e3d7` 1370 字符 / 24 行，`563876e6` 1144 字符 / 20 行），且每条是多段设计论证。
- 无维护者评审；我方 note 2975580（2026-12-24T10:05:32Z）抛出 A/B/C 三个默认行为选项并等维护者选择，**至今无回复**；同时 MR 是非 Draft 状态 → 就绪度与“存在未决设计问题”不符。

**R4（CI 失败被 allow_failure 掩盖 + 未跑手工 job + 分支严重过时）**
- head pipeline 1171762（fork `xuqianhui1001/phosh`，2026-12-24，整体状态 `manual`/“Blocked waiting for manual action”，前序 1171568 被 canceled）：
  - `check-style` job 7578666 **failed**，`allow_failure=true`；trace 明确列出未格式化 diff：`src/rotation-manager.h` 新函数对齐、`src/shell.c` 新函数折行与参数对齐（约 400 行日志，末尾 `ERROR: Job failed: exit code 1`）。
  - `asan-test:native-debian-forky` job 7578656 **failed**，`allow_failure=true`；trace 显示 `36/51 phosh:unit / phosh --version FAIL`，`LeakSanitizer: detected memory leaks ... pthread_getattr_np (/usr/lib/.../libc.so.6+0x97ee9)`，即 libc/sanitizer 线程栈 leak（疑基线环境，但未在 main 上对照证实，记为未证实）。
  - `abi-compliance-checker` job 7578668 **manual 未运行**（`allow_failure=false` 但手动门未触发）；`unit-test:native-alpinelinux-edge` 7578663 manual + `allow_failure=true`；`build:native-alpinelinux-edge` 7578653 success 但 `allow_failure=true`。
  - 证据 URL：https://gitlab.gnome.org/xuqianhui1001/phosh/-/pipelines/1171762
- 分支落后 main **64 commits**（base `f6e7ffc9`，main `cff8ab46`）；`merge_status=unchecked`；MR 描述自述本机 meson 46/50（4 项基线环境失败）且 `993/993` 为别处数字，上游 CI 未全绿。

**R5（行为改动与既有语义/未确认设计）**
- `src/rotation-manager.c`：
  - `orientation-locked` 从“仅锁定时不转”改为“每个模式下都释放传感器且不显示建议”（`match_orientation` old L117 → new L158-161 条件改为 `self->mode != PHOSH_ROTATION_MANAGER_MODE_SENSOR`；`set_orientation_locked` old L636-643 → new L861-866 逻辑重写）——属既有行为改变，虽在 #1165 与 guidog 讨论过（note 2959715 建议扩 enum），但具体默认/锁定语义最终由 MR note 2975580 提问、未获确认；
  - `set_transform` 允许在 `SENSOR_SUGGEST` 模式调用（old L683-689 → new L953-957）——新行为未在 issue/评审确认；
  - `on_sensor_proxy_manager_has_accelerometer_changed` 不再覆盖已选模式（old L226-241 → new L396-412）——与 phosh#1320（传感器热插拔，我方 note 2953714）相关，但 MR 未引用该 issue，也未获维护者确认；
  - `src/quick-settings.c` old L151-158 → new L151-161：旋转快捷项长按从 2 模式循环改为 3 模式循环（OFF→SENSOR→SENSOR_SUGGEST→OFF），改变既有交互；
  - `src/rotateinfo.c` old L71 → new L71-72：状态图标仅在 `MODE_SENSOR` 才早退（其余模式走 transform 判断），改变 OFF/SUGGEST 下显示逻辑；`src/rotateinfo.c` 新 L141-143 把 `SENSOR_SUGGEST` 与 `OFF` 同分支处理。
- 设备验证仅见 MR 描述（“On device P0/P1 PASS”），API 无法独立复核 → 记为未证实，不作为已修复证据。

**建议动作**：① 先拆 MR（建议：a. 既有模式/异步 Claim/Release 健壮性；b. sensor-suggest 模式+建议助手；c. rotate-button UI；d. shell fullscreen inhibit 策略），把可独立 review 的“修复/prep”前置；② 清理所有 R1 格式 churn 并跑 `./.gitlab-ci/check-style.py -r`；③ 修 check-style（不要依赖 allow_failure），确认 asan 失败是否基线（在 main 上对照）并触发 ABI job；④ rebase 到 main `cff8ab46`；⑤ 压缩 commit/MR 描述到维护者可接受篇幅，回应 guidog 的 verbosity 要求；⑥ 在 note 2975580 得到 A/B/C 结论前保持 Draft 或缩小默认行为范围。

---

### 2.3 World/Phosh/phoc!829 — Draft: cursor: Add an edge swipe back gesture

- URL: https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/829
- 状态：opened / Draft；`merge_status=can_be_merged`/`draft_status`；head `c2d2bf38`（1 commit，4 files，均为新增 + cursor.c 接入），`user_notes_count=10`；approvals 为空。源分支 `wip/edge-swipe-back`。
- 分支陈旧：base `51808950` vs main `01b6fde7`（4 commits behind，main 最新 2026-12-22）。head pipeline 1154836 仍为 2026-11-28 的 SHA，未随 main 重跑。

**R3（评审未闭环：6 条 guidog 行内意见未 resolve，且承诺的改写无新提交）**
未 resolve 线程（全部 `resolvable=true, resolved=false`）：
1. note 2966911，`src/gesture-edge-swipe.c:2`：版权应写 “The Phosh Developers”(或 Phosh.mobi e.V.)，代码现为 `Copyright (C) 2026 Phoc Contributors`。
2. note 2966912，`src/gesture-edge-swipe.c:42`：类文档位置不对（现在由 `_new` 文档化，不符项目模式）。
3. note 2966913，`src/gesture-edge-swipe.c:300`：缺少手势接受/拒绝阈值。
4. note 2966914，`src/gesture-edge-swipe.h:53`：必须更通用以处理所有屏幕边缘（现在枚举只有 LEFT/RIGHT，见 `gesture-edge-swipe.c:69-73`、`gesture-edge-swipe.h:36-39`）。
5. note 2966915，`src/gesture-edge-swipe.c:28`：`MIN_THRESHOLD_PX 32.0` / `THRESHOLD_FRACTION 0.25` 应做类属性，现为硬编码 `#define`（`gesture-edge-swipe.c:25-29`）。
6. note 2966916，`src/gesture-edge-swipe.c:313`：破坏分层——手势只应检测并发出状态，不应执行动作；现 `src/cursor.c:1168-1186` 的 `on_edge_swipe_back` 在信号回调里 `send_touch_cancel()` 并 `phoc_view_close()`，且信号名为 `"back"`（`gesture-edge-swipe.c:324-331`）。
- 总结 note 2966917：协议未通用前不能前进，除非只做 gesture 本身（无 consumer）。
- 我方 note 2967057（2026-12-15T14:48:46Z）逐条列了 6 点修改计划并表示 “Keeping !829 Draft and reworking it as the gesture alone, without a consumer”，但 **head `c2d2bf38` 仍是 2026-11-28 的旧提交**，代码一条都未改；MR `updated_at` 停在 2026-12-15。承诺与分支现状不一致。

**R4（分支与 CI 陈旧）**
- head pipeline 1154836（2026-11-28，已 4 周）：全绿（含两个 alpine build success、`check-format` success 但 `allow_failure=true`、`asan-test` success 但 `allow_failure=true`、`package-deb...sanitizers:arm64` manual 未跑），但 SHA 对应 base 51808950，branch 落后 main 4 commit（main 已改 wlroots/libinput 构建与 testlib）→ 需 rebase + 重跑，当前 CI 结果不能代表可合入状态。
- Draft 状态本身与“协议前置未定”一致，不算就绪度不符。

**R5（与维护者口径冲突 / 上游前置缺失）**
- guidog 明确要求先建立 Wayland 协议/工具包层的 “back” 概念（note 2949005，2026-11-28）：“You need to establish that on a Wayland protocol level/toolkits first.”；协议讨论在 phoc#437（我方 open issue）与 freedesktop `wayland-protocols#343`（Lane A 范围外，**未核实**）；phoc#437 目前无维护者评论。
- guidog 还在 note 2949005 要求降低 MR/commit 文案 verbosity；当前 MR 描述 1315 字符、commit `c2d2bf38` 692 字符，仍偏长。
- 设备实测仅见 MR 描述（“tested on Lenovo Legion Y700 Gen4”），无法从 API 复核 → 未证实。

**建议动作**：① 按 12-15 承诺把 !829 重写为纯 gesture（无 cursor 消费者、无 `back` 命名、属性化阈值、四边枚举、`The Phosh Developers` 版权），并 resolve 6 条线程；② 或经维护者同意先关闭 !829 等协议结论；③ rebase main + 重跑 pipeline；④ 压缩描述/commit 文案；⑤ 在 phoc#437 / wayland-protocols#343 推进协议前不转 Ready。

---

### 2.4 World/Phosh/phosh-mobile-settings!418 — Draft: applications-panel: Add Applications panel

- URL: https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/merge_requests/418 ；Closes #26（https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/work_items/26）
- 状态：opened / Draft；**`merge_status=cannot_be_merged_recheck`**（`detailed_merge_status=draft_status`，`has_conflicts=false`）；`changes_count=22`，1 commit `5915b106`；`user_notes_count=12`；approvals 为空。
- 分支陈旧：base `86aabfc8` vs main `b8f6fe5a`，落后 **36 commits**；main 最新提交（2026-12-20）含 `cc-panels: Factor out creating panels`、`cc-panel: Split panel init from creation`、`window: Only create cc panels when they're shown`，与本 MR 改动的 `src/ms-window.c`、`src/ms-panel-switcher.c` 区域高度重叠，`cannot_be_merged_recheck` 提示很可能存在冲突（具体冲突类型**未证实**，需本地 rebase 才能确认）。

**R1（无既有行无关 churn）**
- 修改既有文件仅 9 个（`po/POTFILES.in`、`src/ui/ms-window.ui`、`src/meson.build`、`src/mobile-settings.gresources.xml`、`src/ms-main.c`、`src/ms-panel-switcher.c`、`src/ms-util.c/h`、`src/ms-window.c/h`、`tests/meson.build`）；新增行都是 feature 所需（侧栏过滤非 panel 页面、头部返回按钮、subtitle、force-adaptive 工具函数）。
- 自动白空格归一化扫描未发现既有行的纯格式 churn；但新代码本身格式未过 uncrustify（见 R4），不算 R1 无关夹带。

**R2（无）**：单 commit 单主题（Applications panel + per-app page + adaptive 开关 + reset + 测试），422 行新增左右围绕同一 feature。

**R3（讨论闭环情况：已全部 resolve，待复审）**
- 9 条可 resolve 线程全部 `resolved=true`，无未闭环讨论：
  - guidog 2026-12-20 评审 8 条（notes 2971922–2971929：AdwSwitchRow、去多余 widget、用 ViewStackPage 代替 dialog、函数间空行、`_strv`/变量命名、transfer 注释精简、测试注释删除），我方 2026-12-22 已按条修改并 push `5915b106`（notes 2973774–2973781 为改行事件，note 2973784 回复 tyrylu 讨论）。
  - tyrylu 2026-12-21 note 2973148 的 a11y 建议（button role、AdwButtonRow、activatable_widget），note 2973784 回复并说明已按 `AdwSwitchRow` 方案处理；guidog note 2973247 也参与确认。
- 我方 note 2974759（12-23）“resolved all threads”；pms#26 note 2974774 宣布 Draft !418；**维护者尚未对 v2 复审**（无 12-22 后的 guidog 评论）。披露合规：commit 与 MR 描述均有 `Signed-off-by`/`Assisted-by`；描述 1223 字符、commit 1091 字符，篇幅仍偏长但无该仓库明确 verbosity 要求证据。

**R4（CI 失败被掩 + 分支过时/需 recheck）**
- head pipeline 1170296（fork `xuqianhui1001/phosh-mobile-settings`，2026-12-22，整体 success-with-warnings）：
  - `format-check` job 7568044 与 7567756 **均 failed**，`allow_failure=true`；trace 给出 uncrustify diff：`src/ms-application-settings-section.h` 结构体成员对齐、`src/ms-util.h:27` 既有声明 `GDesktopAppInfo  *` 单空格对齐、`src/ms-window.c:37-39` `GtkWidget *back_button`/`*application_page` 与相邻字段对齐；末尾 `ERROR: Job failed: exit code 1`。
  - `asan-app-native-debian-forky` 7567751、`asan-test-native-debian-forky` 7567750 均 success 但 `allow_failure=true`。
  - 证据 URL：https://gitlab.gnome.org/xuqianhui1001/phosh-mobile-settings/-/pipelines/1170296
- 分支落后 main 36 commit 且 `merge_status=cannot_be_merged_recheck`；MR 仍 Draft。

**R5（低：与 #26 维护者口径需确认）**
- guidog 在 #26 note 2964976（2026-12-13）要求：
  1) “The app panel shouldn't talk about adaptive apps, it's for all application related settings” —— 当前 `src/ui/ms-applications-panel.ui` 内仍有一个 `AdwPreferencesGroup` 标题 `Adaptive` + 描述“Applications marked as adaptive are shown in the app grid… Reset to default removes the adaptive mark from all applications.” + `reset_adaptive_row`。是否算“面板仍在讲 adaptive”需维护者确认；若要完全合规，reset 应表述为整体应用设置默认值而非 adaptive 标签。
  2) “reset to default 是整体开关，不针对单个应用” —— `src/ms-applications-panel.c:75-95` 用 `g_settings_reset` 重置整个 `force-adaptive` 列表，仅在非默认时显示，符合；
  3) “app row 需要 `>` 而不是 tick” —— `src/ms-applications-panel.c:117-122` 用 `go-next-symbolic` 后缀 chevron，符合；
  4) note 2969476/2971618 “打印应用名和 comment 而非 desktop 文件名” —— `create_app_row` 用 `g_app_info_get_display_name` / `get_description`，`ms_window_show_application_page` 设置 title/subtitle，符合；
  5) “结构上要能加 portal/notification 权限” —— `src/ms-application-settings-section.c:152-173` 的 builder table，符合。
- 另外两处行为是 MR 自定、未在 issue #26 展开讨论，建议报备：`ms_app_info_is_adaptive` 启发式（`src/ms-util.c:137-164`：`X-Purism-FormFactor` 含 mobile / `X-KDE-FormFactor` 含 handset，否则视为不可自适应）；窗口头部返回按钮 + `adw_header_bar_set_show_back_button` + 侧栏过滤非 `MsPanel` 页面（`src/ms-window.c:84-120`、`src/ms-panel-switcher.c:107-142,233-237,427-433`）。
- 设备验证仅见 MR 描述（“On device toggling the switch added and removed the desktop id … reset returned it to @as []”），未独立复核 → 未证实。

**建议动作**：① 本地跑 `.gitlab-ci/check-style.py -r` 修 format-check 并 rebase 到 main `b8f6fe5a`，解决 36 commits 后的潜在冲突（`ms-window.c`/`ms-panel-switcher.c` 与 cc-panels 重构）；② 处理完再 push 触发 pipeline，确保 format-check 绿（非仅靠 allow_failure）；③ 在 MR 或 #26 里向 guidog 确认“面板要不要提 adaptive”与启发式/返回按钮行为；④ 取得复审后再转 Ready。

---

### 2.5 World/Phosh/stevia!350 — Draft: osk-widget: Add split (two thumb) layouts

- URL: https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350 ；Closes #72（https://gitlab.gnome.org/World/Phosh/stevia/-/work_items/72，作者 guidog，标签 `4. Newcomer`）
- 状态：opened / Draft；`merge_status=unchecked`；`changes_count=14`，3 commits：`887cee21`（Don't add NULL symbols to the symbol list）、`0690e080`（Make PosOskWidget derivable）、`d9e43aa6`（Add split (two thumb) layouts）；head `d9e43aa6`（2026-12-15）；`user_notes_count=17`；approvals 为空。
- 分支陈旧：base `8815209c` vs main `ec0d0a7d`（落后 3 commits，仅 translation 提交，无代码冲突风险低）。
- 依赖：本 MR 描述称 key object 形状 “like !351”；`!351`（guidog 提交，2026-12-15）状态仍 **opened/unchecked**，未合入 main（base 同为 `8815209c`）。两 MR 设计相互依赖。

**R1（轻微）**
- 自动扫描命中 1 处既有函数签名的纯 reflow：`src/pos-osk-widget.c` old L613 / new L525-526（hunk `@@ -610,7 +522,8 @@`）`parse_rows` 签名仅折行，无行为变化。其余函数签名对齐变化源于导出函数（必要）。

**R2（范围不聚焦/无关修复仍在 MR 内）**
- commit `887cee21` “Don't add NULL symbols to the symbol list” 属无关修复：guidog note 2966957（12-15）质疑 “Where is that the case? Which layouts are currently missing symbols?”；我方 note 2967010（12-15）确认 main 当前无 layout 触发并承诺 “I'll drop this commit from the MR — it belongs with !351 if needed there”，note 2971982（12-20）再次写 “I'll drop the unrelated NULL-symbol commit”。但 **该 commit 仍在 MR 提交列表**，且修复逻辑保留在最终 head：
  - `src/pos-osk-widget.c` 新 helper `pos_osk_widget_row_add_key`（new L291-297）里有 `if (pos_osk_key_get_symbol (key))` 条件（base 为无条件 `g_ptr_array_add`，见 commit `887cee21` diff `@@ -595,7 +595,8 @@`）；
  - `tests/test-osk-widget.c` new L151-182 仍新增 `test_symbols_without_symbol`。
- 因此“fix + prep + feature”三 commit 的拆分名存实亡，且未执行已承诺的移除。

**R3（评审未闭环：5 条未 resolve，最后一条维护者意见无回应/无新代码）**
未 resolve 可 resolve 线程（`resolved=false`）：
1. note 2966574 `src/pos-input-surface.c:1608`：`test_` ?（`insert_test_layout` 特殊路径）；我方 note 2966723 解释 `POS_TEST_LAYOUT` 既有 hook，但 note 2966956 明确 “you can't break the layout code like this. Split layouts are regular wide layouts with some spring factor”；作者 note 2967008 同意改写；未 resolve。
2. note 2966575 总评：设计先讲清楚、是否 derived class、MR 需按 fixes/prep/feature 拆分并补 tests；我方 note 2966724 称“已按 fixes/prep/feature 拆并加测试”并选择 `PosOskSplitWidget` 子类；未 resolve。
3. note 2966664 `src/layouts/us-split.json:172`：function keys 不是这么加的，见 !351；我方 note 2966725 称已改为 key objects；未 resolve。
4. note 2966957 `src/pos-osk-widget.c:598`：NULL-symbol 修复依据/适用 layout；我方 note 2967010 说明并承诺移除；未 resolve 且未移除。
5. note 2966964 / 2968109 设计讨论：guidog 重复要求先说清目标与实现逻辑；我方 2967009、2967915、2971982 给出设计（“regular layout + spring/spacer、不是 split 专用代码路径、会去掉 derived class”）；guidog 最后意见 note 2968109（2026-12-16T11:26:37Z）明确偏好：“Detect modes where wide layouts work well (e.g. landscape on phones) and use them automatically. Then make `split` an option that uses those layouts to make them split.” 我方 2968136 反对自动切换；**此后维护者无回复，本地也无新提交**（head 仍是 12-15 的 `d9e43aa6`）。
- 关键矛盾：我方 12-20 note 2971982 自述方向是 “plain layout + spring/spacer first and drop the derived class … I will rewrite it once this design is agreed”，但当前分支仍保留 `PosOskSplitWidget` 派生类（`src/pos-osk-split-widget.c` 394 行新增）、`pos-osk-widget-priv.h` 150 行、JSON `null` 群集分隔符。描述与代码/共识方向不一致。

**R4（CI 失败被掩 + pipeline 陈旧）**
- head pipeline 1165969（fork `xuqianhui1001/stevia`，2026-12-15，整体 success-with-warnings）：
  - `build:native-alpinelinux-edge` job 7533102 **failed**，`allow_failure=true`；
  - `format-check` 7533109 success 但 `allow_failure=true`；`asan-test-native-debian-forky` 7533105 success 且 `allow_failure=true`；
  - `test:native-debian-forky` 7533104、`test-layouts` 7533107 为 success（未被掩）。
  - 证据 URL：https://gitlab.gnome.org/xuqianhui1001/stevia/-/pipelines/1165969
- 分支落后 main 3 个 translation commit；head pipeline 已 11 天未随新提交更新（因为无新提交）。

**R5（实现与维护者明确口径冲突 + 依赖未合并 MR）**
- guidog note 2966956：“Split layouts are regular wide layouts with some spring factor”；note 2966964/2968109 要求设计先定、自动宽屏选择+split 作为选项。当前实现：
  - 新增派生类 `PosOskSplitWidget`（`src/pos-osk-split-widget.c`，G_DEFINE_TYPE `pos_osk_split_widget, POS_TYPE_OSK_WIDGET`；覆盖 `parse_layout_extras`/`parse_row`/`get_key_scale`/`locate_key`/`allocate_keys`），与“regular layouts + spring”口径相反；
  - `src/pos-osk-widget.h:41-66` 新增 5 个 vfunc + padding；
  - `src/pos-input-surface.c:2130-2181` `insert_xkb_split_layout` 特殊分支、`2218-2250` `insert_test_layout` 特殊 `POS_TEST_LAYOUT` 路径、`2235-2240` 在 `insert_xkb_layout` 内额外插入 split 变体；
  - `src/layouts/us-split.json` 用 16 处 `null` 做左右群集分隔 + 顶层 `"split":{"margin":12,"gap":5,"stagger":[0,0.5,0,0]}`，而硬编码默认值重复在 `src/pos-osk-split-widget.c:18-20`（`SPLIT_KEY_GAP 5`/`SPLIT_KEY_MARGIN 12`/`SPLIT_TOUCH_SLOP 2`）；新文件版权年份写 `2025 Phosh.mobi e.V.`（`src/pos-osk-split-widget.c:2`，其余新文件/2026 提交不一致）。
  - 自动宽屏选择/何时提供 split 的产品问题在 note 2968109/2968136 仍开放（未获维护者确认）。
- 设备/UI 实测仅见 MR 描述（“On a 240 px high surface: 4 rows …”；”meson test passes”），本审计只核对到 CI `test:native-debian-forky` success 与描述一致，真机观感未证实。

**建议动作**：① 在 stevia!350 或 #72 先向 guidog 收敛设计（是否接受 `PosOskSplitWidget`；自动宽屏布局 vs 显式菜单选项；spring 还是 null-cluster），得到答复后再改代码；② 按 12-15/12-20 承诺从本 MR 移除 `887cee21` 及其测试/helper 中的 NULL-symbol 行为改动（或与 !351 对齐后再决定）；③ 若仍保留 derived class，需在 commit message/描述里按 guidog 新口径更新并删除与现状矛盾的描述；④ 清除 R1 reflow；⑤ 解决 alpine build 失败或标明基线；⑥ 等 !351 合入后再 rebase 并重跑。

---

## 3. 我方参与的 open issue 最新维护者评论（World/Phosh）

枚举方式：`GET /projects/{16747,16763,21486,19269,22559}/issues?state=opened&updated_after=2026-12-01T00:00:00Z` + 逐 issue `notes`，筛选含 `xuqianhui1001` 评论的项；另查我方 authored open issue（phoc#438、phoc#437；phosh/pms/stevia/gmobile 无我方 authored open issue）。

| Issue | 状态/负责人 | 最新维护者评论（note id/时间） | 我方最新动作 | 风险/待办 |
|---|---|---|---|---|
| phosh#1165（!2018 Closes） | open（对方 Roshan-R） | guidog 2959715（2026-12-07T15:11:37Z）：“orientation-lock 真正含义=永不旋转；应扩 `PhoshRotationManagerMode` enum”；2959706 同 | 我方 2960275（12-08）已按扩 enum 改；MR 内 note 2975580（12-24）问 `suggestion-inhibited` 默认 A/B/C | **设计未闭环**：guidog 12-07 后无回复；MR 非 Draft 但默认策略未定；第三方 account1009 12-23 也向 guidog 提问 3 模式 |
| phosh#966 | open | guidog 2973971（2026-12-22T10:03:10Z）：“This can all be done via `.set_fullscreen()`。It's an app thing, not a shell/compositor thing.” | 我方 2973966（12-22）追问 immersive 状态 | 已获明确结论；我方无需回应，可作为“fullscreen 由 app 调 set_fullscreen”的上游口径 |
| phosh#1329 | open（valpackett） | guidog 2953848（2026-12-02T10:30:31Z）建议用 Debian/Mobian/BengalOS 基础；2953724 讲 tour/keyboard | 我方 2955276（12-03）已说明切换 Debian testing | 无未回应维护者意见；后续保持跟踪 |
| phosh#1320 | open（valpackett） | 最近维护者评论 2026-03（valpackett/guidog）；我方 2953714（12-02）报告 `iio-sensor-proxy` 热插拔后 `PhoshRotationManager` 停在 MODE_OFF | 无维护者回复我方 | **未闭环**：我方报告热插拔缺陷无人回应；phosh!2018 的 `has_accelerometer` 行为改动与 #1320 相关但 MR 未链接，建议在 issue/MR 交叉说明 |
| phoc#438（我方 authored） | open | guidog 2968452（2026-12-16T18:07:39Z）：“需要处理 rotation 和 mode 变化；likely need to split transactions per output；Phoc 是对的地方…” | 我方 2968796（12-17）汇报按建议重做并拆 per-output 事务；2968809 关联 !838 | 方向已给；但 !838 把“unmapped/destroyed 提前离开 + generation”额外行为混入，被 guidog 12-25 批 “one thing only” |
| phoc#437（我方 authored） | open | **无维护者评论**（notes 仅我方 2967058 关联 !829） | 协议讨论在 freedesktop `wayland-protocols#343`（Lane A 外，未核实） | 阻塞 !829：无 `xdg_`/`wp_` 与 per-surface/per-toplevel 结论 |
| pms#26（!418 Closes） | open（guidog authored） | guidog 2964976（12-13）面板定位/整体 reset/`>`；2969476（12-17）行显示应用名+comment；2971618（12-19）dialog 标题仍是 desktop id，“open MR 后再看” | 我方 2974774（12-23）宣布 Draft !418 | 待复审：guidog 12-19 后无回应；!418 面板 “Adaptive” 分组与 note 2964976 口径待确认（见 2.4 R5） |
| stevia#72（!350 Closes） | open（guidog authored，label 4. Newcomer） | issue 最近更新 2025-11-20（无新维护者评论）；讨论在 !350 | — | 同 !350 的设计未决（见 2.5） |
| stevia#57 | open（guidog authored） | 无维护者回复我方 2973691（2026-12-22，D-Bus completer 设计草案） | 设计草图已发 | 等维护者反馈；尚无 MR，非在途 MR 风险 |
| gmobile 项目 | — | 我方无 authored open issue、无 open MR；近期 open issue 1 项无我方评论；`World/Phosh/gmobile!131` 已 merged（2026-11-30） | — | 无在途项；`upstream/versions/upstream-watch.tsv:8` 记录 !131 merged 4865aa8d |

## 4. 未证实 / 边界说明

- `GNOME/gtk!10837`（我方 open MR，非 Draft）不在 Lane A 范围，未拉取 diff，**未证实**；全局枚举共 6 项，Lane A 仅 5 项。
- `wayland-protocols#343`（gitlab.freedesktop.org）不在 Lane A 范围，未拉取；phoc#437 的协议状态**未证实**。
- phoc!838 / phosh!2018 / phoc!829 / pms!418 / stevia!350 的“真机验证通过”均为 MR 描述自述，API 审计无法复核，**未证实**；phoc!838 描述还注明本地构建带 `-Dtests=false -Dxwayland=disabled`。
- phosh!2018 `asan-test` 失败 trace 是 `pthread_getattr_np` LSan 泄漏（`phosh --version`），怀疑为 libc/sanitizer 基线环境噪声，但未在 main 对照确认 → 归因**未证实**。
- pms!418 `cannot_be_merged_recheck` 的具体冲突文件未通过本地 rebase 确认（API 仅给出状态）→ **未证实**；已确认落后 main 36 commits 且 main 同期改过重叠文件。
- phoc!838 两个 alpine-edge build 失败的具体原因未逐行解析 trace（`allow_failure=true` 且日志较长）→ 归因**未证实**，仅确认 `failure_reason=script_failure`。
- gmobile 近期唯一 open issue 未含我方评论，未纳入细节审计（非我方参与）。
- API 原始响应仅临时落盘 `/tmp/audit/*.json`（未入库，非仓库文件）；本报告证据以 MR/note/job URL 与 note id 为准。

## 5. 优先级建议（不替代决策，仅排序）

1. **P0（可能立即招致同上 review 批评）**：
   - phoc!838：清 R1 三处 + 拆 commit 9311df36 + 回复/ resolve 2976364/2976365 + rebase main。
   - phosh!2018：拆 MR（至少拆出异步 Claim/Release 与既有模式语义改动）、清 R1、修 check-style、把 A/B/C 问题以更短文本再请确认并保持 Draft。
2. **P1（未闭环且停在旧代码/设计争议）**：
   - stevia!350：先收敛设计（derived class vs spring vs 自动宽屏）再动代码；移除无关 NULL-symbol commit；清 R1；resolve 5 线程。
   - phoc!829：落地 12-15 承诺的纯 gesture 重写并 resolve 6 线程，或明确等协议后关闭重开。
   - pms!418：修 format-check、rebase 36 commits 解决潜在冲突、就“面板 Adaptive 文案/启发式/返回按钮”向 guidog 确认后再请复审。
3. **P2（流程项）**：
   - 所有 MR 提升 `allow_failure=true` 失败 job 的可见性（至少在当前 MR 里说明失败原因/基线或修掉）；不要把 allow_failure 绿当全绿。
   - follow-up：在 #1320 与 phosh!2018 之间交叉引用；跟踪 pms#26 复审、stevia#57、phoc#437/#438。
