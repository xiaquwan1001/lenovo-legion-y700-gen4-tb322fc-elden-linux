# ATL 上游化草案 · 第109轮 lane B（2026-12-15）

> 角色 = r109 lane B `ATL-UPSTREAM-DRAFT`（草案，**不外发**）。
> 写面：`patches-userland/atl-upstream-draft-20261215/**`（新）、`out/atl-upstream-r109-20261215/**`（新）、本文件、
> `reports/artifacts/atl-r109-20261215-upstream/**`、`reports/artifacts/r109/ATL-UPSTREAM-DRAFT/receipt.md`。
> **零外发**：未 push 分支、未创建 MR/issue、未评论、未发邮件；未 `git commit`；未写 `TASKS/**` / `INDEX.md` / `versions/**` /
> 既有 `patches-userland/atl-*` 目录。外部命令全套 `timeout -k`。

## 0. 一屏结论

| 项 | 读数 |
|---|---|
| 在飞 4 MR + 2 issue 现查（2026-12-15 14:41 +0800 = 06:41 UTC） | `!368` opened（维护者 2026-12-07 评论 1 + 我们 2026-12-08 回复 1，**之后无新回复**）；`!369` opened、**`need_rebase`**、0 评论；`!373` opened/`mergeable`/pipeline success、唯一 note = 系统 note（**无维护者新回复**）；`!374` opened/`mergeable`/pipeline success、0 评论；`#129` 0 评论；`#130` 1 条系统 note（mentioned in !374） |
| 14 个 `patches-userland/atl-*` 目录判词 | 已上游化/已发 **7**；本轮草案 **2**（`atl-openxr-failfast-20261212`、`atl-r71-20261209` 语义部分）；暂缓 **1**（`atl-r74-20261210/0002`，上游 `Build.java` 有反对口径注释，建议 issue 先问）；不提 **4**（r22 pthread、r25 诊断、opensles-audio、openxr-forge）；本地工具/探针 **1**（`atl-webview-20261215`）—— 逐件表见 §2 |
| 草案包 | `patches-userland/atl-upstream-draft-20261215/`：**2 件**（01 `#129` OpenXR NULL guard；02 `FragmentTransaction` onActivityCreated 延后派发），各含 `format-patch` 补丁 + `README.md` + `MR-DESCRIPTION.md` + `SEND.sh` |
| 门读数 | `git apply --check` **2/2 rc=0**；`git am --3way` rc=0；CI 同版本 `clang-format 22.1.0-rc3 -Werror --dry-run`（改后文件 + 全仓 `find src/`）**rc=0**；`gcc -fsyntax-only` rc=0；`SEND.sh` dry-run rc=0 |
| 一键投递入口 | `bash patches-userland/atl-upstream-draft-20261215/<件>/SEND.sh --yes`（默认 dry-run；**本 lane 未跑 `--yes`**） |

---

## 1. 在飞 MR / issue 现查读数（只读 API，全量落盘后本地 grep）

```bash
python3 out/atl-upstream-r109-20261215/fetch_inflight.py   # 18 个只读 GET，raw JSON 落同目录
# = glab api --hostname gitlab.com projects/23475119/merge_requests/{368,369,373,374}
#   + 各自 /notes?per_page=100&sort=asc 与 /pipelines?per_page=20
#   + issues/{129,130} 与 /notes + merge_requests?state=opened&order_by=updated_at + issues?state=all&order_by=updated_at
```
日志：`reports/artifacts/atl-r109-20261215-upstream/01-fetch-inflight.log`（`all ok`，0 失败）。
raw：`out/atl-upstream-r109-20261215/{mr368,mr369,mr373,mr374}.json`、`*-notes.json`、`*-pipelines.json`、`issue129.json`、`issue130.json`、`issue{129,130}-notes.json`、`mrs-opened-updated.json`、`issues-updated-top.json`。

| 件 | state | sha | created_at (UTC) | updated_at (UTC) | merge 态 | changes | notes | notes 作者 | 最新 pipeline | 新回复？ |
|---|---|---|---|---|---|---|---|---|---|---|
| `!368` `libandroid-input-accessors` | opened | `403c0cfb` | 2026-12-06T11:13:23Z | 2026-12-08T01:05:04Z | `unchecked`、无冲突 | 1 | **2** | `Mis012`(2026-12-07T18:43:23Z)、`xiaquwan1001`(2026-12-08T01:05:04Z) | `3160346601` success (2026-12-06) | **无**（最后一次活动 = 我们 2026-12-08 的回帖 `4421398970`） |
| `!369` `libandroid-vk-null-handles` | opened | `0763f77b` | 2026-12-06T11:19:32Z | 2026-12-06T11:19:34Z | **`need_rebase`**、无冲突 | 1 | 0 | — | `3160357257` success (2026-12-06) | **无**（上游 master 已从 `b87f0455` 前进到 `2db81583` ⇒ 需 rebase，本轮不动） |
| `!373` `fix/queueinput-offset-size` | opened | `53bfa02c` | 2026-12-14T14:35:07Z | 2026-12-14T14:36:39Z | `mergeable`、无冲突 | 1 | 1 | `xiaquwan1001`（**system note** `4478247900`「added 9 commits」） | `3196584350` success (sha `53bfa02c`)；另 `3196573304` success | **无**（维护者评论 0 条） |
| `!374` `fix/compose-missing-stubs` | opened | `a8d32560` | 2026-12-15T02:04:42Z | 2026-12-15T02:04:45Z | `mergeable`、无冲突 | 2 | 0 | — | `3199700360` success (2026-12-15T02:04:44Z) | **无**（0 评论） |
| `#129` `xr_lazy_call() jumps to NULL …` | opened | — | 2026-12-13T15:22:14Z | 2026-12-13T15:22:14Z | — | — | 0 | — | — | **无**（0 评论） |
| `#130` `missing ViewGroup.setTransitionGroup …` | opened | — | 2026-12-13T15:23:59Z | 2026-12-13T15:23:59Z | — | — | 1 | `xiaquwan1001`（**system note** `4484760986`「mentioned in merge request !374」） | — | **无** |

（`notes` 列 = `/notes` 端点列表条数；`!373` 那 1 条是系统 note，故 raw `user_notes_count=0`；`!368` 的 `user_notes_count=2` 与列表一致。）

旁证（同一次现查）：opened MR 共 35 条，最近新增的外部 MR = `!330`/`!333`（jlucfarias，2026-12-14）与 `!359`（yourilima，2026-12-14，WebView JS），
与我们的件无冲突；issues 最近更新 = `#130`/`#129`（我们）与前一条 `#128`(closed)。

**结论**：4 个在飞 MR 与 2 个 issue **均无维护者新回复** ⇒ 无需回帖/改分支；`!369` 是唯一状态变化（`need_rebase`，等维护者有动作再 rebase）。

---

## 2. 14 个 `patches-userland/atl-*` 目录逐件判词表

判词 = **该提**（上游缺 API / 上游 bug） / **已发**（已上游化在飞） / **不提**（本地夹具 / 诊断 / 已被覆盖 / 撞车） / **暂缓**（方向与上游现行口径冲突，先问）。

| # | 目录 | 实际件（现查 `ls`） | 判词 | 理由 | 指针 |
|---|---|---|---|---|---|
| 1 | `atl-20261205/` | `0001-AKeyEvent_getAction`、`0002-AInputEvent_getDeviceId` | **已发** | 在飞 **`!368`**（opened；维护者 Mis012 2026-12-07 已评，我们 2026-12-08 回帖；无新回复）⇒ 不重复推 | §1；`patches-userland/atl-upstream-20261206/01-*` |
| 2 | `atl-20261205-r22/` | `pthread_wrapper` 非法 mutex 早拒（EINVAL） | **不提** | 只改死法不改寿命（`atl_rc=10` 仍在）；**撞车** bionic `!28`（opened，替换 `IS_MAPPED` 全套指针判定）+ `#7`（pthread wrapper cleanup） | T109 台账行 4；`archive/2026-12-21-old-reports/atl-pthread-0xd8-20261205.md` |
| 3 | `atl-gap-r69-20261209/` | `ViewGroup.setTransitionGroup` 桩 + 两枚本地 jar 产物 | **已发** | 桩已并进 **`!374`**（compose stubs）与 `#130`；两枚 jar（`hax-patched.jar`/`api-impl-dex.jar`）是本地构建产物，不提 | `patches-userland/atl-upstream-20261215-compose-stubs/` |
| 4 | `atl-gap-r86-20261212/` | `install.sh` + 3 个 `cfg.d`（jsoncpp `.so.25`、openxr loader soname、zlib） | **不提** | 本地部署夹具：宿主/前缀 soname 差异的 `cfg.d` 映射与符号链，`cfg.d` 机制本身是上游的；非上游 bug/缺 API | `patches-userland/atl-gap-r86-20261212/install.sh:1-36` |
| 5 | `atl-opensles-audio-20261205/` | OpenSLES shim（53 KB diff + C 快照） | **不提** | 已被上游现成 `libopensles-standalone` 覆盖（本地改走 `atl-opensles-install.sh` 装真库）；文档面**撞** `!246`（Trying to improve Build.md，opened） | T109 台账行 6；`scripts/atl-opensles-install.sh` |
| 6 | `atl-openxr-failfast-20261212/` | `xr_lazy_call` NULL 校验 + `xrGetInstanceProperties` 早返 | **该提（本轮草案 01）** | 上游 bug：无 OpenXR loader 时每个 XR 入口跳地址 0；本账号 issue **`#129`** 已开且 0 评论，上游 master `native_window.c:501-508` 仍未修；MR 可 `Closes #129` | `patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/` |
| 7 | `atl-openxr-forge-20261213/` | 伪造 `xrCreateInstance`/`xrGetOpenGLESGraphicsRequirementsKHR` 成功 | **不提** | 诊断/取证桩（补丁注释自标 `r96 probe (fork-local, not for upstream)`）；`#129` 正文亦写 `non-upstream-worthy` | `patches-userland/atl-openxr-forge-20261213/0001-*.patch:1-12`；`reports/atl-forge-r96-20261213.md` |
| 8 | `atl-r25-20261205/` | `ATL_INPUT_TRACE` 诊断日志补丁 | **不提** | 一次性取证桩（结论 = 输入链路本来是对的）；其内两枚访问器补丁 = 件 1（已发 `!368`），不重复 | `archive/2026-12-21-old-reports/atl-input-r25-20261205.md` |
| 9 | `atl-r71-20261209/` | 交付：`0001-fragment-lifecycle-dispatch-defer`（含探针）；`diagnostic/`：Flutter JNI 诊断桩 | **该提（本轮草案 02，去掉探针的语义部分）** | 上游 bug：`commit()` 现场同步 `onActivityCreated` ⇒ androidx `Restarter` `IllegalStateException`；上游 `3f05cce` 已删同类 `onStart`/`onResume`，剩 `FragmentTransaction.java:83` 这一格；`diagnostic/` 不提（一次性诊断桩） | `patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/` |
| 10 | `atl-r74-20261210/` | `0001-windowinsets-inset-stub`；`0002-resources-sdk-from-targetSdk` | `0001` **已发**（`!374`）；`0002` **暂缓（建议 issue 先问，不作本轮 MR）** | `0002` 是真实上游 bug（资源限定符 `-vNN` 用 minSdk 匹配 ⇒ `Resources$NotFoundException`，证据：flower_finder colors 1→619、异常 8→0），**但**上游 `Build.java:144` 有维护者注释「`!!! forcing a RESOURCES_SDK_INT value different from SDK_INT can cause issues, including crashes`」⇒ 直接提改默认值大概率被质疑，下一轮先以 issue 形态问口径 | `reports/atl-gap-r74-20261210.md` §2/§3；`out/atl-upstream-r109-20261215/clean/src/api-impl/android/os/Build.java:144` |
| 11 | `atl-upstream-20261206/` | `01`（输入访问器）、`02`（VK 空句柄）、`03`（OpenSLES doc 留言，备而不投） | **已发**（01→`!368`、02→`!369`）；`03` **不提**（撞 `!246`） | 读数见 §1：`!369` 现 `need_rebase`（master 前进），等维护者动作再 rebase；`03` 维持挂起 | §1；`patches-userland/atl-upstream-20261206/README.md` |
| 12 | `atl-upstream-20261214-queueinput-offset-size/` | `0001-media-…queueinputbuffer-offset-and-size` + `SENT.md` | **已发**（`!373`） | opened / `mergeable` / pipeline `3196584350` success；notes 仅 1 条系统 note（无维护者回复）⇒ 无动作 | §1；`patches-userland/atl-upstream-20261214-queueinput-offset-size/SENT.md` |
| 13 | `atl-upstream-20261215-compose-stubs/` | `0001-api-impl-add-…setTransitionGroup-and-…inset-stubs` + `SENT.md` | **已发**（`!374`） | opened / `mergeable` / pipeline `3199700360` success / 0 评论；关闭目标 `#130` | §1；`patches-userland/atl-upstream-20261215-compose-stubs/SENT.md` |
| 14 | `atl-webview-20261215/` | WebView 双档判据探针（`probe/`） | **不提** | 本地判据探针/语料（T105 决策⑤ 的兑现），非上游补丁；与上游在飞 `!359`（yourilima，WebView JS）无关、不撞车 | `patches-userland/atl-webview-20261215/README.md`；`scripts/atl-webview.sh` |

### 2.1 脚本侧下游补丁（`scripts/atl-*.sh`，现查 17 枚 + 2 枚非 `atl-` 相关，2026-12-15）

| 脚本 | 性质 | 判词 | 理由 |
|---|---|---|---|
| `scripts/atl-p0-build.sh`（`:146-178 apply_local_atl_patches`） | 构建链：自动 `git apply patches-userland/atl-*/*.patch` | **不提** | 本仓构建机制，上游无对应面 |
| `scripts/atl-sandbox.sh`（cfg.d 真库探测 / `LD_PRELOAD` 兜底 / `OPENSLES_MODE=auto` / bwrap 沙箱） | 本地夹具（bwrap + vscreen profile） | **不提** | 上游无隔离层，属本机部署策略（T109 行 7/8） |
| `scripts/atl-run.sh`（`Gdk-WARNING` 过滤、六类归因、`vscreen` 断言） | 本地判据/归因夹具 | **不提** | 判据口径（`PITFALLS #838/#839`），非上游缺陷（T109 行 9） |
| `scripts/atl-opensles-shim.sh` / `scripts/atl-opensles-install.sh` | OpenSLES shim + 真库安装器 | **不提** | shim 已被真库替代；安装器 = 下游部署（T109 行 6/7） |
| `scripts/atl-api-impl-patch.sh` | 本地重编器（`javac → jar → dx` 进前缀） | **不提** | 本地构建工具 |
| `scripts/atl-wrap-repro.sh` | 静态缺符号差集生成器 | **不提** | 证据生成器（可作 issue 附件） |
| `scripts/atl-desktop.sh` / `atl-sandbox-tmpdir.sh` / `atl-func-mediacodec.sh` / `atl-webview.sh` / `atl-audio-*.sh` / `atl-gles-surface.sh` / `atl-vulkan-wsi.sh` / `atl-pthread-probe.sh` / `atl-sandbox-matrix.sh` | 判据/矩阵/探针 | **不提** | 本地验收夹具与证据生成，不是上游补丁 |

⇒ 脚本侧**没有**新的「该提」件；新出现的行为级上游缺陷都已在 §2 目录表覆盖。

---

## 3. 草案包（`patches-userland/atl-upstream-draft-20261215/`）

```
patches-userland/atl-upstream-draft-20261215/
├── README.md                                        ← 索引：状态未外发 / 门读数 / 投递步骤
├── 01-libandroid-openxr-null-guards/
│   ├── 0001-libandroid-fail-cleanly-when-no-openxr-runtime-is-present.patch   (2.5 KB; 1 文件 +14 行)
│   ├── README.md
│   ├── MR-DESCRIPTION.md                            ← PASTE 块 15 行 / 1193 字符 + 投前核查记录
│   └── SEND.sh                                      ← 默认 dry-run；--yes 才 push+MR
└── 02-api-impl-fragment-activity-created/
    ├── 0001-FragmentTransaction-defer-onActivityCreated-to-Activity-onPostCreate.patch  (2.5 KB; 2 文件 +5/−1)
    ├── README.md
    ├── MR-DESCRIPTION.md                            ← PASTE 块 13 行 / 1191 字符 + 投前核查记录
    └── SEND.sh
```

**固定基线（两件共用）**：上游 `master` = `2db81583224fa23503ef38ada9dcc25340a5652a`（2026-12-15 `git ls-remote` 现查仍是它；
`out/atl-upstream-r109-20261215/work` 浅克隆 / `clean` 干净树也停在此 sha）。
上游 commit 惯例现查（clone，最近 20 条）：`Signed-off-by` 计数 **0** ⇒ 不带 SOB；subject `Subsystem: imperative`。

### 3.1 件 01 — `libandroid: fail cleanly when no OpenXR runtime is present`

- 来源：`atl-openxr-failfast-20261212`（r87，已在 `b87f0455f` 上 A/B）→ 重新生成在 `2db81583` 上（该文件在两 sha 间**逐字节相同**，`diff -u` 空）。
- commit `610c527a…`（`format-patch`，author/date 固定）；改动 `src/libandroid/native_window.c`：`xr_lazy_call()` 加 `dlopen`/`dlsym` NULL 分支返回
  `XR_ERROR_RUNTIME_UNAVAILABLE` / `XR_ERROR_FUNCTION_UNSUPPORTED`（成功路径不动）+ `bionic_xrGetInstanceProperties()` 失败时早返。
- 与 r87 实测树差异：**只差 1 行注释 + 1 处多余 `(xr_func)` cast**（`06-diff-vs-r87-tested-tree.log`）。
- 关联 issue `#129`：MR 首行 `Closes #129.`；查重 `xr_lazy_call` issues 2（`#129` + `#55` closed 无关）/ MRs **0**。
- MR 描述正文 15 行 / 1193 字符（≤30 行 / ≤1200 字符硬线）。

### 3.2 件 02 — `FragmentTransaction: defer onActivityCreated to Activity.onPostCreate`

- 来源：`atl-r71-20261209/0001`（r71 交付补丁）的**语义部分**（去掉 `ATL_LIFECYCLE_PROBE` 诊断探针；r71 另删的 `onStart`/`onResume` 已由上游 `3f05cce` 删掉）。
- commit `79c13cdb…`；改动 `Activity.java`（`onPostCreate()` 里 `fragment.onActivityCreated(savedInstanceState)` 循环）+ `FragmentTransaction.java`（`addFragment()` 删 `fragment.onActivityCreated(null)`）。
- 依据：`src/api-impl-jni/app/android_app_Activity.c:199-213` 的调用顺序 `onCreate → dispatchActivityPostCreated → onPostCreate`；上游全仓 `onActivityCreated` 调用点改后 0 处。
- 查重：`FragmentTransaction` 0/0、`onActivityCreated` 0/0；`onPostCreate` 命中 `#93`/`#82`/`!292` 均无关；`LifecycleRegistry|Restarter` issues 2（`#89`/`#84`）均无关。
- MR 描述正文 13 行 / 1191 字符；**无关联 issue**（上游 README §Contribute 直接背书该 MR 形态）。

### 3.3 门读数（原始日志 `reports/artifacts/atl-r109-20261215-upstream/`，逐条可复跑）

| 门 | 命令 | 结果 | 日志 |
|---|---|---|---|
| 干净树 `git apply --check -v` | `cd out/atl-upstream-r109-20261215/clean && git apply --check -v <patch>`（基线 `2db81583`，`git status --porcelain` 空） | **rc=0**（01: `native_window.c` 1 文件；02: `Activity.java` + `FragmentTransaction.java` 2 文件） | `03-git-apply-check.log` |
| `git am --3way` 两枚连打 | `git checkout -B scratch-am 2db81583 && git am --3way 01 && git am --3way 02` | `am01_rc=0`、`am02_rc=0`；`git log` = `libandroid: …` / `FragmentTransaction: …` | `04-lint-clang-format.log` |
| CI 同版本 clang-format 硬门 | 工件 `https://gitlab.com/android_translation_layer/clang-format/-/jobs/artifacts/atl_changes/download?job=build-x86_64`（zip sha256 `d085e745…a38`，binary `22.1.0-rc3`），`find src/ -type f -exec <cf> -Werror --dry-run {} +` | 基线 **rc=0**；改后文件 **rc=0**；改后全仓 **rc=0** | `04-lint-clang-format.log` |
| 语法（01） | `gcc -fsyntax-only`（flags 取自 `out/atl-20261204/.../compile_commands.json`，陈旧 include 目录重映射） | **rc=0**；唯一 warning = 既有第 656 行 `-Wdiscarded-qualifiers`（与本补丁无关） | `05-syntax-check-native_window.log` |
| 与 A/B 实测树一致（01） | `diff -u`（草案 01 applied tree vs `out/atl-gap-r87` 树） | 只差 1 行注释 + 1 处 cast | `06-diff-vs-r87-tested-tree.log` |
| `SEND.sh` dry-run | `bash SEND.sh`（无 `--yes`） | 01 rc=0（15 行/1193 字符）；02 rc=0（13 行/1191 字符）；**未触碰任何远端** | `07-send-dryrun.log`、`08-send-dryrun-02.log` |

备注：`scripts/msg-style-check.py`（本仓**内核邮件列表**风格门）对两枚补丁报 `RED: 段落 4 > 3`（AI 披露段 + 正文段 + `Closes` 行），
与已投 `!374` 补丁的同工具读数一致 ⇒ 不作 ATL GitLab MR 判据（工具规则来自内核列表审阅人，非 ATL 仓）。
MR 描述硬线（`upstream-pr-etiquette`：≤30 行、≤1200 字符）已用 `wc -m` / `awk END{print NR}` 实测并写进 `SEND.sh` 的前置门。

---

## 4. 未外发状态 与 一键投递入口

**本 lane 零外发**：未 `git push`、未 `POST` 任何 MR/issue、未发评论、未发邮件、未改上游任何 ref。
唯一可能的网络动作 = 只读 GET（GitLab API）与只读 clone/fetch（`out/atl-upstream-r109-20261215/{work,clean}`）与 clang-format 工件下载。

投递入口（父会话复核后执行；**本 lane 未执行**）：

```bash
# 投前：再扫一眼在飞 MR/issue 有无维护者新回复（同 §1 的 fetch_inflight.py）
python3 out/atl-upstream-r109-20261215/fetch_inflight.py

# 01（建议先投）：dry-run 看载荷 → 确认后 --yes
bash patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SEND.sh
bash patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SEND.sh --yes

# 02：隔轮/隔天（同仓每轮 ≤1 条）
bash patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/SEND.sh
bash patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/SEND.sh --yes
```

`SEND.sh --yes` 的行为（写死、可预审）：`git clone https://gitlab.com/android_translation_layer/android_translation_layer.git <out/atl-upstream-send-<UTC>/<件>>`
→ `git checkout -B <branch> 2db81583…` → `git am <patch>`（并断言 subject = 标题）→
`git push https://gitlab.com/xiaquwan1001/android_translation_layer.git HEAD:refs/heads/<branch>` →
`glab api --hostname gitlab.com -X POST projects/89936235/merge_requests -f source_branch=… -f target_branch=master -f target_project_id=23475119 -f title=… -F description=@<PASTE 块>`
→ 把响应落 `MR-CREATE.json`，提示立刻写 `SENT.md`。

---

## 5. 未做 / 交接（给父会话）

1. **`TASKS/next/T109.md` 不在本 lane 写面**：请父会话补记 —— ① 本轮现查读数（`!369` = `need_rebase`；其余无新回复）；
   ② 新草案两件指针（`patches-userland/atl-upstream-draft-20261215/{01,02}/`，状态 = 未外发）；
   ③ `atl-r74-20261210/0002` 的「暂缓 + 建议先开 issue」判词。
2. **`!369` `need_rebase`**：上游 master 已前进 9+ 提交；若维护者让它合，需要 rebase（本轮不动，符合 T109「只看维护者回复」）。
3. **草案 02 的验证来源是 r74 组合档**：r71 改后 flower_finder 到 `5-window/ran_ok`，但随后撞独立的 `Resources$NotFoundException`（r74 的 0002 修）；
   MR 描述已如实写「It then stops on an unrelated `Resources$NotFoundException`」。若父会话希望描述更强，可等 0002 的 issue 讨论有结果再合并叙事。
4. **`atl-r74-20261210/0002`（resources-sdk-from-targetSdk）**：建议下一轮以 issue 先问（口径冲突：上游 `Build.java:144` 注释），而不是直接 MR。
5. **未编译整包**：本轮只做 `gcc -fsyntax-only`（01）与 clang-format/apply 门；完整 `ninja` 构建在 r87（01 同源代码）与 r71（02 同语义）各已实测过。
