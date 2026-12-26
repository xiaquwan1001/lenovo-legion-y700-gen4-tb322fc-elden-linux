## Review

### 复核范围
只读：fork 89936235 `feat/webview-js-dialogs` @ `59d0b28e`、上游 !379、本地 worktree/patch/描述/receipt、`/tmp/atl-master-src` 构建产物。全程未改文件、未 push、未评论。

### Correct（已独立实证）
- **远端=本地，P0 已清**：fork 分支 API sha = `59d0b28edb5ee51ec2507857ef5208da93a69d13`，MR `sha`/`diff_refs.head_sha` 同一值；远端 raw `WebView.java` 与 worktree HEAD **diff 为空**，`native_runMainLoop` 仅 `:213` 一处声明、`:113` 一处调用（`git grep` + 远端 raw 各查一遍）。
- **补丁可重放且与远端 tree 一致**：`upstream/0001`、`upstream/0002` 与 `git format-patch` 输出逐字节相同（仅 `[PATCH]` vs `[PATCH 2/2]` 主题行）；在 `2db8158` 干净树 `git am` 两枚 → rc=0，得 tree `ee6a8e28…` / `79a90e0c…`，**与 `59d0b28^{tree}`/`07439a3^{tree}` 逐字相同**。
- **编译实证（独立复现）**：`javac -sourcepath src/api-impl …/WebView.java JsResult.java JsPromptResult.java` → **rc=0**；反向对照（把重复声明加回去）精确报 `已在类 WebView中定义了方法 native_runMainLoop(int)` rc=1，说明该判据真能抓到 P0。
- **master 构建实证成立**：`/tmp/atl-master-build.log` = meson setup + 全量 ninja **144/144**，无 `error/FAILED/ninja: build stopped`（仅 3 条无关旧警告）；`/tmp/atl-master-src` 源码树与 `59d0b28` 树只差 `generated_headers`（构建重生成），即确为**打了 0001+0002 的树**；产物存在：`build/src/api-impl/hax.jar`（`api-impl.jar` 只有目录项，类在 hax.jar）里 `android/webkit/WebView.class` 经 `javap` 显示 `awaitScriptDialogResult` + **1 个** `private native void native_runMainLoop(int)`，`JsResult/JsPromptResult/WebChromeClient` 类齐。
- **clang-format**：22.1.0-rc3 `-Werror --dry-run` 全 `src` → rc=0。
- **门禁**：`upstream-gate verify --receipt device/out/atl-upstream-send-r135-20261222/latest.json --draft …/upstream/MR-DESCRIPTION.md` → `[PASS] U22`，**rc=0**；receipt `draft_sha256=inputs_sha256=351b1e18…` 与 `sha256sum MR-DESCRIPTION.md` 一致，`counts pass=21 fail=0 warn=0`，TTL 09:03:11Z。
- **描述与状态**：远端 `description.strip()` 与文件 `strip()` 逐字节相等；1199 字符（文件 1200 含尾部换行）≤1200；含 `Assisted-by: pi coding agent (LLM)` + `Signed-off-by:`；MR `state=opened, draft=True`，标题 `Draft: api-impl: …`。
- **CI**：`head_pipeline` 现指 **3231549238 @ `59d0b28e` = success**（f8bf957e 的 3231519558 是旧 sha，已不是 head）。
- **统计**：`git diff --numstat 2db8158..59d0b28` = 6 文件 **+178/−1**（0001 = 124/1，0002 = 62/8），与描述一致。

### Findings
- **Finding: P1｜0001「未处理即吞默认对话框」仍未在 MR 描述里如实写为有意取舍** — `atl/webview/patches/atl-webview-dialogs-20261221/upstream/MR-DESCRIPTION.md:5`；代码 `${work}/src/api-impl-jni/widgets/android_webkit_WebView.c:78`（`return TRUE;` 无条件）、`${work}/src/api-impl/android/webkit/WebView.java:72-94`（alert 恒 `"1"`、confirm/prompt 未处理恒 `"0"`）。证据：描述只写 `Missing/false client cancels.`，未说「相对未修基线（WebKit 页内默认对话框）是行为变化」；此点只在内部 `atl/webview/patches/atl-webview-dialogs-20261221/README.md:91` 与源码注释 `WebView.java:69` 有。最小修法：反复核知「未处理由 ATL 直接按取消/关闭、不回退 WebKit 默认对话框」写进描述（注意已占满 1200 字符，需同步删字），或让 Java 返回 `null`、C 侧据此 `return FALSE`。
- **Finding: P2｜arm64 句仍与证据错位（首轮 P1 只修了一半）** — `MR-DESCRIPTION.md:9`。`On arm64 the dialog shows without abort` 之所以不 abort，是因为 **arm64 那版前缀同样带了本地 `setOnDismissListener` 补丁**（`device/out/atl-arm64-20261222/arm4-atl.log:138` 打印的 `AlertDialog.Builder setOnDismissListener called` 只存在于 `atl/api-impl/patches/atl-alertdialog-dismiss-20261222/0001-*.patch:8`），不是架构差异；同句前半 `then aborts on the missing AlertDialog.Builder method` 未标注那是 **r134 旧 x86 前缀（无本地修复）** 的那一臂，两句连读自相矛盾。最小修法：给 abort 句加「old x86 prefix without the local fix」，或把 arm64 句改成「both arm64 and x86 runs carried the local setOnDismissListener fix」。
- **Finding: P2｜内部文档滞留** — `upstream/README.md` 仍写 `CI 3231519558 success`（应 3231549238 @59d0b28）、`0002 为 +64/−8，合计 +180/−1`（实为 62/8、+178/−1）、`MR-DESCRIPTION.md …1196 字符`（现 1199/1200）；`SENT.md` 称 `/tmp/atl-master-src` 是「pristine `2db81583` 干净树」，实为**已打两枚补丁的树**（差 `generated_headers`）。不影响 MR 本身。
- **Finding: P2｜git 跟踪的生成头未随补丁更新** — `${work}/src/api-impl-jni/generated_headers/android_webkit_WebView.h`（被 `git ls-files` 跟踪、未被 ignore）缺 `native_runMainLoop` 与 `SCRIPT_DIALOG_*`；构建重生成后树会变脏。根因自 0001（`2db8158` 头也缺 `internalScriptDialog`），属既有模式，上游可能提一句。
- **Finding: P2｜首轮 nit 仍在**：`JsResult.handled/confirmed` 非 `volatile`；`scriptDialogWaitDepth>0` 时内层静默按取消（未在注释/描述说明）；50 ms 分片最坏 600 个 `GMainLoop`。均不阻断。

### Merge verdict
**OK with notes（不阻断）**：唯一阻断项 P0（重复 `native_runMainLoop` 声明）已在远端 `59d0b28e` 实证清除——远端 raw 一致、干净树 `git am` 得同一 tree、`javac` 绿且反向对照能抓原错、`meson+ninja` 144/144 产物含正确 class；门禁 verify rc=0、CI 3231549238 success、描述/状态/SOB/披露/长度/统计全部对齐。**唯一仍需在解除 Draft 前收口的 should-fix 是 P1（未处理对话框取舍未写进 MR 描述）**，加上 P2 的 arm64 句措辞；两者都只是描述文本层面，不涉及编译或行为正确性回归，因此不构成对本次 force-push 修复的阻断。