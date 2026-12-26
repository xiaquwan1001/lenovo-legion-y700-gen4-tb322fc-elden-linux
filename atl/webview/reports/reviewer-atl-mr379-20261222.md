## 核验结论

**FAIL｜阻断 1（P0）｜should-fix 3（P1）｜nit 5（P2）**

MR !379 远端与本地补丁/描述一致、clang-format 全绿、`git am` 可重放、receipt 校验通过；但 **第二 commit 把 `private native void native_runMainLoop(int timeoutMs);` 写了两遍，Java 编译直接失败**（远端 `f8bf957e` 确实如此），而 CI `lint` 只跑 clang-format，故仍显示 success；此外 MR 描述中 arm64 与「builds on 2db81583」两处表述与证据不符/不成立。

## Findings

| severity | file:line | 问题 | 建议 |
|---|---|---|---|
| **P0 阻断** | 远端 `src/api-impl/android/webkit/WebView.java:104` 与 `:215`（= `atl/webview/patches/atl-webview-dialogs-20261221/upstream/0002-...patch:140` 与 `:166`） | `native_runMainLoop(int)` 重复声明。`javac -sourcepath src/api-impl .../WebView.java` 实测：`WebView.java:215: 错误: 已在类 WebView中定义了方法 native_runMainLoop(int)`；ATL 用 meson `jar()`/ant(javac) 编 `src/api-impl`（`src/api-impl/meson.build:875-893`），故 **master 树上 0001+0002 不可编译**。CI `lint` 只跑 clang-format（`.gitlab-ci.yml`），抓不到。 | 删掉类体中那条（保留末尾 natives 区的 `:215` 与 `native_constructor/native_loadUrl` 同列），`git commit --amend` f8bf957、重生成 0002 补丁，并在 `2db81583` 干净树跑一次 `meson setup + ninja`（或至少 `javac`）后再解除 Draft |
| P1 should-fix | `atl/patches/.../upstream/MR-DESCRIPTION.md:9` | "On arm64 the dialog shows without abort and times out unclicked; with its missing AlertDialog.Builder method patched locally, OK confirms and reloads." 把两件事缝进 arm64 句：① arm64 平板日志只有 `timed out`（`/tmp/arm4-atl.log:141`；headless weston 无输入注入，`atl/runtime/reports/atl-arm64-accelerace-real-apk-20261222.md §3` 明写「平板侧未做点击注入」）；② OK→confirm→reload 只在 **宿主 x86** 同源树下测到（`device/out/atl-webview-dialogs-20261222-x86/run3-clean-atl.log:154-163`：`dismissing the Dialog` 后 16 s 再次 `making an AlertDialog$Builder`/`showing the Dialog`）；③ arm64 那版前缀**已含**本地 `setOnDismissListener` 补丁（`build-atl-r127-worker.log`），不是「缺方法」状态。另：:`9` 的 patched `PASS/webview-dialogs-ok` 那一臂（r134 旧前缀）实际以 `NoSuchMethodError/atl_rc=134` 收尾（`atl/webview/reports/atl-webview-dialogs-real-apk-20261222.md §0、§3`）。 | 改成可核的写法，例如：「On arm64 (headless) the dialog shows without abort and times out unclicked; clicking OK was verified on x86 with the same patches + a local `AlertDialog.Builder.setOnDismissListener` fix: confirm()→true and `location.reload()` re-fires the dialog」；并注明旧前缀那臂 abort |
| P1 should-fix | `MR-DESCRIPTION.md:13` | "builds on 2db81583" 在当前 HEAD 不成立（见 P0）；且备料/报告里**没有** master 树 0001+0002 的构建记录（r135 的 ninja 只编了 r127 基线+0001+P0/P1/P2 合并树；`SENT.md` 投前门也只写了 `git am` + clang-format）。 | 修完 P0 后补一次 master 树构建并写进 SENT/描述；否则删掉该句 |
| P1 should-fix（0001 既有，非 0002 引入） | `0001-...patch:67`（= `android_webkit_WebView.c:79`）`return TRUE;` + `WebView.java:71-93` | `web_view_script_dialog` 恒返回 `TRUE`，即使 `webChromeClient == null` 或返回 false：WebKit 页内默认对话框被抑制，`alert()` 静默无 UI、`confirm()/prompt()` 静默按取消。相对未修基线（`atl/webview/reports/atl-webview-dialogs-real-apk-20261222.md §0` 基线帧显示 WebKit 默认对话框）是**行为回退**。README 限制节已承认，但属可合并性问题。 | 让 Java 侧「未处理」返回 `null`（或 `"2"`），C 侧据此 `return FALSE` 交回 WebKit 默认对话框；或在描述里明说这是有意取舍并等维护者表态 |
| P2 nit | `atl/reports/atl-upstream-send-r134-20261222.md §0/§3` | 该报告仍写 `draft=false`、单 commit `07439a33`、`+124/−1`、描述 1200 字符；r135 无对应上游投递报告（SENT.md 已更新，报告未更新）。 | 追加 r135 小节或在 SENT.md 注明报告已过时 |
| P2 nit | `WebView.java`（`JsResult.java:5-7`） | `handled/confirmed` 非 `volatile`；若 App 从非主线程 `confirm()`，可见性无保证（主流程同线程点击，循环内 JNI 调用也基本阻止 hoist，故仅理论风险）。 | 加 `volatile` 或注释说明「仅主线程」 |
| P2 nit | `WebView.java:106-117` | `scriptDialogWaitDepth > 0` 时直接 return，内层对话框的 `confirm()/prompt()` 立刻按 false/"0" 返回（不等待）。语义可接受但未在描述/注释说明「嵌套时内层视为取消」。 | 描述或注释补一句；上游大概率会问 |
| P2 nit | `android_webkit_WebView.c:41-47` + `WebView.java:106-117` | 50 ms 分片=最坏 30 s 内建/销毁约 600 个 `GMainLoop` + 600 次唤醒。 | 可改为「一个嵌套 loop + 一次 deadline timeout + Java 侧处理完 quit」；不阻塞 |
| P2 nit | `atl/api-impl/patches/atl-alertdialog-dismiss-20261222/0001-*.patch`、`atl/webview/patches/atl-webview-client-r135-20261222/0001-*.patch` | 只有裸 diff，无 `From/Subject/Signed-off-by`（不能直接 `git am` 去投下一枚 MR）；`atl/webview/patches/atl-webview-dialogs-20261221/README.md:13` 有排版笔误「≤379」；MR 描述首行 `(draft)` 与远端标题 `Draft: api-impl: implement ...` 不一致。 | 投下一轮前补 commit message/SOB；顺手改笔误与首行 |

## 已核验项与命令/数字

**1) 远端 ↔ 本地一致**
- 只读 API `GET /projects/23475119/merge_requests/379`（token 取自 `~/.config/pi-auto/tokens.env`，未打印）：`state=opened`、`draft=true`、title=`Draft: api-impl: implement WebChromeClient JavaScript dialog callbacks`、source `feat/webview-js-dialogs`（89936235→23475119）、`sha=f8bf957e383492b39039263b744b4e2a6c234068`、`changes_count=6`、`has_conflicts=false`、`blocking_discussions_resolved=true`、`updated_at=2026-12-22T04:50:09Z`、`head_pipeline=success 3231519558 (f8bf957e…)`（job `lint 19205281650 success`），`notes=0`。
- commits API：`f8bf957e`(第二) + `07439a33`(第一)，父链在 `2db8158`；master API 现查仍 `2db81583224fa23503ef38ada9dcc25340a5652a`（未漂移）。
- changes API 逐文件：`WebView.java +65/-1 / jsC +52 / JsResult +33 / JsPromptResult +17 / WebChromeClient +11 / meson.build +2` = **6 文件 +180/−1**，与描述一致。
- 描述：远端 1195 字符（strip 后与 `MR-DESCRIPTION.md` **逐字节相等**），本地 1196 字符（尾换行）≤ 1200 ✓；含 `Assisted-by: pi coding agent (LLM)` + `Signed-off-by:` ✓。
- 补丁重放：`/tmp/rev379`（clone 自 `device/out/atl-upstream-send-r134-20261222/work`）`git checkout 2db8158` + `git am 0001 0002` → **rc=0**，`HEAD^{tree}=d162f797…` 与远端 `f8bf957^{tree}` **完全相同**。
- clang-format：`device/out/atl-upstream-r109-20261215/clang-format/build/bin/clang-format` 版本 `22.1.0-rc3`；`-Werror --dry-run $(find src -type f)` → **rc=0**（全 src 绿）。
- 远端 raw `WebView.java`（216 行）与本地 worktree `WebView.java` **diff 为空** ⇒ P0 重复声明确实在远端分支上。

**2) 代码正确性（0002）**
- JNI 名一致：Java `native native_runMainLoop(int)` ↔ `Java_android_webkit_WebView_native_1runMainLoop(JNIEnv*, jobject, jint)`（`android_webkit_WebView.c:41`），与同文件 `native_1constructor/loadUrl` 同风格；`@Export internalScriptDialog` 走 `J__WebView__internalScriptDialog` 生成头，签名一致 ✓。
- `android.os.SystemClock.uptimeMillis()` 存在且 JNI 已实现（`src/api-impl/android/os/SystemClock.java:141`、`src/api-impl-jni/android_os_SystemClock.c:14`）✓；master 上无同名 API 冲突（`WebChromeClient` 原为空类、无 `JsResult*`）。
- first-wins：`JsResult.cancel()/confirm()` 与 `JsPromptResult.confirm(String)` 守卫正确（`isHandled()` 前置，prompt 文本不会被后到 dismiss 覆盖）✓，与 `x86 run3`「点 OK 后 reload 再弹」相符。
- 超时/内存：`g_timeout_add` 源一次性 `G_SOURCE_REMOVE`，`g_main_loop_unref` 正确，无泄漏；`timeout_ms<=0` 兜底 1 ms；`scriptDialogWaitDepth` 用 `try/finally` 复位 ✓（语义缺口见 nit）。
- 无平台/产品特例，全部是通用 API 面 ✓。真实缺陷 = P0 重复声明（唯一编译级问题）。

**3) 规范/门禁**
- `upstream-gate verify --receipt device/out/atl-upstream-send-r135-20261222/latest.json --draft atl/webview/patches/atl-webview-dialogs-20261221/upstream/MR-DESCRIPTION.md` → **`[PASS] U22 receipt 校验通过`，rc=0**；receipt `generated_at=04:49:51Z`、`ttl_until=08:49:51Z`（现时 04:55Z，**TTL 内**）；`draft_sha256=inputs_sha256=509bdfc0…` 与 `MR-DESCRIPTION.md` 实算 sha256 一致；`counts={pass:21,warn:0,fail:0,skip:0}`、`rc=0`。
- 频率/条数：本轮只 `PUT` 已有 `!379` 描述 + 推第二 commit（`notes=0`，无新 MR/无评论）⇒ 同仓「每轮 ≤1 条」与 24h 频率滑线（r135 U12 `prs_24h=0 comments_24h=0`）均未触碰 ✓；Draft 保持 ✓。
- 探针读数可核：`atl/webview/reports/atl-func-webview-dialogs-20261221.md:84`（`js_alert/js_confirm×2/js_prompt` + `js_result url=atlprobe://dialog?yes=true&no=false&prompt=ATL-R132-REPLY`）✓。Accelerrace 前后读数与 `atl/webview/reports/atl-webview-dialogs-real-apk-20261222.md` `summary.tsv` 一致 ✓（但 PASS 臂有 abort，见 P1）。

**4) 拆分与边界**
- `/tmp/rev379base`（r127 baseline 6 文件副本）逐枚 `patch -p1 --dry-run --forward`：`P0 setOnDismissListener` **rc=0**、`P2 webviewclient-api-align` **rc=0**、`0002 async` **rc=0**（各自独立可打）✓；worker 树上显示 reversed 是因该树已应用三枚，属正常。
- P2 依赖的 `WebResourceRequest`、`android.net.Uri`、`Collections/Map` 在 r127 基线可用（`WebView.java:13-19` imports；worker 合并树 `ninja -C build` 100/100）✓。
- **建议（明确）**：① 0002 **保留在 !379**（它修的正是 0001 让 `confirm()` 永远 false / `prompt()` 丢答案的核心缺陷，拆走会让 0001 带已知错行为）；② P0（`setOnDismissListener`）**单独 MR 形态干净**（同文件不同面、无依赖，但需补 `git format-patch` 头与 SOB）；③ P2（WebViewClient 对齐）**应等独立 after 证据再投**——现有 confirm→reload 证据来自 P0+P1+P2 合并树，无法单独归因给 P2；④ 0001 与 `!359` 同改 `WebChromeClient.java/WebView.java`，合并后需 rebase（`atl/patches/.../upstream/README.md` 已记）。