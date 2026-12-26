# atl-webview-bridge-r116-20261216 — WebView JavaScript 桥（addJavascriptInterface，第 116 轮 lane A）

- 补丁：`0001-webview-javascript-bridge.patch`（4 文件：新增 `android/webkit/JavascriptInterface.java`、
  `android/webkit/WebView.java`、`api-impl-jni/widgets/android_webkit_WebView.c`、
  `api-impl-jni/generated_headers/android_webkit_WebView.h`）。
  - 新增 `android.webkit.JavascriptInterface` 注解（`@Retention(RUNTIME)`，`@Target(METHOD)`）：ATL 原先**整个类不存在**
    （App 编译期引用 `Landroid/webkit/JavascriptInterface;`）。
  - `WebView.addJavascriptInterface(object, name)` 由「只有 OctoDroid 专用的 `onRenderingDone` HACK」改为真桥：
    收集 `object.getClass().getMethods()` 里带 `@JavascriptInterface` 的方法名（去重），生成一段
    `(function(){window["<name>"]={ "<m>":function(){window.webkit.messageHandlers.atlbridge.postMessage(
    JSON.stringify({name,method,args:Array.prototype.slice.call(arguments)}));},…};})();`
    交给 native 作为 `DOCUMENT_START` 用户脚本注入；没有注解方法时不注入任何东西（与 Android 语义一致）。
  - `removeJavascriptInterface(name)` 由空函数改为「注销派发 + `delete window[<name>]`」。
  - `@Export void internalJsMessage(String json)`（native 回调）：自带最小 JSON 解析（不依赖 `android.util.JsonReader`，
    后者依赖 api-impl 里没有的 `libcore.internal.StringPool`）+ 反射派发：只调带 `@JavascriptInterface` 的同名同参数个数方法，
    参数按 `String/int/long/double/float/boolean` 强转，失败打一行 `ATL jsBridge: …`（不抛给主循环）。
  - native 侧：`webkit_web_view_get_user_content_manager()` 上 `script-message-received::atlbridge` 信号 →
    `jsc_value_to_string` → `J__WebView__internalJsMessage`；`native_addJavascriptInterface(widget, script)` 把脚本挂到
    `WebKitUserContentManager`（`WEBKIT_USER_CONTENT_INJECT_TOP_FRAME` + `WEBKIT_USER_SCRIPT_INJECT_AT_DOCUMENT_START`）。
    全部 `ATL_UGLY_ENABLE_WEBVIEW` 门控（与 r110 一致）。
- 探针：`probe/` 一份源码按 `ProbeData.DO_BRIDGE` 编两枚 APK（`atl-bridge-probe.apk` / `atl-bridge-blank.apk`）。
  页面脚本调用 `window.ATLAndroid.echo('ATL-R116-BRIDGE')` / `add(40, 2)`（带 `@JavascriptInterface`）与
  `notExposed()`（不带注解，绝不应被调）；`onPageFinished` 里用 `evaluateJavascript("typeof window.ATLAndroid")`
  读回 `"object"` / `"undefined"`。
- 判据脚本：`scripts/atl-webview-bridge.sh`（三臂 `bridge-baseline` / `bridge-fixed` / `bridge-blank`，`--self-test` 全离线）。
- 夹具条件（三臂一致，不是 A/B 变量）：`WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1`（外层 bwrap 内 WebKit 嵌套沙箱
  起不来，r106 定因）+ `ATL_UGLY_ENABLE_WEBVIEW=1`（WebView 真实现档，T105 决策⑤）。
  唯一变量 = ATL 前缀（未修基线前缀 = r110 前缀 vs 打了本补丁的新前缀）。
- 已知边界（如实登记）：桥调用**单向**（JS→Java 无返回值；Android 原 API 是同步返回，WebKit 的
  `script-message-handler-with-reply` 只给 Promise ⇒ 本轮不做返回值）；不注入 `@JavascriptInterface` 之外的方法；
  页内 `window.ATLAndroid` 在 `addJavascriptInterface` 调用后才注册的文档生效（doc start 注入，已加载页面需 reload）。
- 回退：删 `out/atl-webview-bridge-r116-20261216/`、`scripts/atl-webview-bridge.sh`、本目录即净；不写系统件、不改设备。
- 上游化：通用代码、无平台特例 ⇒ 该提（另轮按 T109 走；本轮零外发）。
