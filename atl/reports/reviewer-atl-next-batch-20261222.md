# Review：ATL 下一批两条 worker 产出（`atl-nits` MR !379 三条 nit 收口 / `atl-alertmr` 新 Draft MR !383）

> 复核范围：主仓未提交改动（`atl/webview/patches/atl-webview-dialogs-20261221/**`、`atl/api-impl/patches/atl-alertdialog-dismiss-20261222/**`、
> `atl/webview/reports/atl-nits-20261222.md`、`atl/reports/atl-upstream-send-alertdialog-20261222.md`）与远端 MR `!379`/`!383`。
> 方法：**全部亲手重跑 / 只读 API**（token 取自 `~/.config/pi-auto/tokens.env` 的 `GITLAB_TOKEN_COM`，未打印）；
> 独立复跑一律放 `/tmp/rev-atl-20261222/`；外部命令套 `timeout -k`；**只读复核，唯一落盘 = 本文件**（未改被复核文件、未 git add/commit/push）。
> 复核时刻：2026-12-22 19:25–19:55 +0800（11:25–11:55Z）。

## 0. 结论（数字先）

- **PASS**（0 P0 / **1 P1** / 6 P2）。两条产出的**远端事实、代码改动、构建、自测、门禁、查重全部对得上**；
  唯一 P1 是**既有脚本 `--build-prefix` 仍只打 0001、漏 0002**（worker 已在报告 §4 披露，但仍是活的工具缺口，见 F1）。
- 远端：`!379` = opened / draft=true / sha `6f34527d7db5cf68c994aa37575b235a8be345de` / `changes_count=6` / pipeline **3233083422 success**；
  `!383` = opened / draft=true / sha `2bde3cc05ea496cc79d446d3d9504d1856914a83` / `changes_count=1` / pipeline **3232906153 success**
  （job `lint` `19214453464` success 28.92 s）。两 MR 描述 **strip 后与本地 `MR-DESCRIPTION.md` 逐字节相等**。
- 补丁重放：pristine `2db81583` 上 `git am` 0001+0002 → tree **`1e70ec29a09f715f28709eaab4e8bc1eb8238ff3` = work HEAD tree**，
  工作树 `diff -rq` 空；`!383` `git am` → 1 文件 +6、commit body 与 `COMMIT-MESSAGE.txt` **742 B 逐字节相同**、无 SOB / 无 AI trailer。
- 三条 nit：`volatile` 在位（`JsResult.java:4-5`）、嵌套取消注释在位（`WebView.java:111-112`）、50 ms 分片常量与 slice 循环**已删干净**
  （`grep SCRIPT_DIALOG_SLICE_MS|SystemClock|native_runMainLoop|main_loop_slice_timeout|g_timeout_add` = 0 命中），
  单 loop + 一次性 deadline + wait-id 匹配 quit 逻辑**无 UAF、无 late-quit 误伤**；旧的 `g_timeout_add` 提前退出 UAF 被顺带修掉。
- 自测：`bash atl/webview/scripts/atl-webview-dialogs.sh --self-test` → **SELF-TEST PASS: 78/78，rc=0**（我重跑 1.4 s）；
  五臂 `summary.tsv` 契约全 `ok`，`sandbox.out` 五臂全 `stage=5-window`；历史目录 `device/out/atl-webview-dialogs-20261221` **未被写穿**。
- 门禁：两 receipt `upstream-gate verify` 均 **rc=0（`[PASS] U22`）**，`draft_sha256` 绑定当前 `MR-DESCRIPTION.md`
  （`5d2a098c…` / `77abd740…`）；`redline-check.py` rc=0（76 files / 186 hits ≤ baseline），**新/改文件产品/机型三词扫描 0 命中**（正则 = `atl/scripts/tools/redline-check.py:20` 的 `PAT`，逐字未在本文复写）。
- 残留进程：`ps -eo comm | grep -cx android-translation-layer` = **0**；主仓 `git status` 仅 8 改 + 6 未跟踪（+本复核报告），全在 `atl/`，无 staged。
- 需返工（都不阻塞远端 MR）：F1 脚本漏 0002（P1）、F2 `+182/−10` 应为 `+192/−10`（P2，3 处）、F3 证据 sha 文件过期（P2）。

---

## 1. 远端回读（只读 API，2026-12-22 11:27Z）

`GET /projects/23475119/merge_requests/{379,383}`（HTTP 200，落 `/tmp/rev-atl-20261222/mr{379,383}.json`）：

| 项 | `!379` | `!383` |
|---|---|---|
| state / draft | `opened` / `true`（`work_in_progress=true`） | `opened` / `true`（`work_in_progress=true`） |
| title | `Draft: api-impl: implement WebChromeClient JavaScript dialog callbacks` | `Draft: api-impl: add AlertDialog.Builder.setOnDismissListener` |
| sha（head） | `6f34527d7db5cf68c994aa37575b235a8be345de` | `2bde3cc05ea496cc79d446d3d9504d1856914a83` |
| base_sha / start_sha | `2db81583224fa23503ef38ada9dcc25340a5652a`（二同） | `2db81583224fa23503ef38ada9dcc25340a5652a`（二同） |
| source / target | `feat/webview-js-dialogs` / `master` | `feat/alertdialog-builder-setondismiss` / `master` |
| changes_count | `6` | `1` |
| merge_status | `unchecked`（GitLab 懒算；worker 未声称） | `can_be_merged` / `detailed=draft_status` / `has_conflicts=false` |
| head_pipeline | `3233083422` **success** @ `6f34527d`，ref 同源分支 | `3232906153` **success** @ `2bde3cc0`，ref 同源分支 |
| description | strip 1190 B / 14 行 / `sha256(strip)=d57d9dab58f2334c…` | strip 982 B / 12 行 / `sha256(strip)=3ab6dbe78892db41…` |
| 与本地 `MR-DESCRIPTION.md` | **strip 逐字节相等**（本地 1191 B 含尾换行） | **strip 逐字节相等**（本地 983 B 含尾换行） |
| user_notes_count | 0 | 0 |

fork 分支回读（`/projects/89936235/repository/branches/<enc>`）：`feat/webview-js-dialogs` = `6f34527d…`；
`feat/alertdialog-builder-setondismiss` = `2bde3cc0…`（与 MR sha 一致 ⇒ 推送已落地）。
CI 作业：`!383` pipeline `3232906153` jobs = `[19214453464 lint success 28.922038]`（与 SENT/report 的 28.9 s 相符）；
`!379` pipeline `3233083422` jobs = `[19215490394 lint success 15.85s]`（worker 未声称 job id，无冲突）。

**远端 raw 文件比对**（`/repository/files/<enc>/raw?ref=<head sha>`，HTTP 200）：

| 文件 | ref | 结果 |
|---|---|---|
| `src/api-impl/android/webkit/WebView.java` | `6f34527d` | 与我 /tmp 重放树 **byte-identical** |
| `src/api-impl/android/webkit/JsResult.java` | `6f34527d` | **byte-identical** |
| `src/api-impl/android/webkit/JsPromptResult.java` | `6f34527d` | **byte-identical** |
| `src/api-impl-jni/widgets/android_webkit_WebView.c` | `6f34527d` | **byte-identical** |
| `src/api-impl/android/app/AlertDialog.java` | `2bde3cc0` | 与 pristine+`!383` patch 树 **byte-identical**（`c252e489e048e977…`） |

`!379` 远端 compare（`/repository/compare?from=2db81583&to=6f34527&straight=true`）= 6 文件、**合计 +306/−1**：
`android_webkit_WebView.c +132/−0`、`JsPromptResult.java +17（新）`、`JsResult.java +64（新）`、`WebChromeClient.java +11`、
`WebView.java +80/−1`、`meson.build +2`。

## 2. 本地补丁重放（/tmp，不写源快照）

从只读快照 `device/out/atl-r96/upstream-src/android_translation_layer`（`git rev-parse HEAD` = `2db81583…`，`status` 干净）
`cp -a` 到 `/tmp/rev-atl-20261222/pristine` 后：

| 步骤 | 结果 |
|---|---|
| `git am upstream/0001-…patch` | rc=0 → rel `baf970a4…`，tree **`ee6a8e28dbda8cf4bc09a1778bd364400e1eafc6`** = work `07439a3^{tree}` |
| `git am upstream/0002-…patch` | rc=0 → rel `7d1aff9e…`，tree **`1e70ec29a09f715f28709eaab4e8bc1eb8238ff3`** = work `6f34527^{tree}` |
| `diff -rq --exclude=.git pristine work(atl-upstream-send-r134-20261222/work)` | **空**（工作树逐字相同；`generated_headers` 无差异） |
| `git format-patch -1 07439a3` vs `upstream/0001-…patch` | **IDENTICAL** |
| `git format-patch -1 6f34527` vs `upstream/0002-…patch` | **IDENTICAL** |
| commit body（`git cat-file commit` 正文）vs `COMMIT-MESSAGE-0002.txt` | **787 B 逐字节相同**；含 `Signed-off-by`/`Assisted-by`/`LLM` = 全 False |
| pristine + `git am atl-alertdialog-dismiss-20261222/upstream/0001-…patch` | rc=0，`git diff --numstat 2db81583 HEAD` = **1 文件 +6/−0**（`AlertDialog.java`） |
| `!383` commit body vs `COMMIT-MESSAGE.txt` | **742 B 逐字节相同**；无 SOB / 无 AI trailer |
| `git format-patch -1`（work `2bde3cc0`）vs `upstream/0001-…patch` | **IDENTICAL** |

`!383` MR 描述含 `Assisted-by: pi coding agent (LLM)`（`MR-DESCRIPTION.md:11`）与 `Signed-off-by:`（`:12`）；commit 保持干净（符合用户口径）。
另：`atl/api-impl/patches/atl-alertdialog-dismiss-20261222/0001-alertdialog-builder-setondismiss.patch`（427 B，已入库的裸 diff，r127 交付件）
与 `upstream/0001-…`（format-patch 版）**不同属预期**（前者无 mail 头），README 已写明「交付前裸补丁 / 上游件在 `upstream/`」。

本地 r127 系列：在 `/tmp` 复制 `device/out/atl-webview-state-r127-20261217/src/android_translation_layer`（126 M）后
`0001` `git apply --check` = rc=0 → apply → `0002` `git apply --check` = rc=0 → apply；
结果与 nits 构建树 `device/out/atl-webview-dialogs-nits-20261222/src/android_translation_layer` 逐文件相同（仅 `.git/index` 时间戳差、`build/`、`generated_headers/` 除外）。
本地 `0002` 与上游 `0002` 的**新增行集合完全一致（192 vs 192 行，diff 0 行）**。

## 3. 代码审查（三条 nit + 竞态/UAF）

工作树 `device/out/atl-upstream-send-r134-20261222/work`（HEAD `6f34527`，`status` 干净）：

1. **volatile**：`JsResult.java:4-5` `private volatile boolean confirmed/handled;` ✓（`javap` 见下）。
   保留 first-wins 守卫（`:12-13` / `:19-20`）；`JsPromptResult.confirm(String)` 的 `isHandled()` 前置未变。
2. **嵌套注释**：`WebView.java:98-100` 方法头说明，`:111-112` `if (scriptDialogWaitDepth > 0) return; // nested while a main loop is already waiting: treat this dialog as cancelled` ✓；
   commit message 与 MR 描述同步 `inner dialogs cancel` ✓。
3. **50 ms 分片已删 / 单 loop + deadline + quit**：
   - `grep -rn "SCRIPT_DIALOG_SLICE_MS|SystemClock|native_runMainLoop|main_loop_slice_timeout|g_timeout_add"` 在 `src/api-impl/android/webkit/` 与
     `src/api-impl-jni/widgets/android_webkit_WebView.c` = **0 命中**；`import android.os.SystemClock` 亦已移除。
   - `WebView.java:101` `SCRIPT_DIALOG_TIMEOUT_MS = 30000`（int，不带 `long`）；`:106-128` `awaitScriptDialogResult`：
     同步已处理则首行 return（不泵主循环）→ 锁内判 depth / 递增 `waitId` → `startWaiting` → `try { if (!isHandled) native_waitScriptDialog(waitId, 30000); } finally { stopWaiting; depth--; }` → 超时打印。
   - `android_webkit_WebView.c:68-104`：每次等待**只** `g_main_loop_new` 一次、`g_main_loop_run` 一次；`g_timeout_source_new` 一次性 deadline；
     `:105-124` `native_1quitScriptDialogWait` 仅在与当前 `wait_id` 匹配时 `g_main_loop_ref` 后 quit。

**竞态 / UAF 逐条核**（我自己的分析，不引 worker）：

- **旧 UAF 已修**：旧实现 `g_timeout_add(…, loop)` + `g_main_loop_unref(loop)` 提前退出会留一个挂着悬垂 `loop` 的 pending timeout；
  新实现把 timeout source 存下来，`g_main_loop_run` 返回后先 `g_source_destroy+unref(timeout/check source)` 再 `unref(loop)`（`:91-100`），
  dispatch 与 loop run 同线程 ⇒ 不存在“回调在 unref 后跑”。**无 UAF**。
- **pre-run 竞争**（结果在 `g_main_loop_run` 之前 handled）：`g_main_loop_quit` 对未运行 loop 会丢，但
  `check_source`（`g_idle_source_new`，`:79-81`）+ `handled_wait_id` 覆盖该窗口：`script_dialog_check_handled`（`:47-63`）在首次迭代复查并 quit ✓。
- **late confirm 误伤后续 loop**：`quit` 只在 `script_dialog_wait_id == wait_id` 时置 `handled_wait_id` 并 quit；不匹配时**什么都不写**（`:109-113`）。
  id 由 `++nextScriptDialogWaitId` 单调递增（`WebView.java:112`），不会复用 ⇒ 超时后的迟到 confirm 不可能结束下一次等待 ✓。
- **stale `handled_wait_id`**：下次 wait 进入 `native_1waitScriptDialog` 时 `handled_wait_id != wait_id` 即新建 loop 并清 0（`:75,86`）✓。
- **入口前已 handled**：`handled_wait_id == wait_id` 时 `loop` 保持 NULL、直接 return（`:75,89-90`）✓；Java 侧 `startWaiting` 对已 handled 会立刻回调（`JsResult.java:33-34`）✓。
- **stopWaiting 后 confirm**：`notifyHandled` 取到 `webView==null` 即不调 native（`JsResult.java:44-52`），且 `stopWaiting/startWaiting/notifyHandled` 对 `this` 同步 ✓。
- **锁序/死锁**：持 `script_dialog_wait_lock` 期间只做 `g_main_loop_new`/`g_source_attach`/`g_main_loop_ref`，不回调 Java ⇒ 无锁环；
  `quit` 的 `g_main_loop_quit` 在锁外（`:120-123`），跨线程 quit 合法（ATL 无 `g_main_context_push_thread_default`（全 `src/` grep = 0），
  故 thread-default == global default，`g_source_attach(…, NULL)` 与 `g_main_loop_new(NULL,FALSE)` 指向同一 context，不存在“source 永远不触发”的挂死）。
- **单等待者假设**：C 侧 `script_dialog_wait_loop/wait_id/handled_wait_id` 是进程级单例（`:40-43`），依赖 Java 静态 `scriptDialogWaitDepth` 守卫；
  同线程重入已被 depth 拦下，跨线程重入也被同一 `synchronized(scriptDialogWaitLock)` 串行 ⇒ 当前模型下成立（记为 F5 假设）。

**局限（必须如实记）**：五臂探针的 `WebChromeClient` 在回调**内部同步**调 `result.confirm()/cancel()`
（`atl/webview/patches/atl-webview-dialogs-20261221/probe/java/com/example/atldialogprobe/DialogProbeActivity.java:81,94,96,109,111`），
`awaitScriptDialogResult` 首行 `isHandled()` 即返回 ⇒ **新单 loop / quit / timeout / 嵌套 路径没有被任何五臂执行**；
这部分只由「编译 + `javap`/`nm` 符号 + 代码审阅」保证，**未**在真实点击的异步弹窗上复测**（worker 报告 §4 已如实披露）。

**构建与符号（我自己的复跑）**：
- `!379` master 构建产物 `/tmp/atl-master-nits-20261222/pristine/build/src/api-impl/hax.jar` 经 `javap -p`：
  `WebView` 含 `private native void native_waitScriptDialog(long,int)` + `private native void native_quitScriptDialogWait(long)`；
  `JsResult` 字段 `private volatile boolean confirmed/handled`；`awaitScriptDialogResult`/`onScriptDialogResultHandled` 在位。
- 我用 nits 前缀产物自检：`nm -D --defined-only libtranslation_layer_main.so | grep ScriptDialog` → 两个 JNI 符号在；
  `unzip -p api-impl.jar '*.dex' | strings` → 两个 native 名各 1 命中（说明 nits 「fixed」前缀确实是 **0001+0002** 的构建）。
- clang-format **22.1.0-rc3**（`/tmp/clangfmt-r128/build/bin/clang-format -Werror --dry-run`）对 4 个改动源文件 + `!383` 的 `AlertDialog.java` **全 rc=0**。
- `!383` 我自己在 `/tmp/rev-atl-20261222/b383`（pristine+patch）跑 `meson setup` rc=0 + `ninja -C build` **rc=0（144/144，0 `error:`）**，
  `javap -p 'android.app.AlertDialog$Builder'` 含 `public android.app.AlertDialog$Builder setOnDismissListener(android.content.DialogInterface$OnDismissListener)`；
  `Dialog.java:85` 的 `setOnDismissListener(OnDismissListener)` 与 `AlertDialog.java:154`（新增方法）锚点核对成立。

## 4. 自测 / 五臂 / 历史目录

| 命令 / 检查 | rc | 读数 |
|---|---|---|
| `timeout -k 10 300 bash atl/webview/scripts/atl-webview-dialogs.sh --self-test` | **0** | `SELF-TEST PASS: 78/78 对照符合契约（含判红阴性对照）`（1.4 s；我用默认 OUT=历史目录跑，纯离线，未写任何文件） |
| `cat device/out/atl-webview-dialogs-nits-20261222/summary.tsv` | — | 5 行全 `contract=ok`：baseline `FAIL/dialog-callbacks-missing`、fixed `PASS/webview-dialogs-ok`、blank `FAIL/negative-control-blank`、unhandled `PASS/unhandled-dismissed-ok`、falseclient `PASS/falseclient-cancelled-ok` |
| 各臂 `verdict.txt` vs `summary.tsv` | — | 逐字段一致（verdict/reason/contract/apk_sha256/env_spec） |
| `sandbox.out` 末行 | — | 5 臂全 `stage=5-window` |
| raw 日志与判据一致（独立抽查） | — | fixed 6 条 `PROBE js_*`（含 `js_result url=atlprobe://dialog?yes=true&no=false&prompt=ATL-R132-REPLY&prompt_cancel_null=true`）；baseline 0 条 `PROBE js_*`、`atl_rc=124`；unhandled 仅 `js_result … yes=false&prompt=null`；falseclient 11 条 |
| `sha256sum -c probe-apks.sha256` | — | 4 枚 APK 全 OK |
| 历史目录 `device/out/atl-webview-dialogs-20261221` | — | `find -newermt '2026-12-22 19:20'` **0 文件**；除 `.git/index`（18:44 被一次只读 `git status` 刷新）外最新内容时间为 **12:41** ⇒ **未被写穿** |
| `device/out/atl-webview-dialogs-nits-20261222/{master,local}-ninja.log` | — | `144/144` 收尾、`grep -c error:` = 0（两套） |
| `selftest.log` | — | 存在（5875 B，19:01），末行同 78/78 |

**F1 核实（`--build-prefix` 只打 0001）**：`atl/webview/scripts/atl-webview-dialogs.sh:34` `PATCH="$PATCH_DIR/0001-webchrome-js-dialogs.patch"`，
`do_build_prefix` 只 `git apply "$PATCH"`（:456-472），**没有 0002**；`grep -n "0002" atl/webview/scripts/atl-webview-dialogs.sh` = **0 命中**。
即：`--build-prefix` / `--all` 造出的「已修前缀」= r127+0001，**不含** MR `!379` 的第二枚 commit；而五臂全绿（因只走同步路径）⇒ 会静默掩盖 0002 缺失。
本轮 nits 前缀是手工 0001+0002 构建（我用 `nm`/dex strings 已证实含新 native），与报告 §4 的披露一致。

## 5. 门禁 / 文档 / 红线 / git 状态

| 项 | 命令 | 读数 |
|---|---|---|
| `!379` receipt verify | `upstream-gate verify --receipt device/out/atl-webview-dialogs-nits-20261222/gate-receipt.json --draft atl/webview/patches/atl-webview-dialogs-20261221/upstream/MR-DESCRIPTION.md` | **rc=0** `[PASS] U22`；receipt `rc=0, pass 21 / warn 0 / fail 0 / skip 0`，`draft_sha256=5d2a098c…` == `sha256sum MR-DESCRIPTION.md` ✓ |
| `!383` receipt verify | `upstream-gate verify --receipt device/out/atl-upstream-send-alertdialog-20261222/receipt.json --draft atl/api-impl/patches/atl-alertdialog-dismiss-20261222/MR-DESCRIPTION.md` | **rc=0** `[PASS] U22`；receipt `rc=0, pass 20 / warn 1 / fail 0 / skip 0`（WARN=U4 另起一线），`draft_sha256=77abd740…` == 本地 sha ✓ |
| 仓内红线棘轮 | `python3 atl/scripts/tools/redline-check.py` | **rc=0** `REDLINE OK: 76 files / 186 hits <= frozen baseline` |
| 新/改文件三词扫描（同 `redline-check.py:20` 的 `PAT`，三词见源码） | 自写 python 扫 `git status` 列出的 15 个新/改文件（脚本只扫 `git ls-files`，未跟踪新文件它漏扫） | **0 命中** |
| `git status --porcelain` | — | 仅预期（worker 产出 14 项 = 8×`M`：两个 patch 目录的 README + `0002-webview-async-jsdialog.patch` + `upstream/{0002,COMMIT-MESSAGE-0002,MR-DESCRIPTION,README,SENT}`；6×`??`：`atl-alertdialog-…/{COMMIT-MESSAGE,MR-DESCRIPTION,SENT}.md`、`…/upstream/`、两份新报告）；加本复核报告 = 15 项；**无 staged**；`HEAD=38dec0de22` |
| 无关改动 | — | 本仓 `git status` 中**没有** `AGENTS.md`，也没有 `phosh/*`（与任务说明一致：本轮两条 worker 未碰无关面） |
| 报告/README/SENT 数字对拍 | — | 「`!379` 1190 字符/14 行、`!383` 982 strip/983 含换行、changes_count 6/1、+306/−1、CI 两 pipeline、gate 21/0/0 与 20/1/0、dedup 0、frequency、sha256 4 个 patch 值」**全部对得上**（唯 `+182/−10` 一处错，见 F2） |

证据目录自查：`sha256sum -c prefix-artifacts.sha256` **FAIL**（见 F3）；`prefix-vs-base.diff` 缺（脚本 step 6 产物，见 F3）。

## 6. 查重与频率（我自己的 API 现查）

`GET /projects/23475119/search?state=all&per_page=100`（issues + merge_requests 两 scope）：

| 关键词 | issues | MRs（现查，含本次已投） |
|---|---|---|
| `setOnDismissListener` | 0 | 2 = **`!383`（本件）**、`!379`（我方 JS 对话框） |
| `OnDismissListener` | 0 | 2 = `!383`、`!379` |
| `AlertDialog.Builder` | 0 | 2 = `!383`、`!379` |
| `AlertDialog` | 0 | 5 = `!383`、`!379`、`!303`、`!256`(merged)、`!9`(merged) |
| `Dialog` | 1 = `#100`（JNI 异常未清，无关） | 23（无本缺方法） |
| `dismiss` | 0 | 2 = `!383`、`!379` |

⇒ **无同题件**（除自己两条）；分支 `/repository/branches` = **8 条**，无同题分支。与 SENT.md 的查重表述一致。

频率真实性（`state=all&author_username=xiaquwan1001`，现查 11:35Z）= **9 条 MR（8 opened / 1 closed，0 merged）**：
`!368 !369 !373 !374 !375 !376 !377 !379 !383`。
投前（10:50Z，`!383` 未建）时刻为 8 条 / 24h=1（`!379`）/ 7d=3（`!379,!377,!376`）⇒ 与 `flood.json` 逐字相符；
notes：`/projects/23475119/events?action=commented&after=2026-12-14` 中 `xiaquwan1001` 的 comment = 5 条（12-18 1 条 + 12-19 4 条，24h 内 0）⇒ `comments_7d=5 / comments_24h=0` **真实**。
用户口径「上游未施加频率约束，可发新 Draft MR」与两条产出一致，未发现违规投递。

## 7. 收尾

`ps -eo comm | grep -cx android-translation-layer` = **0**（复核全程未起 ATL/Xvfb；我自己的构建进程已退出）。

## 8. Findings

### P0
无。

### P1

- **F1（P1，工具链路）`atl/webview/scripts/atl-webview-dialogs.sh` 的 `--build-prefix` 只打 0001、漏 0002 ⇒ 「已修前缀」与 MR head 不一致且五臂会静默通过**
  - 位置：`atl/webview/scripts/atl-webview-dialogs.sh:34`（`PATCH="$PATCH_DIR/0001-webchrome-js-dialogs.patch"`）+ `:456-472`（`do_build_prefix` 只 apply `$PATCH`）；
    `grep -n "0002" atl/webview/scripts/atl-webview-dialogs.sh` = 0 命中。
  - 证据：本轮 nits「fixed」前缀是**手工** 0001+0002 构建（我用 `nm -D` 查到 `Java_android_webkit_WebView_native_1waitScriptDialog`/`…quitScriptDialogWait`、
    `unzip -p api-impl.jar '*.dex' | strings` 各 1 命中）；若有人照脚本跑 `--build-prefix`/`--all`，得到的是 r127+0001（无 0002），
    五臂仍 `contract=ok`（探针只走同步回调）⇒ 会把「0002 丢了」掩盖成绿灯。worker 报告 §4/§5 已披露「未改脚本」，故不阻塞远端 MR，但应尽快补。
  - 最小修法：把 `PATCH` 换成有序数组 `PATCHES=("$PATCH_DIR/0001-webchrome-js-dialogs.patch" "$PATCH_DIR/0002-webview-async-jsdialog.patch")`，
    `do_build_prefix` 的 reverse/check/apply 与 `snapshot/install` 步骤改为按序循环（② 反打时逆序），并在 `--self-test` 加一条「`PATCHES` 数量 ≥ 2 且每枚 `--check` 通过」的断言；
    前缀产物 sha 里带上 `PATCHES` 列表指纹，避免再出现「前缀与 MR head 不同却同为绿」。

### P2

- **F2（P2，文档数字）`0002` 增量写成 `+182/−10`，实际 `+192/−10`**
  - 位置：`atl/webview/reports/atl-nits-20261222.md:13`、`atl/webview/patches/atl-webview-dialogs-20261221/upstream/SENT.md:10`、
    `atl/webview/patches/atl-webview-dialogs-20261221/upstream/README.md:6` 与 `:16`。
  - 证据：`git show --numstat 6f34527` = `97+2+39+54 = 192` 增、`2+8 = 10` 删（我 /tmp 重放同值）；patch 自身头部 `…0002-….patch:23` 写 `4 files changed, 192 insertions(+), 10 deletions(-)`。
    **累计 `+306/−1` 是对的**（远端 compare 306/1），差异原因：0002 删掉的 10 行里有 8 行是 0001 新加的、2 行是 `private boolean` 替换成 `volatile`，净额不等于两枚之和。
  - 最小修法：4 处 `182` → `192`，并在括号里补一句「（净额 +306/−1 因 0002 删掉 0001 新加的 8 行 + 2 行替换，非两枚直加）」。

- **F3（P2，证据自洽）`device/out/atl-webview-dialogs-nits-20261222/prefix-artifacts.sha256` 已过期，`sha256sum -c` 失败**
  - 证据：文件里 `prefix/…/api-impl.jar` = `79fa932a…`，磁盘实际 = `2eb41bba…`（= 报告 §3 的读数 = `fixed-artifacts/api-impl.jar`）；
    `sha256sum -c prefix-artifacts.sha256` → `prefix/…/api-impl.jar: FAILED`（1/4 FAIL）。该文件只有 4 行、无脚本 `do_build_prefix` 的头部注释（脚本写 6 行 + header），
    且脚本 step 6 的 `prefix-vs-base.diff` 在本目录缺失 ⇒ 这是一份 19:01 的手写/半成品快照，19:10 重装前缀后未刷新。
  - 最小修法：按现磁盘重写该 sha 文件（6 行 + header）并补 `LC_ALL=C diff -rq --no-dereference prefix-base prefix` 出 `prefix-vs-base.diff`（应只 3 个产物 differ），或加一行注释标明「19:01 快照，已被 19:10 重装覆盖，现值为 2eb41bba…」。

- **F4（P2，并发严格性）`JsResult.confirm()/cancel()` 的 first-wins 是 check-then-act，`volatile` 只给可见性不给原子性**
  - 位置：`device/out/atl-upstream-send-r134-20261222/work/src/api-impl/android/webkit/JsResult.java:12-27`。
  - 影响：两条线程同时 `confirm()`/`cancel()` 可以都通过 `if (handled)` 守卫，`confirmed` 由后写者决定。
    当前模型不可达（`internalScriptDialog`/回调都在 GTK 主线程；唯一跨线程来源是 `NativeActivity` 的 looper 线程），故只是严格性缺陷。
  - 最小修法：`confirm()/cancel()` 改 `synchronized`（注意 `notifyHandled()` 的 native 调用要么保持在监视器外，要么保持现状——现状的 `synchronized(this)` 只包读字段，没有回调持锁），
    或用 `AtomicBoolean handled` 的 `compareAndSet(false,true)` 做真 first-wins。

- **F5（P2，假设）C 侧 `script_dialog_wait_loop/wait_id/handled_wait_id` 是进程级单等待者**（`android_webkit_WebView.c:40-43`）
  - 单等待者由 Java `scriptDialogWaitDepth` 保证（`WebView.java:110-113`，同线程重入 + 跨线程串行都成立）；
    若无 Java 守卫的第二个进入者，`script_dialog_wait_loop = loop` 会覆盖外层指针（不死锁、不 UAF，但状态会错乱）。
  - 最小修法：在 `native_1waitScriptDialog` 入口加 `if (script_dialog_wait_loop != NULL) return;`（或注释明写「single waiter by construction」）以把假设钉成代码。

- **F6（P2，证据完整性）`!383` 的构建/`javap` 读数未落盘**
  - `atl/reports/atl-upstream-send-alertdialog-20261222.md` §1 声称「末轮 rc=0，119/119，0 FAILED」「`javap` 含 `setOnDismissListener`」，
    但 `device/out/atl-upstream-send-alertdialog-20261222/` 里**没有** setup/ninja 日志；且我自己干净构建同 patch 是 **144/144**（不是 119/119）。
  - 最小修法：把 setup/ninja 日志与 `javap` 输出落进证据目录；数字用能复现的那次（144/144）或注明选项差异。

- **F7（P2，局限披露，worker 已如实写）五臂不覆盖新异步路径**（同 §3）：探针同步 `confirm()/cancel()`，
  新单 loop / quit / 30 s timeout / 嵌套取消只在编译 + 符号 + 审阅层面成立，**未在真实异步弹窗上复测**。
  建议（下游，不属本批返工）：加一条「客户端返回 true 后延迟 X ms 由按钮回调 confirm()」的探针臂，直接打 0002 的 loop/quit。

## 9. 可提交清单 / 需返工项

可提交（均已独立复核通过，改动全在 `atl/`，无 staged、无需 `AGENTS.md`/`phosh` 联动）：
- `atl/webview/patches/atl-webview-dialogs-20261221/{0002-webview-async-jsdialog.patch,README.md}`
- `atl/webview/patches/atl-webview-dialogs-20261221/upstream/{0002-api-impl-wait-for-asynchronous-jsresult-on-master-2db81583.patch,COMMIT-MESSAGE-0002.txt,MR-DESCRIPTION.md,README.md,SENT.md}`
- `atl/api-impl/patches/atl-alertdialog-dismiss-20261222/{upstream/0001-alertdialog-builder-setondismiss.patch,COMMIT-MESSAGE.txt,MR-DESCRIPTION.md,SENT.md,README.md}`
- `atl/webview/reports/atl-nits-20261222.md`、`atl/reports/atl-upstream-send-alertdialog-20261222.md`

需返工（建议同批修完再提交，均不阻塞远端 MR `!379`/`!383`）：
1. **F1（P1）** `atl/webview/scripts/atl-webview-dialogs.sh`：`PATCHES` 数组补上 0002 + 自测断言。
2. **F2（P2）** 4 处 `+182/−10` → `+192/−10`。
3. **F3（P2）** 刷新 `device/out/atl-webview-dialogs-nits-20261222/prefix-artifacts.sha256` 并补 `prefix-vs-base.diff`。
4. **F4/F5/F6（P2）** 可选：`JsResult` 真原子 first-wins、C 侧单等待者显式守卫、`!383` 构建日志落盘。

## 10. 本次复核用到的关键命令（可复现）

```
# 远端
curl -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" https://gitlab.com/api/v4/projects/23475119/merge_requests/{379,383}
curl .../projects/23475119/repository/compare?from=2db81583…&to=6f34527d…&straight=true
curl .../projects/23475119/repository/files/<urlenc>/raw?ref=<head sha>      # 5 个文件
curl .../projects/89936235/pipelines/{3232906153,3233083422}/jobs
curl .../projects/23475119/search?scope={issues,merge_requests}&search=<kw>&state=all
curl .../projects/23475119/merge_requests?state=all&author_username=xiaquwan1001
curl .../projects/23475119/events?action=commented&after=2026-12-14
# 补丁重放（/tmp/rev-atl-20261222）
cp -a device/out/atl-r96/upstream-src/android_translation_layer /tmp/rev-atl-20261222/pristine
git -C …/pristine am …/upstream/0001-…patch && git -C …/pristine am …/upstream/0002-…patch
git -C …/pristine rev-parse HEAD^{tree}          # 1e70ec29a09f715f28709eaab4e8bc1eb8238ff3
diff -rq --exclude=.git /tmp/rev-atl-20261222/pristine device/out/atl-upstream-send-r134-20261222/work
git am …/atl-alertdialog-dismiss-20261222/upstream/0001-…patch   # 1 file, 6 insertions
# 构建/符号
meson setup build <同 master 选项> && ninja -C build            # 144/144 rc=0
nm -D --defined-only libtranslation_layer_main.so | grep ScriptDialog
unzip -p api-impl.jar '*.dex' | strings | grep -c native_waitScriptDialog
/tmp/clangfmt-r128/build/bin/clang-format -Werror --dry-run <5 个文件>   # 全 rc=0
# 门禁/自测/收尾
upstream-gate verify --receipt <两个 receipt> --draft <对应 MR-DESCRIPTION.md>   # 均 rc=0
python3 atl/scripts/tools/redline-check.py                                       # rc=0
bash atl/webview/scripts/atl-webview-dialogs.sh --self-test                              # 78/78 rc=0（F1 返工后 81/81，见 §11）
ps -eo comm | grep -cx android-translation-layer                                 # 0
```

---

## 11. 返工 delta 复核（2026-12-22 19:45–20:00 +0800，只读）

> 复核对象：worker 针对 F1/F2/F3 与 TRAJECTORY/SENT 同步的返工改动（主仓仍未提交、未 staged）。
> 本节为**追加**；上面的 §0–§10 保留为返工前快照（数字以本节为准：自测 **81/81**、0002 **+192/−10**）。

### 11.1 F1（P1）已修 ✅

- `atl/webview/scripts/atl-webview-dialogs.sh:34-37`：`PATCH` 单路径已换成有序数组 `PATCHES=(0001-webchrome-js-dialogs.patch 0002-webview-async-jsdialog.patch)`；
  `do_build_prefix` 相应改成：逐枚存在校验（`:427-430`）→ **逆序**反打（`:462-469`）→ 逐枚 `apply --check`（`:470-473`）→ **按序**打 0001+0002（`:482-486`）。
  `git diff --stat atl/webview/scripts/atl-webview-dialogs.sh` = `1 file changed, 37 insertions(+), 12 deletions(-)`，无 `--run`/`--build`/verdict 逻辑改动（我逐行看过 diff）。
- 自测新增 3 条断言（`:1010-1017`）：每枚存在 / `PATCHES` 含 0002 / 顺序 `0001→0002` ⇒ 计数 78 → **81**。
- 重跑：`bash atl/webview/scripts/atl-webview-dialogs.sh --self-test` → **`SELF-TEST PASS: 81/81`，rc=0**（仓内直跑）；
  另在 `/tmp/rev-atl-20261222/clean`（只 `cp -a atl/` 的隔离副本，不带 `device/out`）重跑 → **同样 `SELF-TEST PASS: 81/81`，rc=0** ⇒ 自测不依赖未跟踪证据目录。
- 残留检查：`grep -rn "78/78" atl/` 仅剩**历史记录类**文本，且 `atl/webview/reports/atl-nits-20261222.md:21,81` 都带「（复核后补 F1 脚本断言，现为 81/81）」括注；
  `atl/webview/patches/atl-webview-dialogs-20261221/README.md:82,90,119`、`atl/patches/…/upstream/SENT.md:30`、`atl/TRAJECTORY.md:38` 已写 81/81；
  `atl/webview/reports/atl-p2-fixes-20261222.md:140` / `atl-falseclient-20261222.md` 的 78/78 是上一轮历史报告（不应改）。
  `grep -rn "0002" atl/webview/scripts/atl-webview-dialogs.sh` 现命中 4 处（原 0）。

### 11.2 F2（P2）已改 ✅

- 4 处 `+182/−10` → `+192/−10`：`atl/webview/reports/atl-nits-20261222.md:13`、`atl/webview/patches/atl-webview-dialogs-20261221/upstream/README.md:6` 与 `:16`、`…/upstream/SENT.md:10`；
  且都补了净额解释（「净额 +306/−1 因 0002 删掉 0001 新加 8 行并替换 2 行」）。
- 残留 `182`：`grep -rn "182/−10"` 仅命中 `atl/webview/reports/atl-nits-20261222.md:115`，那是「F2 已改：`+182/−10` → `+192/−10`」的变更记录（**合理保留**）。
- 与实测一致：`git show --numstat 6f34527`（我 /tmp 重放）仍 = 192 增 / 10 删，patch 头部第 23 行同。

### 11.3 F3（P2）已刷新 ✅

- `device/out/atl-webview-dialogs-nits-20261222/prefix-artifacts.sha256` 现为 **6 行 + header**，`sha256sum -c` **6/6 OK**
  （`prefix/api-impl.jar = 2eb41bba…`、`.so = afa02e1b…`、`bin = 79d61eb3…`，与报告 §3 读数一致；原先 FAIL 的 `79fa932a…` 已不在）。
- `prefix-vs-base.diff` 已补（927 B，**3 行** `不同` = 恰好 3 个产物：`bin/android-translation-layer`、`api-impl.jar`、`natives/libtranslation_layer_main.so`）⇒ 单变量前提成立。

### 11.4 TRAJECTORY / SENT / 门禁 / 红线 ✅

- `atl/TRAJECTORY.md`（现为 `M`）已同步：`!379`（Draft，r136 commit `6f34527d`、6 文件 **+306/−1**、0002 **+192/−10**、CI 3233083422 success、门禁 receipt rc=0（PASS 21 / FAIL 0 / WARN 0））；
  新增 `!383`（Draft，`2bde3cc0`、1 file +6、CI 3232906153 success、门禁 PASS 20/WARN 1）；探针 81/81 + `--build-prefix` 现按 `PATCHES` 打 0001+0002。
- `python3 atl/scripts/tools/trajectory-check.py` → **rc=0**（`front-matter 有效且未过期 (today=2026-12-22)`）。
- `python3 atl/scripts/tools/redline-check.py` → **rc=0**（`76 files / 186 hits <= frozen baseline`）；新增已跟踪文件无红字命中。
- 两 receipt `upstream-gate verify` → **均 rc=0**（`[PASS] U22 receipt 校验通过`），sha 绑定未变（`5d2a098c…` / `77abd740…`）。
- `git status --porcelain`：仍均预期（新增仅 `M atl/TRAJECTORY.md`、`M atl/webview/scripts/atl-webview-dialogs.sh`；无 staged，`HEAD=38dec0de22`）；
  `ps -eo comm | grep -cx android-translation-layer` = **0**。

### 11.5 返工后剩余 note（P2，不阻塞）

- **D1（P2，文档内部矛盾，1 行）**：`atl/webview/reports/atl-nits-20261222.md:97` 仍写「未改 `atl/webview/scripts/atl-webview-dialogs.sh`（其 `--build-prefix` 仍只应用本地 0001…）」，
  与同文件 `:113` 的「F1 已修」矛盾。最小修：在 `:97` 尾加「（复核后已改：现按 `PATCHES` 打 0001+0002 并增自测断言，见 §6）」。
- **D2（P2，证据快照）**：`device/out/atl-webview-dialogs-nits-20261222/selftest.log` 仍是 19:01 的 **78/78**（未重跑落盘；报告 `atl-nits-20261222.md:81` 已括注「现 81/81」）。
  最小修：重跑 `--self-test` 落盘一份 `selftest-81.log`（或改名保留两份），避免读数与当前脚本对不上。
- 未变动项（F4/F5/F6/F7）仍为已知 note，worker 已在 `atl-nits-20261222.md §6` 声明「未改」——符合预期。

### 11.6 结论（最终）

- **PASS**（0 P0 / **0 P1** / 8 P2：F2–F7 中 F2/F3 已闭环，F4/F5/F6/F7 为已知 note；另加 D1/D2 两条新 note）。
- **Merge verdict: OK**（仅剩 2 条单行级 P2 文档/证据 note，可在提交时顺手带上，不阻塞合并；远端 MR `!379`/`!383` 状态未因返工变动，仍 Draft）。
- 可提交清单在 §9 基础上追加：`atl/webview/scripts/atl-webview-dialogs.sh`、`atl/TRAJECTORY.md`（即当前 `git status` 的 10×`M` + 6×`??` + 本报告，均由本轮与上轮改动构成，无外来文件）。

