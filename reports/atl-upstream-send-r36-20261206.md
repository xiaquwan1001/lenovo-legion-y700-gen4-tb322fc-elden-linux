# ATL 上游化第 1 单实发：MR !368（`libandroid` 两枚输入访问器）— 2026-12-06 第三十六轮

## 0. 结论行

**已实发并过 CI**：`android_translation_layer` **MR !368 `opened`**，`libandroid-input-accessors` → `master`，
`sha 403c0cfb`，**pipeline `3160346601` = success**（= `.gitlab-ci.yml` 的 `lint` 作业：`clang-format -Werror --dry-run` 全 `src/`）。
按用户 2026-12-06 口径「默认允许、发完报备」，本文件即报备。

- MR：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/368
- 分支（我方 fork）：`xiaquwan1001/android_translation_layer` @ `libandroid-input-accessors`（`403c0cfb`，2 提交）
- 内容 = `patches-userland/atl-upstream-20261206/01-libandroid-input-accessors/000{1,2}`（`AKeyEvent_getAction`、`AInputEvent_getDeviceId`）

## 1. 发前必做三件的读数（用户口径，逐条可查）

**(1) 贡献要求（逐字读过，摘原文）**
- 该仓**没有** `CONTRIBUTING*`（`repository/tree?ref=master` 实测只有 `doc/`、`README.md` 等）。
- `README.md` §Contribute（第 83–93 行）原文要点：*"The workflow is basically to see where it fails (usually a Class or Method was not found) and to create stubs which sufficiently satisfy the app so that it continues trying to launch."* ⇒ 本单正是这一类（缺 accessor 的 stub），落点对。
- `.gitlab-ci.yml` 的硬门 = `lint` 作业，仅 MR 触发：用 `android_translation_layer/clang-format` 的 `atl_changes` 工件 `find src/ -exec clang-format -Werror --dry-run {} +`。⇒ 已用**同版本二进制**（`22.1.0-rc3`）本地跑过 `CLEAN`，实发后 CI 也绿。
- 无 DCO/Signed-off-by 要求（CI 无相关作业、`README`/`doc` 无此约定）；按惯例附 `Assisted-by:` 披露行。

**(2) 查重（含 closed）**
- 全量落盘本地 grep：issues **127** 条 + MR **367** 条（`state=all`，分页取尽）；`AKeyEvent` / `AInputEvent` / `getDeviceId` = **0** 命中。
- 定向 `search=` 在 ~30 次调用后遇未认证限流（HTTP 429）⇒ 用全量落盘替代（同一 `state=all` 口径，已记「不是同一工具口径」）。

**(3) AI 披露 + 可复现证据**
- 描述末行 `Assisted-by: pi coding agent (LLM)`；证据段给 `nm -D --undefined-only libgame.so` 的逐字输出 + `linker.c:1824/:1828/:1875/:2929` 行号。

## 2. 父代理自己复跑过的步骤（不看子代理自述）

| 步骤 | 命令 | 结果 |
|---|---|---|
| 补丁可应用 | `git worktree add --detach /tmp/atl-mr1 b87f0455f` + `git apply --check` ×2 | 两枚 **OK** |
| 落提交 | `git am` 两枚 | `179a2c9`、`403c0cf` 在 pin 之上 |
| 建 fork | `POST /projects/23475119/fork` | `xiaquwan1001/android_translation_layer` id `89936235`，`import_status finished` |
| 推分支 | `git push fork HEAD:refs/heads/libandroid-input-accessors` | `push_rc=0`，`ls-remote` 命中 `403c0cfb` |
| 建 MR | `POST /projects/89936235/merge_requests`（`target_project_id=23475119`） | **!368**（注：从目标仓发起会 403，必须从 fork 侧发起 —— 记一条坑） |
| CI | `GET /projects/23475119/merge_requests/368/pipelines` | `3160346601` **success** |

## 3. 坑（下一单直接用）

1. **MR 必须从 fork 侧的 API 发起**：`POST /projects/<upstream>/merge_requests` 带 `source_project_id` ⇒ `403 Forbidden`；
   改 `POST /projects/<fork>/merge_requests` 带 `target_project_id` ⇒ 200。
2. **fork 建完要轮询 `import_status`**（本例 1 次 poll 即 `finished`）；未 finished 时推送会 404。
3. GitLab 未认证 `search=` 很快 429（≈30 次/轮）⇒ 查重改成「全量列表落盘 + 本地 grep」，一次取尽、可复查。

## 4. 下一单（按「同仓每轮 ≤1 条」纪律排到下一轮）

`patches-userland/atl-upstream-20261206/02-libandroid-vk-null-handles/`（`bionic_vkCreateAndroidSurfaceKHR` 遇 NULL 原生句柄不校验 ⇒ 驱动段 `XGetWindowAttributes` SIGSEGV `fault addr 0x968`）。
发前要做的两件：① 重跑一次 `state=all` 查重（≤10 次 API 调用，避开 429）；② **父代理要裁一条策略**：拒绝（`VK_ERROR_INITIALIZATION_FAILED`，草案现写法）还是默认建 X11 子窗 —— 两者上游都有先例，草案选「拒绝」是因为改动最小且与同函数已有的「未知 GDK 后端就拒」同形。

## 5. 回退

- 关 MR / 删分支：`DELETE /projects/23475119/merge_requests/368`（无写上游仓的能力，不会污染 master）；fork 保留（下一单复用）。
- 临时件已清：`/tmp/atl-mr1` worktree、`/tmp/.gltok`（token 文件，**不落仓**）。

## 6. 追加：第 2 单也实发（用户裁定「选拒绝」后，2026-12-06 19:2x）

- **MR !369**：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/369
  `libandroid: refuse a Vulkan surface without native handles`，分支 `libandroid-vk-null-handles` → `master`，
  `sha 0763f77b`、`changes_count 1`（`src/libandroid/native_window.c` **+6 行**），**pipeline `3160357257` = success**。
- **用户裁定**：走「拒绝」路线（`VK_ERROR_INITIALIZATION_FAILED`），不默认建 X11 子窗。为此在描述里补了一段口径：
  *"Refuse rather than create a sub-surface: keeping the change local to this function matches how it already handles an unknown GDK backend, and a caller that does want a real surface creates one through `ANativeWindow_fromSurface()` / `ATL_DIRECT_EGL=1` anyway."*
- 父代理复跑：`git apply --check` OK → `git am`（`0763f77`）→ push → `POST /projects/89936235/merge_requests`（带 `target_project_id`，即 `!368` 记的那条坑）→ **!369 opened** → pipeline success。
- 两单关系：同一 pin `b87f0455f` 的两个独立分支，**不同文件、不同关注点**（输入访问器 / Vulkan 空句柄），都不是同一系列的再版；`!368` 绿后未改动。
- 查重（发前重跑）：`vkCreateAndroidSurfaceKHR` 在 `state=all` 的 issues 与 MR 全量落盘里 **0 命中**（`Vulkan` 相关的 !2/!334/!60 均不碰此处）。
