# worker atl-gap-worker 交付补记：Accelerrace 缺口 P0/P1/P2（2026-12-22）

- **执行者**：子代理 `worker`（label `atl-gap-worker`，run `e860ed02-3b3c-440a-81a3-d55050f6ac4c`）。
- **状态**：**代码改动已完成（6 文件）**，但子代理在写补丁/报告前于 03:34Z 被网关 `429` 终止（`State: failed`），
  未产出其承诺的 patch 目录与报告；本文件为父会话按 `diff` 实测恢复并复核后的补记（不是 worker 自报）。
- **工作树**：`device/out/atl-webview-dialogs-20261221/src/android_translation_layer`（r127 + 0001；worker 直接改在树上）。
- **基线备份**：`/home/xuqianhui/atl-arm64/baseline-r127/`（6 个文件改前副本）。

## 改动（对 r127 baseline 的精确 delta）

| 优先级 | 文件 | 内容 | 落盘补丁 |
|---|---|---|---|
| P0 | `src/api-impl/android/app/AlertDialog.java` | `Builder.setOnDismissListener(OnDismissListener)` 转发到 `dialog.setOnDismissListener()` | `atl/api-impl/patches/atl-alertdialog-dismiss-20261222/0001-alertdialog-builder-setondismiss.patch` |
| P1 | `JsResult.java`、`JsPromptResult.java` | `confirm()/cancel()` **first-wins**（`handled` 置位后忽略后续调用，防 `OnDismissListener` 在按钮 confirm 后 cancel 覆盖）；prompt `confirm(String)` 同样守卫 | `atl/webview/patches/atl-webview-dialogs-20261221/0002-webview-async-jsdialog.patch` |
| P1 | `WebView.java`、`android_webkit_WebView.c` | `internalScriptDialog` 在 client 返回 true 后 `awaitScriptDialogResult`：50 ms 分片嵌套 `GMainLoop`（`native_runMainLoop`）等到 `isHandled()` 或 30 s 超时；超时打印 `ATL script dialog: timed out...` | 同上（0002，已并入 MR !379 第二 commit） |
| P2 | `WebViewClient.java`、`WebView.java`、`android_webkit_WebView.c` | API 35 签名对齐：`onPageStarted(WebView,String,Bitmap)` 3 参（转发旧 2 参）、`shouldOverrideUrlLoading(WebView,WebResourceRequest)`（内部 `NavigationRequest`），`canGoBack()/goBack()`；`decide_policy` 跳过 `WEBKIT_NAVIGATION_TYPE_BACK_FORWARD`，`programmaticLoadUrl` 防 `loadUrl`/`loadDataWithBaseURL` 自身导航递归进 `shouldOverrideUrlLoading` | `atl/webview/patches/atl-webview-client-r135-20261222/0001-webviewclient-api-align.patch` |

说明：P1 与 P2 都改 `WebView.java` / `android_webkit_WebView.c`，两个补丁各自独立基于 r127 baseline 生成（`patch -p1 --dry-run` 均 rc=0），
同时打在树上时上下文会相邻/重叠；arm64 实测树为基线 + 两份同时应用后的合并树（x86 树即合并态）。

## 父会话复核（实测）

1. **补丁生成/回放**：`baseline-r127` 逐文件 `diff -u` 生成 3 份补丁；对 baseline 副本 `patch -p1 --dry-run` 三枚全部 ok。
   合并态与 worker 工作树 `diff -rq` 除 `.git` 外无差异。
2. **x86 编译**：在 `device/out/atl-webview-dialogs-20261221/src/android_translation_layer` 重跑 `ninja -C build`（100/100 ok），
   产物拷进新前缀 `device/out/atl-webview-dialogs-20261222-x86/prefix`（硬链副本，不写历史 `prefix`）。
3. **x86 真 APK（Accelerrace sha256 fe705a15…）**：
   - 无点击 `run1`：窗口命中 `Accelerrace` 与 `asafonov.org`，`showing the Dialog` 出现，超时 124；
   - 点击 OK（`run3`，xdotool 在对话框窗口 (74,30) 点左键）：`dismissing the Dialog` 后 **16 s 内第二次 `making an AlertDialog$Builder` / `showing the Dialog`**，
     证明 `confirm()` 返回 true → `confirm('Game over. Start again?')` 为真 → `location.reload()` 游戏重开再次撞车弹窗；
     日志：`device/out/atl-webview-dialogs-20261222-x86/run3/org.asafonov.accelerace_12/raw/atl.log`（清洗副本 `run3-clean-atl.log`）。
4. **arm64 编译/上机**：见 `atl/runtime/reports/atl-arm64-accelerace-real-apk-20261222.md`；平板 aarch64 日志显示
   `onJsConfirm` / `setOnDismissListener called` / `showing the Dialog`，无 `NoSuchMethodError`、无 abort，无点击 30 s 后
   `ATL script dialog: timed out...` 且进程自然到 timeout（rc=124）。

## 遗留 / 边界

- P0 与 P2 尚未投递上游（同仓每轮 ≤1 条；本轮只更新 `!379` Draft）。P2 仍缺独立真实 APK after 判据。
- P1 补丁未含 `JsResult` 在 app 显式 `cancel()` 后再 `confirm()` 的 UI 侧测试（first-wins 逻辑由 `run3` reload 与代码审阅覆盖）。
