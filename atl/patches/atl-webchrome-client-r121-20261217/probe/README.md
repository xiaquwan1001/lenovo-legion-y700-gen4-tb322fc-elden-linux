# atl-webchrome-client-r121-20261217 — WebView WebChromeClient 回调（第 121 轮 lane A）

- 补丁：`0001-webchrome-client-callbacks.patch`（5 文件：新增 `android/webkit/ConsoleMessage.java`、
  `android/webkit/WebChromeClient.java`、`android/webkit/WebView.java`、`api-impl/meson.build`、
  `api-impl-jni/widgets/android_webkit_WebView.c`；+188/−1）。
  - 新增 `android.webkit.ConsoleMessage`（`message()/sourceId()/lineNumber()/messageLevel()` + 嵌套
    `MessageLevel{TIP,LOG,WARNING,ERROR,DEBUG}`，与 android.jar API 35 同形）：ATL 原先**整个类不存在**
    （App 编译期引用 `Landroid/webkit/ConsoleMessage;`）。
  - `WebChromeClient` 由空类（3 行）改为带三个回调的基类：`onProgressChanged(WebView,int)`、
    `onReceivedTitle(WebView,String)`、`boolean onConsoleMessage(ConsoleMessage)`（默认转发到
    `@Deprecated onConsoleMessage(String,int,String)` 并返回 false，与 AOSP 同形）。
  - `WebView.setWebChromeClient(client)`：由空函数改为保存字段；三个 `@Export` 回调桥：
    `internalConsoleMessage(String json)`（解析 `console.*` 钩子发来的 JSON → `ConsoleMessage`）、
    `internalProgressChanged(int)`、`internalReceivedTitle(String)`。
  - native 侧（`android_webkit_WebView.c`）：
    - `notify::title` → `webkit_web_view_get_title()` → `internalReceivedTitle`；
    - `notify::estimated-load-progress` → `*100` 四舍五入成 0..100 的 `int` → `internalProgressChanged`；
    - `console.*`：`DOCUMENT_START` 用户脚本 hook `console.log/info/debug/warn/error` → 经
      `window.webkit.messageHandlers.atlconsole.postMessage(JSON)` 发到注册的 script message handler
      → `internalConsoleMessage`（level 用 `ConsoleMessage.MessageLevel` 的 ordinal：TIP=0/LOG=1/WARNING=2/ERROR=3/DEBUG=4）。
    - 全部 `ATL_UGLY_ENABLE_WEBVIEW` 门控（与 r110/r116 一致）。
- 探针：`probe/` 一份源码按 `ProbeData.DO_CHROME` 编两枚 APK（`atl-chrome-probe.apk` / `atl-chrome-blank.apk`）。
  页面 HTML 带 `<title>ATL-R121-TITLE</title>` 与 `console.log('ATL-R121-CONSOLE')` / `console.error('ATL-R121-ERROR')`；
  `WebChromeClient` 三个回调把收到的值打成 `PROBE` 行（`chrome_title` / `chrome_console msg=… level=… line=… source=…` /
  `chrome_progress value=N`）。
- 判据脚本：`scripts/atl-webchrome-client.sh`（三臂 `chrome-baseline` / `chrome-fixed` / `chrome-blank`，`--self-test` 全离线）。
- 夹具条件（三臂一致，不是 A/B 变量）：`WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1`（外层 bwrap 内 WebKit 嵌套沙箱
  起不来，r106 定因）+ `ATL_UGLY_ENABLE_WEBVIEW=1`（WebView 真实现档，T105 决策⑤）。
  唯一变量 = ATL 前缀：`chrome-baseline` 跑对照前缀（r116 的 jar/.so + 已修构建的可执行件），
  `chrome-fixed`/`chrome-blank` 跑已修前缀（jar/.so/可执行件三个产物都来自本补丁树）。
- **构建一致性要点（本轮实测坑，供后续轮次）**：ATL 的 `handle_cache`（@Export 派生的 upcall 缓存）同时定义在
  可执行件 `bin/android-translation-layer` 与 `libtranslation_layer_main.so`，动态链接器统一按**可执行件**的
  BSS 大小存储。r116 前缀里的可执行件是 2026-12-07 构建（`nm -S` 大小 0x770=1904 B）；本补丁加了 3 个
  `@Export` 方法 ⇒ 新布局 0x798=1944 B，不换可执行件时 `handle_cache.WebView.internalReceivedTitle`（偏移 1920）
  正压到可执行件的 `stderr` 全局指针上 ⇒ 把 `FILE*` 当 jmethodID 用（实测 `JNI DETECTED ERROR … invalid jmethodID`，
  证据 `reports/artifacts/atl-r121-func-20261217/old-exe-handle-cache-crash.log`）。因此 `--build-prefix` 同时装
  可执行件，并让基线臂跑「同一可执行件 + r116 jar/.so」的对照前缀，保持单变量（diff 只差 2 个产物）。
- 已知边界（如实登记）：
  - `onConsoleMessage` 的 `lineNumber` 来自注入脚本 `new Error().stack` 的正则，只保证「有值」（实测 1），不保证
    与内联脚本行号逐字一致；`sourceId` = 页面 `location.href`（本夹具 = `about:blank`）。
  - `console.*` 钩子是纯 JS 注入（`DOCUMENT_START`）；WebKitGTK 6.0 的 `WebKitConsoleMessage` 只在
    **WebKitWebProcessExtension**（独立 web 进程扩展 .so）里可用，ATL 没有该扩展 ⇒ 不采用。
  - 只做 `console.log/info/debug/warn/error` 五档；`console.table/assert/group` 等未映射。
  - `onProgressChanged` 是 WebKit 的 `estimated-load-progress` 属性（实测 `10 → 100` 两次 notify），不是
    子资源字节进度；`onReceivedTitle` 只跟 `title` 属性（不处理 `onReceivedIcon` 等）。
  - `WebChromeClient` 其余回调（`onJsAlert`/`onCreateWindow`/`onShowFileChooser`/`onPermissionRequest`…）仍未做。
- 回退：删 `out/atl-webchrome-client-r121-20261217/`、`scripts/atl-webchrome-client.sh`、本目录即净；
  不改系统件、不改设备、不改历史前缀（`out/atl-webview-bridge-r116-20261216/prefix` 与基线树只读）。
- 上游化：通用代码、无平台特例 ⇒ 该提（另轮按 T109 走；本轮零外发）。
