# atl-webview-dialogs-20261221 — ATL WebChromeClient JavaScript 对话框回调（第 132 轮）

> 补丁对象：r127 树快照（pin `b87f0455fda749b8138eba52dee45e0105861656` + r110 + r116 + r121 + r127；
> 历史证据根下 `device/out/atl-webview-state-r127-20261217/src/android_translation_layer`，只读）。
> **已投 MR `!379`**（2026-12-22，见 `upstream/SENT.md`；上游化草案与投递记录在 `upstream/`）。
> 投递时按 CI 同版 clang-format 修正 C 补丁 3 行格式（本地 r127 补丁 +119→+120，上游补丁 +123→+124）。

## 内容

| 文件 | 内容 |
|---|---|
| `0001-webchrome-js-dialogs.patch` | 主补丁：6 文件 +120/−0（r127 基线；含投递时 clang-format 修正）。`git apply --check` rc=0 |
| `0002-webview-async-jsdialog.patch` | r135/r136：异步 JsResult（单个嵌套 GMainLoop + 一次 deadline timeout + Java 侧 quit；30 s 超时；wait id 防 late quit 误伤）+ JsResult/JsPromptResult first-wins + `volatile` + 嵌套内层取消注释（4 文件；已作为 !379 第二 commit 投递 Draft）。`patch -p1 --dry-run` / `git apply --check` 对 r127 基线 rc=0 |
| `probe/AndroidManifest.xml`、`probe/java/com/example/atldialogprobe/DialogProbeActivity.java` | 判据探针（`ProbeData.DO_DIALOG` / `HAS_CLIENT` / `RETURN_FALSE` 四个变体：probe / blank / unhandled / falseclient） |
| `upstream/` | 面对上游 master `2db81583` 的干净补丁 + commit message + 已投 MR 描述 + 查重/现查记录 + `SENT.md`（MR `!379`） |

## 补了什么（矩阵行 9 WebView 余项：r121 §6.1 / r127 §6 列出的 `onJsAlert/onJsConfirm/onJsPrompt`）

改前现查（r127 基线树，只读）：

- `src/api-impl/android/webkit/WebChromeClient.java` 全文 **16 行**，只有 `onProgressChanged` / `onReceivedTitle` /
  `onConsoleMessage`（第 5/7/9 行），**没有** `onJsAlert` / `onJsConfirm` / `onJsPrompt`；
- `src/api-impl/android/webkit/` 下 **没有** `JsResult.java` / `JsPromptResult.java`（`ls | grep -E '^Js'` 空）；
- `src/api-impl-jni/widgets/android_webkit_WebView.c:156-160` 只连 `load-changed` / `decide-policy` / `notify::title` /
  `notify::estimated-load-progress`，**没有** `script-dialog`（WebKitGTK 6.0 有一等信号 `WebKitWebView::script-dialog` +
  `WebKitScriptDialog` API：`webkit_script_dialog_get_dialog_type/get_message/prompt_get_default_text/
  confirm_set_confirmed/prompt_set_text`，头文件 `/usr/include/webkitgtk-6.0/webkit/WebKitScriptDialog.h`）。

补丁（`0001-webchrome-js-dialogs.patch`，6 文件 +120 行；含投递时 clang-format 修正）：

1. 新增 `src/api-impl/android/webkit/JsResult.java`（27 行）：`public final void cancel()/confirm()`，包内读回
   `isConfirmed()/isHandled()`（与 `android.jar` API 35 `javap android.webkit.JsResult` 同签名）。
2. 新增 `src/api-impl/android/webkit/JsPromptResult.java`（15 行）：`public void confirm(String result)` + 包内
   `getStringResult()`（与 API 35 同签名）。
3. `WebChromeClient.java`（+12 行）：三个回调 `onJsAlert(WebView, String, String, JsResult)`、
   `onJsConfirm(WebView, String, String, JsResult)`、`onJsPrompt(WebView, String, String, String, JsPromptResult)`，
   默认 `return false`（与 AOSP 同形）。
4. `WebView.java`（+28 行）：`@Export String internalScriptDialog(int type, String message, String defaultValue)` —
   type 取 `WebKitScriptDialogType` 的序号（0=alert / 1=confirm / 2=prompt）；URL 用 r127 已有的 `url` 字段；
   未装 client 或 client 返回 false 时按取消/关闭处理（不弹默认 UI）；返回值编码 `1` / `0` / `1\n<text>`。
5. `src/api-impl/meson.build`（+2 行）：源表加 `JsPromptResult.java` 与 `JsResult.java`。
6. `android_webkit_WebView.c`（+36 行）：新增 `web_view_script_dialog()` 调
   `J__WebView__internalScriptDialog` 并按类型调 `webkit_script_dialog_confirm_set_confirmed`（confirm）/
   `webkit_script_dialog_prompt_set_text`（prompt；取消传 `NULL`），返回 `TRUE`；constructor 里连
   `g_signal_connect(webview, "script-dialog", ...)`。`ATL_UGLY_ENABLE_WEBVIEW` 门控与既有回调一致。

**@Export 影响**：新增一个 upcall ⇒ `handle_cache` BSS 变大（r121 §3.3 的构建一致性坑），所以
`--build-prefix` 同批重装 **3 个产物**（`api-impl.jar`、`natives/libtranslation_layer_main.so`、
`bin/android-translation-layer`），未修对照前缀也由同一棵树在打补丁前构建，两侧各自自洽。

## 判据探针（`probe/`）

`DialogProbeActivity` 建 `WebView` + 装 `WebChromeClient` 覆写三个回调（编译期 `@Override` 对着 API 35
`android.jar`，即签名契约），加载内联 JS：

```
alert('ATL-R132-ALERT');
confirm('ATL-R132-CONFIRM-YES');   // client: result.confirm()
confirm('ATL-R132-CONFIRM-NO');    // client: result.cancel()
prompt('ATL-R132-PROMPT','ATL-R132-DEFAULT');  // client: result.confirm('ATL-R132-REPLY')
prompt('ATL-R132-PROMPT-CANCEL','ATL-R132-DEFAULT2');  // client: result.cancel() ⇒ JS prompt 回 null
document.location = 'atlprobe://dialog?yes=..&no=..&prompt=..&prompt_cancel_null=..';
```

`WebViewClient.shouldOverrideUrlLoading` 拦下 `atlprobe://` 并打 `PROBE js_result url=...`，
因此同时验证 **回调被调 + 默认值/URL 传参 + confirm/prompt(确认与取消)返回值回到 JS**。
四变体只差 `ProbeData.DO_DIALOG` / `HAS_CLIENT` / `RETURN_FALSE`：
- `probe`（true/true/false）= 装 client（回调确认/取消并 `return true`）+ 加载页面；
- `blank`（false/true/false）= 只建 WebView（阴性对照）；
- `unhandled`（true/false/false）= 不装 WebChromeClient 但加载页面（无 client 分支：页面不阻塞、无 js_* 回调日志、
alert 被关闭 / confirm 与 prompt 按取消/null，期望 `PASS unhandled-dismissed-ok`）；
- `falseclient`（true/true/true）= 装 WebChromeClient 并覆写三个回调但 `return false`（client 返回 false 分支：
  回调日志照出 + `js_return type=... return=false` ×5，页面不阻塞、结果同取消/null，期望 `PASS falseclient-cancelled-ok`）。

标记：`PROBE onCreate do_dialog=...`、`PROBE content_view_set`、`PROBE js_alert/...`、`PROBE js_confirm/...`、
`PROBE js_prompt/... action=confirm|cancel ...`、`PROBE js_return type=alert|confirm|prompt return=false`、
`PROBE page_finished url=...`、`PROBE js_result url=...`、`PROBE dialog_skipped (negative control)`。
（`DialogProbeActivity` 里 `onPageStarted` 仍用 API 35 的 3 参 `@Override`，而 ATL 的 `WebViewClient` 走 2 参
`onPageStarted(WebView,String)` ⇒ 实测日志里不出现 `page_started` 行；判据不依赖它。
P2-2 前的探针源与 2026-12-21 已跑 APK 逐字节一致；P2-2 已加 prompt 取消与 unhandled 变体并重编到
`device/out/atl-webview-dialogs-p2-20261222/`；后续轮补 `falseclient` 变体并五臂重编/重跑到
`device/out/atl-webview-dialogs-falseclient-20261222/`（`--self-test` 81/81），均不覆盖历史
`device/out/atl-webview-dialogs-20261221/`。）

## 形态 / 上游判词

- 通用 API 面补齐（无平台/产品特例）；WebKitGTK 6.0 的 `script-dialog` 是一等信号；`JsResult` / `JsPromptResult` /
  三个回调签名与 `android.jar` API 35 同形 ⇒ 技术上**该提**。
- 按 **r133 §5** 新规（不再以「填能力矩阵」为由提 MR，候选须有**真实 APK 卡点 + 前后判据**）：本件已有自写探针五臂
  （81/81）**加上 2026-12-22 补的真实第三方 APK 卡点**（Accelerrace `org.asafonov.accelerace` v0.12，sha256
  `fe705a15…`；未修 `FAIL/dialog-callbacks-missing` ↔ 已修 `PASS/webview-dialogs-ok`；宿主 vscreen、**未上机**），
  判据脚本 `atl/webview/scripts/atl-webview-dialogs-real-apk.sh`（`--self-test` 32/32），详报
  `atl/webview/reports/atl-webview-dialogs-real-apk-20261222.md`；上游草案**仍未外发**（外发门未过），见 `upstream/README.md`。
  真实 App 上另发现独立 ATL 缺口：回调后 `AlertDialog.Builder.setOnDismissListener` 缺方法 ⇒ `NoSuchMethodError`
  （不在本 MR 面，已如实记在 MR 描述与报告）。**已于 2026-12-22 投递 MR `!379`**（`upstream/SENT.md`）。
- 与在飞第三方 **`!359`**（WebView JS 接口 / `evaluateJavascript` / console）**功能面不重叠**，但同改
  `WebChromeClient.java` / `WebView.java` ⇒ 合并后需 rebase（详见 `upstream/README.md`）。

## 限制（语义边界）

- 未处理 `WEBKIT_SCRIPT_DIALOG_BEFORE_UNLOAD_CONFIRM`（`onbeforeunload`），返回 `FALSE` 交回 WebKit 默认。
- 没有 client 或 client 返回 `false` 时直接按「取消/关闭」处理，不弹 AOSP 式默认对话框 UI；
  `onJsAlert` 恒返回已关闭（alert 无返回值）。
- prompt 取消通过 `webkit_script_dialog_prompt_set_text(dialog, NULL)` 表达（WebKitGTK 文档：非 OK 即 NULL）。
- `url` 用 r127 的 `WebView.url`（`internalLoadChanged` 记的最近一次 load URL；实测为 `about:blank`）。

## 回退

删 `device/out/atl-webview-dialogs-20261221/`、`atl/webview/scripts/atl-webview-dialogs.sh` 与本目录即净；r127 基线树/前缀全程只读未改。

## 重放（在主仓仓根执行；`HIST` = 历史证据根，本机路径不入库）

```bash
export HIST=<历史证据根>
export ATL_DIALOG_OUT=$HIST/device/out/atl-webview-dialogs-replay-20261222   # 新目录（默认 OUT 是历史冻结目录，护栏会拒）
export ATL_ART_OUT=$HIST/device/out/atl-20261204/src/art_standalone/out/host/linux-x86
export ATL_DIALOG_BASE_TREE=$HIST/device/out/atl-webview-state-r127-20261217/src/android_translation_layer
export ATL_DIALOG_BASE_PREFIX=$HIST/device/out/atl-webview-state-r127-20261217/prefix
bash atl/webview/scripts/atl-webview-dialogs.sh --self-test                                     # 81/81
timeout -k 20 900 bash atl/webview/scripts/atl-webview-dialogs.sh --build-prefix                # 同树先后构建未修/已修前缀（0001+0002）
timeout -k 20 300 bash atl/webview/scripts/atl-webview-dialogs.sh --build                       # 四枚探针 APK
ATL_HOST_DISPLAY=:1 timeout -k 20 600 bash atl/webview/scripts/atl-webview-dialogs.sh --run -t 40   # 五臂 → rc=0
```
