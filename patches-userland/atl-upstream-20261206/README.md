# patches-userland/atl-upstream-20261206 — ATL 上游化备料（lane ATL 第一轮，2026-12-06）

零外发轮：**只备料、查重、读贡献要求**；不 push、不开 issue/MR、不发邮件。
上游落点 = `gitlab.com/android_translation_layer/android_translation_layer`（pin `b87f0455f`）；
bionic_translation（pin `6253dec`）与 art_standalone（`381138f5`）本轮**无待发件**（理由见 `TASKS/next/T109.md` 台账）。

## 索引

| 目录 | 件 | 判定 | 状态 |
|---|---|---|---|
| `01-libandroid-input-accessors/` | 2 提交（`AKeyEvent_getAction`、`AInputEvent_getDeviceId`） | **该提** | 备好待发（同仓第 1 顺位） |
| `02-libandroid-vk-null-handles/` | 1 提交（空句柄校验） | **该提** | 备好待发（同仓第 2 顺位，分轮） |
| `03-opensles-doc-note/` | 3 行留言（不新开件） | **备而不投**（撞 `!246`） | 挂起 |

## 门禁（本轮每条都实跑，命令与读数在各子目录 README）

| 门 | 做法 | 结果 |
|---|---|---|
| 干净可应用 | `git archive b87f0455f` 出干净树 → `git apply --check` | 3/3 patches OK |
| 内容可信 | 补丁产物 `diff` 对 `~/.local/atl-20261205-patched`（跑过 5/5 矩阵的前缀） | 逐字节 IDENTICAL |
| 上游 CI lint | **CI 同版本** `clang-format 22.1.0-rc3`（从 `android_translation_layer/clang-format` 的 `atl_changes` 工件下载）+ 仓内 `src/.clang-format`，`-Werror --dry-run` | CLEAN（baseline 也 CLEAN，证明零噪声） |
| 查重 | 公开只读 API，`state=all`；issues 127 + MR 367 全量落盘后本地 grep（含 description）+ `search=` 定向 | 见下 |
| 贡献要求 | `CONTRIBUTING*` / `.gitlab/` 模板 / README 贡献段 / commit 惯例 / CI 规则 | 见下 |

## 上游贡献要求（逐字摘）

- **无 `CONTRIBUTING*`、无 `.gitlab/` 模板**：ATL 根树只有 `.gitlab-ci.yml`（`.gitlab` 路径 API 返回 404）；bionic_translation 根树亦无。
- **README 贡献段（`README.md` §Contribute）**：
  > "If you want to contribute, and find the codebase overwhelming, don't hesitate to open an issue so we can help you out and possibly write more documentation."
  并且
  > "The workflow is basically to see where it fails (usually a Class or Method was not found) and to create stubs which sufficiently satisfy the app so that it continues trying to launch."
  ⇒ 明确背书「缺什么补 stub」的 PR 形态，与本轮两件同型。
- **硬门 = CI lint（只对 MR 跑）**，`.gitlab-ci.yml`：
  > `- find src/ -type f -exec clang_format_artifact/build/bin/clang-format -Werror --dry-run {} +`
- **commit 惯例**（抽查两仓各最近 6 条）：`<subsystem>: <祈使句>`，正文 1–5 行讲「为什么 + 实测」，**无 `Signed-off-by`/DCO 痕迹** ⇒ 本系列不带 SOB，只带 `Assisted-by:`。
- **AI 披露有先例**（bionic_translation `!28` 描述）：
  > "Developed with the help of an AI assistant (Claude); the change was reviewed, built and tested on real app paths. The commit carries a `Co-Authored-By: Claude` trailer."
  ⇒ 披露放在 commit trailer + MR 描述各一行，不写免责长段。
- **issue 形态先例**（bionic `#5`/`#6`）：`Missing symbol: __strncat_chk` / `Missing symbol: __register_atfork` ⇒ 若某条最终只能报不能改，用这个标题形状。

## 查重读数（`state=all`，2026-12-06）

| 关键词 | issues（127 条） | MR（367 条） | 结论 |
|---|---|---|---|
| `AKeyEvent` | 0 | 0 | 无撞车 |
| `AInputEvent` | 0 | 0 | 无撞车 |
| `getDeviceId` | 0 | 0 | 无撞车 |
| `vkCreateAndroidSurfaceKHR` | 0 | 0 | 无撞车 |
| `Vulkan` | !2（closed 2024，构建失败，无关） | !334 / !60（触摸事件、SkArea→GskCanvas，均不动 surface 创建） | 无撞车 |
| `libOpenSLES` | !75（opened 2025-10-28，共享库加载报错） | **!246（opened 2026-03-01，「Trying to improve Build.md」）** | **文档面撞车 ⇒ 03 不新开件** |
| `pthread` / mutex（bionic，8 issues + 30 MR 全量） | **#7 `pthread wrapper cleanup`（opened）** | **!28 `libpthread: check the glibc object pointer without mincore()`（opened）**、!25 Draft | 我们的 r22 启发式撞车 ⇒ 不提 |

> 取不到的：`search=` 定向查询在第 ~30 次调用后触发未认证限流（`Rate limit exceeded`，HTTP 429）；
> 上述读数取自**先落盘的全量列表**（issues 与 MR 两处均为 `state=all` 全页）本地 grep（title + description），等效且更全。

## 发送口径（2026-12-06 新授权）

ATL 上游 = **默认允许、发完报备**（`.pi/AGENT-OPS.md` §7）；**本轮仍不发**（等父代理复核草案）。
下一轮发放计划见 `reports/atl-upstream-r36-20261206.md` §4「批准后怎么发」：同仓每轮 ≤1 条 ⇒ 第 1 条 = 01，第 2 条 = 02。
