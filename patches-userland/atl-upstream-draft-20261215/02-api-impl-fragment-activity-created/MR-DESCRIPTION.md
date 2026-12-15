# MR 描述 — 02 `FragmentTransaction: defer onActivityCreated to Activity.onPostCreate`

> **状态：未外发（草案）**。投递入口 = 本目录 `SEND.sh`（默认 dry-run；加 `--yes` 才推分支 + 开 MR）。
> 粘贴正文 = 下方 `PASTE-BEGIN` … `PASTE-END` 之间的逐字文本，实测 **13 行 / 1191 字符**
> （`upstream-pr-etiquette` 硬线：≤30 行、≤1200 字符）。`PASTE-END` 之后是**投前核查记录，不上 MR**。

---PASTE-BEGIN---
`androidx.core.app.ComponentActivity.onCreate` injects a `ReportFragment` and commits a transaction; ATL runs `Fragment.onActivityCreated()` inside `FragmentTransaction.commit()`, so `ReportFragment` immediately moves the app's `LifecycleRegistry` to `CREATED`, and `performRestore()` then throws `IllegalStateException: Restarter must be created only during owner's initialization stage`.

AOSP dispatches activity-created after `onCreate` returns (`FragmentManager.dispatchActivityCreated()`). Do the same in `Activity.onPostCreate()` and drop the call from `addFragment()`; `onStart`/`onResume` already moved there in 3f05cce.

Measured on b87f0455f with `views_widgets_samples_flower_finder`:

- before: `4-framework`, `IllegalStateException: Restarter ...`, `LifecycleRegistry` pushed to `CREATED` during `commit()`;
- after: `5-window / ran_ok`, window `RecyclerView Sample`, events `INITIALIZED@postCreated -> STARTED@postStarted -> RESUMED@postResumed`;
- `demo_app`, `gles3jni`, `sample_sdl2_app`, `ndk_sample_endless_tunnel`, `spic-v1.4.0` keep their verdicts.

It then stops on an unrelated `Resources$NotFoundException` (resource qualifiers).

Assisted-by: pi coding agent (LLM)
---PASTE-END---

## 投前核查记录（不外发；投递前逐条复核）

### 1. 贡献要求（目标仓原文，读于 `master@2db81583`，`out/atl-upstream-r109-20261215/clean`）

- 根树**无 `CONTRIBUTING*`、无 `.gitlab/` 目录/模板**（同 01 的核查，`git ls-tree` 只命中 `.gitlab-ci.yml`）。
- `doc/CodeStyle.md` 原文摘：
  > "#### clang-format rules ... You can get a static binary of clang-format with our patches here:
  > https://gitlab.com/android_translation_layer/clang-format/-/artifacts."
  > "- aim for ~100 columns" / "omit blocks for if/for etc IF AND ONLY IF every single branch contains a single statement"
  > "clang-format can be applied on an entire folder with `find src/ -type f -exec /path/to/bin/clang-format -i {} +`"
- `README.md` §Contribute / `doc/QuickHelp.md` 原文摘同 01（「create stubs which sufficiently satisfy the app」「adding support for the missing APIs」）。
- **硬门 = `.gitlab-ci.yml` 的 `lint` 作业**（只对 MR 跑）：
  `find src/ -type f -exec clang_format_artifact/build/bin/clang-format -Werror --dry-run {} +`
- commit 惯例：最近 20 条上游 commit `Signed-off-by` 计数 **0** ⇒ 不加 SOB；subject `<subsystem>: <祈使句>`
  （本件 `FragmentTransaction:`，与上游 `3f05cce FragmentTransaction: don't start the Fragment immediately` 同形）。

### 2. 查重（`state=all`，含 closed；全量落盘后本地 grep）

```bash
python3 out/atl-upstream-r109-20261215/dedup_fetch.py
```

分母（2026-12-15 现取）：ATL **issues 130（1..130）+ MRs 374（1..374）**；bionic issues 8 + MRs 30。

| 正则 | ATL issues | ATL MRs | 命中明细 |
|---|---|---|---|
| `FragmentTransaction` | **0** | **0** | — |
| `onActivityCreated` | **0** | **0** | — |
| `onPostCreate` | 2 | 1 | `#93`(closed)/`#82`(closed)/`!292`(merged) —— 都是 `View.canResolveLayoutDirection`，无关 |
| `LifecycleRegistry\|Restarter\|androidx\.lifecycle` | 2 | 0 | `#89`(opened, DateTimeFormatterBuilder)、`#84`(opened, Kotatsu 启动失败) —— 均非本机制 |
| bionic 两表 | 0 | 0 | 无命中 |

⇒ 无撞车；**本件无对应 issue**（上游 README §Contribute 直接背书「失败点 → 补桩/修」的 MR 形态，!374 之外的先例也有）；
若维护者要求先开 issue，可按 01 的格式补开并在 MR 首行写 `Refs #NNN`。

### 3. 为什么是「把 `onActivityCreated` 交给宿主 Activity」

- 上游已经把同一类「commit 现场同步派发」的 `onStart`/`onResume` 删掉（`3f05cce FragmentTransaction: don't start the Fragment immediately`，
  理由 = 「called from Activity.onStart()/onResume() already」（WhatsApp 崩））⇒ 本件是同一原则剩下的最后一格。
- `src/api-impl-jni/app/android_app_Activity.c:199-213`（`master@2db81583`）：`activity_start()` 顺序 =
  `J__Activity__onCreate` → `J__Activity__dispatchActivityPostCreated` → `J__Activity__onPostCreate`
  ⇒ `onPostCreate` 就是「`onCreate` 返回之后」的宿主派发点。
- 上游全仓 `onActivityCreated` 调用点只剩 `FragmentTransaction.java:83` 一处（本补丁后为 0 处），
  新落点 `Activity.onPostCreate()` 是 AOSP `FragmentManager.dispatchActivityCreated()` 的等价位置。

### 4. AI 辅助披露 + 可复现证据

- commit message 正文首段：`AI assistance: drafted with an AI assistant; reviewed, measured and decided by the author.`
- MR 描述末行：`Assisted-by: pi coding agent (LLM)`。
- 证据 = 本仓已落盘 A/B（pin `b87f0455f`，`reports/atl-pilinara-r71-20261209.md` §1.1–§1.5、`reports/atl-gap-r74-20261210.md` §3）。
  MR 描述只写读数，不写本机路径/机型。

### 5. 门读数（原始日志在 `reports/artifacts/atl-r109-20261215-upstream/`）

| 门 | 读数 | 原始日志 |
|---|---|---|
| 基线 sha（固定） | `2db81583224fa23503ef38ada9dcc25340a5652a`（上游 `master`，2026-12-15 `git ls-remote` 现查仍是它） | — |
| 干净树 `git apply --check -v` | **rc=0** | `03-git-apply-check.log` |
| `git am --3way`（2 枚草案连打） | rc=0 | `04-lint-clang-format.log` |
| CI 同版本 clang-format | `22.1.0-rc3`；`-Werror --dry-run` 对改后 2 个 Java 文件与全仓 `find src/` 均 **rc=0**（两次改动无 clang-format 噪声） | `04-lint-clang-format.log` |
| 与 r71 实测语义一致 | 本件 = r71 交付补丁的**语义部分**（去诊断探针）；r71 的 `FragmentTransaction` 另删了 `onStart/onResume`，上游 `3f05cce` 已删 ⇒ 本件只剩 `onActivityCreated` 一格 | `patches-userland/atl-r71-20261209/0001-fragment-lifecycle-dispatch-defer.patch` |
