# atl-webview-js-r110-20261215 — WebView JavaScript 接口（第 110 轮 lane C）

- 补丁：`0001-webview-javascript-interface.patch`（4 文件：`WebView.java`、`ValueCallback.java`、
  `android_webkit_WebView.c`、`generated_headers/android_webkit_WebView.h`）。
  - `WebView.evaluateJavascript(script, cb)` 由空函数改为走 `webkit_web_view_evaluate_javascript`
    （WebKitGTK 2.52.6），结果按 Android 约定 JSON 序列化（`jsc_value_to_json`），经 `@Export internalJsResult(String)`
    回调 `ValueCallback<String>.onReceiveValue`；`loadUrl("javascript:...")` 去前缀后走同一条路。
  - `android.webkit.ValueCallback` 由空接口 `public interface ValueCallback {}` 补成 `ValueCallback<T> { void onReceiveValue(T); }`
    （原先连方法都没有，App 的 `new ValueCallback<String>(){...}` 在 ATL 里无法被调用）。
- 探针：`probe/` 一份源码按 `ProbeData.DO_JS` 编两枚 APK（`atl-js-probe.apk` / `atl-js-blank.apk`）。
- 判据脚本：`scripts/atl-webview-js.sh`（三臂 `js-baseline` / `js-fixed` / `js-blank`，`--self-test` 全离线）。
- 夹具条件（三臂一致，不是 A/B 变量）：`WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1`（外层 bwrap 内 WebKit 嵌套沙箱
  起不来，r106 已定因）+ `ATL_UGLY_ENABLE_WEBVIEW=1`（WebView 真实现档，T105 决策⑤）。
  唯一变量 = ATL 前缀（未修基线前缀 vs 打了本补丁的新前缀）。
- 回退：删 `out/atl-webview-js-r110-20261215/`、`scripts/atl-webview-js.sh`、本目录即净；不写系统件、不改设备。
- 上游化：通用代码、无平台特例 ⇒ 该提（另轮按 T109 走；本轮零外发）。
