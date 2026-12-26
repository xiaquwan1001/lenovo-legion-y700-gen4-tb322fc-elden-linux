# 调研简报：ATL × Accelerrace（`org.asafonov.accelerace` 0.12）JS confirm 对话框缺口

> 性质：**只读调研**（未改仓内源码/补丁/脚本/报告；未写设备）。  
> 证据根：`device/out/atl-webview-dialogs-real-apk-20261222/`、`device/out/atl-r96/upstream-src/`、`device/out/atl-webview-state-r127-20261217/`、`device/out/atl-webview-dialogs-20261221/`。  
> 上游快照：`2db81583224fa23503ef38ada9dcc25340a5652a`；已修前缀基线：`device/out/atl-webview-dialogs-20261221/prefix`（r132 JS 对话框补丁）。

---

## 0. 结论先行（一页内）

1. **直接卡点**确认为 `AlertDialog.Builder.setOnDismissListener` 缺失：
   `MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:63)` 调用
   `Builder.setOnDismissListener(DialogInterface$OnDismissListener)`，ATL 的
   `android.app.AlertDialog$Builder` 无此方法，ART 报
   `NoSuchMethodError: No virtual method setOnDismissListener(...)Landroid/app/AlertDialog$Builder;`
   → `JNI DETECTED ERROR` → abort（`atl_rc=134`）。证据：
   `run-real-fixed/org.asafonov.accelerace_12/raw/atl.log:149-150,960-966`。
2. **最小修法很小且不改 native**：`android/app/AlertDialog.java:150-152`（Builder 的
   `setOnCancelListener` 旁）加一个转发到 `Dialog.setOnDismissListener` 的方法即可。
   `Dialog` 侧已具备完整生命周期：字段、`setOnDismissListener`、`dismiss()` 里延迟 10 ms 调用
   `onDismissListener.onDismiss(Dialog.this)`。已核对 `AlertDialog.setButton` 点击路径、窗口关闭
   路径、`cancel()` 路径都会经过 `dismiss()`。
3. **但只修 `Builder.setOnDismissListener` 只能到「对话框可显示 / 可点击 / 不再 NoSuchMethodError/abort」；
   `confirm()` 返回 true 与 `location.reload()` 仍不会发生**。直接代码证据：
   - `WebView.internalScriptDialog`（r132 已修树 `WebView.java:262-266`）在
     `webChromeClient.onJsConfirm(...)` 返回后**立刻**读 `result.isHandled()`；
   - Accelerrace 的 `onJsConfirm` 只 `new AlertDialog.Builder(...).create().show(); return true;`
     （`MyWebChromeClient.java:43-74`），**没有同步调用** `result.confirm()/cancel()`；
   - 因此 `isHandled()==false` → `internalScriptDialog` 立刻返回 `"0"`，JS `confirm(...)` 得到 `false`
     → `main.js:400-401` 的 `if (confirm('Game over. Start again?')) location.reload()` 跳过 reload。
   - 同时按钮点击路径会 `onClick` 里 `result.confirm()` 后由 `AlertDialog.setButton` 调 `dismiss()`，
     10 ms 后 `OnDismissListener.onDismiss()` 又调 `result.cancel()`（`MyWebChromeClient.java:50-68`）；
     ATL `JsResult` 目前无「先到先得」保护（`JsResult.java:9-17` 直接覆盖 `confirmed`），若将来做异步
     等待，需一并处理这个覆盖竞争。
   **结论**：若验收目标是「显示对话框 + 点击完成且不崩」，Builder 最小补丁足够；若要「confirm 返回
   true 并 reload」，必须另行把 `JsResult`/`internalScriptDialog` 改为异步等待（嵌套 GTK
   `GMainLoop` 等到 result 完成），属于 WebView JS 对话框面的后续工作，不在 Builder 最小补丁内。
4. **验证**：用现有 r132 前缀（A 臂）与只加 Builder 补丁的同树前缀（B 臂）做单变量 A/B；建议只替换
   `api-impl.jar`（本次改动无 `@Export`、无 native 符号变化，`Dialog` 已有实现），验证日志里
   `NoSuchMethodError` 从有到无、`showing the Dialog` 从无到有、`atl_rc=134` 不再是 134、出现
   `asafonov.org` 对话框窗口并可点击消失。**当前旧脚本的 `real-fixed` 判据不足以自动证明「对话框显示」，
   应新增/扩展判据**。reload 在当前 r132 上预计仍然不会发生（见上条）。
5. **上游形态**：`Builder.setOnDismissListener` **适合独立成一枚 MR**（与 !379 的 6 个 WebView 文件
   无交集，API 面是 `android.app.AlertDialog`，独立可测）；但按 **同仓每轮 ≤1 条**（`PITFALLS #847`）
   与 **!379 在 2026-12-22 已投 opened**，本轮不能同仓再投第二枚，默认排到下一轮/日期；按 **r133 §5**
   必须补本缺口自己的真实 APK 前后判据（当前只有 before：NoSuchMethodError/rc=134，after 尚未跑）。
   不建议并入 !379（除非维护者要求）；!379 描述已把它如实记为独立缺口。
6. **其他缺口优先级**（详见 §6）：  
   - **P1** `WebViewClient.shouldOverrideUrlLoading(WebView, WebResourceRequest)`：Accelerrace 自己的
     `MyWebViewClient.java:12` 就覆写了这个 API 35 重载，但 ATL `WebViewClient` 只有 `(WebView,String)`，
     该 override 是死代码；直接关联本 APK（但接线要防初始 load/reload 递归）。  
   - **P2** `onPageStarted(WebView,String,Bitmap)` 3 参签名修正：ATL 只有 2 参（API 35 仅 3 参），小而明确，
     但 Accelerrace 未覆写它、无本 APK 卡点；可作为 WebViewClient 签名面一起做。  
   - **P3** `shouldInterceptRequest`（+ `WebResourceResponse`）：影响 Capacitor/`WebViewAssetLoader`
     候选，但缺类 + 缺原生资源拦截，工作量大且目前无单枚真实 APK 前后证据。  
   - **P4** Cordova `android-asset://` 白名单：ATL 改写 URI scheme 触发 Cordova 白名单，现实 APK
     `io.github.lufte.lona` 已观测，但修法涉及协议层，优先级最低/最不确定。

---

## 1. 对话框路径 API 清单 × ATL 源码逐项对照

### 1.1 Accelerrace 源码调用点

- `MainActivity.java:32-34`：`setWebViewClient(new MyWebViewClient())`、
  `setWebChromeClient(new MyWebChromeClient())`、`loadUrl("file:///android_asset/index.html")`。
- `MyWebChromeClient.java:16-40/42-74/76-112`：三个 `@Override` 覆写
  `onJsAlert/onJsConfirm/onJsPrompt`；每个都 `new AlertDialog.Builder(view.getContext())`
  → `setTitle("asafonov.org")` → `setMessage(message)` →
  `setPositiveButton("OK", OnClickListener)` →（confirm/prompt）`setNegativeButton("Cancel", ...)` →
  `setOnDismissListener(OnDismissListener)` → `create()` → `show()`；prompt 还 `setView(EditText)`。
- `MyWebViewClient.java:11-24`：覆写 `shouldOverrideUrlLoading(WebView, WebResourceRequest)`；
  内用 `request.getUrl()`，对 `https` 起外部 `Intent`，其余 `view.loadUrl(url)` 并 `return true`。
- `main.js:396-402`：`onGameOver()` 里 `if (confirm('Game over. Start again?')) { location.reload() }`；
  撞车后自动触发，无需点击（见 `atl/webview/reports/atl-webview-dialogs-real-apk-20261222.md` §0/§1）。

### 1.2 逐项对照（ATL 以 r132 已修树 `device/out/atl-webview-dialogs-20261221/src/android_translation_layer/src/api-impl/` 为准；上游 master `device/out/atl-r96/upstream-src/.../api-impl/` 的 `AlertDialog.java`/`Dialog.java` 与 r127 基线逐字相同，已 `diff -u` 确认）

| # | 调用点 | AOSP API 35 精确签名 | ATL 现状（file:line） | 判定 |
|---|---|---|---|---|
| 1 | `MyWebChromeClient.java:44/18/81` `new AlertDialog.Builder(Context)` | `AlertDialog$Builder(Context)` | `AlertDialog.java:65-68`（另有 `Builder(Context,int)` :70-72） | 已有；日志打出 `making an AlertDialog$Builder...`（`atl.log:130`） |
| 2 | `.setTitle("asafonov.org")` :45 | `AlertDialog$Builder setTitle(CharSequence)` | `AlertDialog.java:112-116` | 已有（`atl.log:144`） |
| 3 | `.setMessage(message)` :46 | `AlertDialog$Builder setMessage(CharSequence)` | `AlertDialog.java:122-126`；`AlertDialog.setMessage` :34-37 | 已有（`atl.log:145-146`） |
| 4 | `.setView(input)` :84（仅 prompt） | `AlertDialog$Builder setView(View)` | `AlertDialog.java:132-135`；`AlertDialog.setView` :57-60 | 已有（本次未走到） |
| 5 | `.setPositiveButton("OK", OnClickListener)` :47 | `AlertDialog$Builder setPositiveButton(CharSequence, DialogInterface$OnClickListener)` | `AlertDialog.java:78-82` → `AlertDialog.setButton` :39-50 | 已有（`atl.log:147`） |
| 6 | `.setNegativeButton("Cancel", OnClickListener)` :55 | `AlertDialog$Builder setNegativeButton(CharSequence, DialogInterface$OnClickListener)` | `AlertDialog.java:84-88` | 已有（`atl.log:148`） |
| 7 | **`.setOnDismissListener(OnDismissListener)` :63** | **`AlertDialog$Builder setOnDismissListener(DialogInterface$OnDismissListener)`** | **无此方法**；Builder 仅有 `setOnCancelListener(OnCancelListener)` :150-152（空实现 `return this;`） | **缺失 → 当前 `NoSuchMethodError`/ART abort 点**（`atl.log:149-150,960-966`） |
| 8 | `.create()` :71 | `AlertDialog create()` | `AlertDialog.java:154-156` | 已有 |
| 9 | `.show()` :72 | `AlertDialog show()` | `AlertDialog.java:158-161` → `Dialog.show()` :93-136 | 已有，但本次在 #7 已 abort，未执行到 show |
| 10 | 匿名 `DialogInterface.OnDismissListener` :64 | `interface DialogInterface$OnDismissListener { void onDismiss(DialogInterface); }` | `DialogInterface.java:18-20`（方法签名匹配） | 接口已有且匹配（app 匿名类的 `onDismiss(DialogInterface)` 可正常实现） |
| 11 | 匿名 `DialogInterface.OnClickListener` :48/56 | `interface DialogInterface$OnClickListener { void onClick(DialogInterface,int); }` | `DialogInterface.java:21-24` | 已有且匹配 |
| 12 | （未调用）`DialogInterface.OnCancelListener` | `interface ... { void onCancel(DialogInterface); }` | `DialogInterface.java:28-29` **空接口**；`Dialog.setOnCancelListener` :83 no-op；`Builder.setOnCancelListener` :150-152 no-op | **签名不符/无实现**（本 APK 不涉及，但属相邻 API 缺口） |
| 13 | `Dialog.setOnDismissListener`（由 #7 转发目标） | `Dialog setOnDismissListener(DialogInterface$OnDismissListener)` | `Dialog.java:85-87`（字段 :35） | 已有 |
| 14 | `Dialog.dismiss()`（`AlertDialog.setButton` :45-46 调用） | `void dismiss()` | `Dialog.java:142-157`；点击 wrapper：`AlertDialog.java:42-48`（先 `listener.onClick` 再 `dismiss()`） | 已有；`dismiss()` 会 `postDelayed` 10 ms 后 `nativeClose` + `onDismissListener.onDismiss(Dialog.this)` :149-156 |
| 15 | `AlertDialog.setButton` 的 `Button` 实现 | `void setButton(int, CharSequence, DialogInterface$OnClickListener)` | `AlertDialog.java:39-50` | 已有，且日志已走到这里 |
| 16 | `WebView.setWebViewClient/setWebChromeClient/loadUrl` | API 35 对应签名 | `WebView.java`（r127/patched 均有；`WebView.java:157-165` loadUrl） | 已有 |
| 17 | `WebSettings.setJavaScriptEnabled/setDomStorageEnabled/setCacheMode` | API 35 对应签名 | `WebSettings.java:26,64,32`（全部空实现 no-op） | 签名在、行为 no-op；本路径页面仍由 WebKit 默认开启 JS 运行 |
| 18 | `MainActivity.java:65` `WebView.evaluateJavascript(String, ValueCallback<String>)` | `void evaluateJavascript(String, ValueCallback<String>)` | `WebView.java:189-192`（r110 本地能力，r127 树在） | 已有（非对话框路径） |
| 19 | `MainActivity.java:39-40` `canGoBack()/goBack()` | `boolean canGoBack()` / `void goBack()` | 当前 patched `WebView.java` 无这两个方法（`grep` 无命中） | 缺失（非对话框路径；`onBackPressed` 触发，未在本次日志出现） |
| 20 | `MyWebViewClient.java:12` 覆写 `shouldOverrideUrlLoading(WebView, WebResourceRequest)` | `boolean shouldOverrideUrlLoading(WebView, WebResourceRequest)`（另一重载 `(WebView,String)` 也在 API 35） | `WebViewClient.java:6-8` **只有 String 重载**；`WebView.java:90-92` 也只调 String 重载 | **缺失重载**：app 的 2 参 override 是死代码；不会抛 NoSuchMethodError（是覆写而非直接调用） |
| 21 | `MyWebViewClient.java:13` `WebResourceRequest.getUrl()` | `Uri getUrl()` | `WebResourceRequest.java:5-11` 接口存在（含 `getUrl/isForMainFrame/isRedirect/hasGesture/getMethod/getRequestHeaders`），无具体实现/构造点 | 接口签名在；因 #20 未接入，本 APK 路径未使用 |
| 22 | （探针/其他 App 用）`onPageStarted(WebView,String,Bitmap)` | **仅 3 参** `void onPageStarted(WebView, String, Bitmap)`（本机 `android-35/android.jar` `javap` 确认没有 2 参） | `WebViewClient.java:4` 只有 2 参 `onPageStarted(WebView,String)`；`WebView.java:83` 调用 2 参 | **签名不符**：标准 3 参 override 永远不会被调用（公开探针 `DialogProbeActivity.java:95` 用 3 参即无 `page_started`，见 `review-atl-webview-dialogs-20261221.md` §4） |
| 23 | （Capacitor 类）`shouldInterceptRequest` | `WebResourceResponse shouldInterceptRequest(WebView, WebResourceRequest)` 与 `(WebView, String)` | `WebViewClient.java:1-9` 无；`src/api-impl/android/webkit/` 下无 `WebResourceResponse.java`；C 侧无资源拦截回传 | 缺失（无具体真实 APK 前后判据） |
| 24 | `WebChromeClient.onJsAlert/onJsConfirm/onJsPrompt` | `boolean onJsAlert/onJsConfirm(WebView,String,String,JsResult)`、`boolean onJsPrompt(WebView,String,String,String,JsPromptResult)` | `WebChromeClient.java:17-27`（r132 补丁已加，签名逐字匹配） | 已有（r132 补丁；`atl.log` 栈帧确认被调用） |
| 25 | `JsResult.confirm()/cancel()`、`JsPromptResult.confirm(String)` | `final void confirm()/cancel()`、`void confirm(String)` | `JsResult.java:9-17`；`JsPromptResult.java:6-9` | 公开签名匹配；**但内部是同步布尔读取（见 §3.3/§4 语义限制），且无 AOSP `ResultReceiver`/异步等待** |

### 1.3 日志实证（`run-real-fixed/.../raw/atl.log`）

- `atl.log:130`：`making an AlertDialog$Builder as we speak, my word!`
- `atl.log:144-148`：`setTitle 'asafonov.org'` / `setMessage 'Game over. Start again?'` /
  `AlertDialog setMessage ...` / `setPositiveButton 'OK'` / `setNegativeButton 'Cancel'`
  —— 说明 `onJsConfirm` 回调本体、Builder 链前六步均已在 ATL 上执行。
- `atl.log:149-150`：
  ```
  JNI DETECTED ERROR IN APPLICATION: JNI CallVoidMethod called with pending exception
  java.lang.NoSuchMethodError: No virtual method setOnDismissListener(Landroid/content/DialogInterface$OnDismissListener;)Landroid/app/AlertDialog$Builder; in class Landroid/app/AlertDialog$Builder; ...
    at boolean org.asafonov.accelerace.MyWebChromeClient.onJsConfirm(...) (MyWebChromeClient.java:63)
  ```
- `atl.log:960-966`：`Fault message` 同文 + 栈帧
  `MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:63)`、
  `android.webkit.WebView.internalScriptDialog(WebView.java:264)`，末行 `atl_rc=134`。
- 备注：`atl.log:136-142` 的 `W/PackageParser Exception reading null ... at ...MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:44)` 是
  `AlertDialog` 构造里 `ATLLoadedApp.getSystemApplication()` 打出的良性异常栈（`AlertDialog.java:25`），
  现有 `atl-webview-dialogs-real-apk.sh` 的 PASS 判据借用了这组栈帧作为「回调命中」证据；它不等于
  `NoSuchMethodError` 的致命 abort 栈。后续做 Builder A/B 时不要把它误当致命错误。

---

## 2. AOSP API 35 精确签名（本机 `android-35/android.jar` `javap` + AOSP 源码）

> javap 命令：`javap -classpath /home/xuqianhui/android-dev/sdk/platforms/android-35/android.jar <类>`。  
> AOSP 源码只读来源（2026-12-22 通过默认代理 `curl` 获取）：
> - `https://android.googlesource.com/platform/frameworks/base/+/refs/heads/android15-release/core/java/android/app/AlertDialog.java`
> - `https://android.googlesource.com/platform/frameworks/base/+/refs/heads/android15-release/core/java/android/webkit/JsResult.java`

### 2.1 缺口/相关类的精确签名

```java
// android.app.AlertDialog$Builder（API 35 javap 原文）
public android.app.AlertDialog$Builder setOnDismissListener(
        android.content.DialogInterface$OnDismissListener);
public android.app.AlertDialog$Builder setOnCancelListener(
        android.content.DialogInterface$OnCancelListener);
public android.app.AlertDialog create();
public android.app.AlertDialog show();

// android.app.Dialog
public void setOnDismissListener(android.content.DialogInterface$OnDismissListener);
public void dismiss();
public void cancel();
public void show();

// android.content.DialogInterface$OnDismissListener
public abstract void onDismiss(android.content.DialogInterface);

// android.content.DialogInterface$OnCancelListener（ATL 是空接口）
public abstract void onCancel(android.content.DialogInterface);

// android.webkit.WebViewClient
public void onPageStarted(android.webkit.WebView, java.lang.String, android.graphics.Bitmap);
public boolean shouldOverrideUrlLoading(android.webkit.WebView, java.lang.String);
public boolean shouldOverrideUrlLoading(android.webkit.WebView, android.webkit.WebResourceRequest);
public android.webkit.WebResourceResponse shouldInterceptRequest(
        android.webkit.WebView, android.webkit.WebResourceRequest);
public android.webkit.WebResourceResponse shouldInterceptRequest(
        android.webkit.WebView, java.lang.String);

// android.webkit.WebChromeClient
public boolean onJsAlert(android.webkit.WebView, java.lang.String, java.lang.String, android.webkit.JsResult);
public boolean onJsConfirm(android.webkit.WebView, java.lang.String, java.lang.String, android.webkit.JsResult);
public boolean onJsPrompt(android.webkit.WebView, java.lang.String, java.lang.String, java.lang.String, android.webkit.JsPromptResult);

// android.webkit.WebView（与本 APK 相关）
public boolean canGoBack();
public void goBack();
public void evaluateJavascript(java.lang.String, android.webkit.ValueCallback<java.lang.String>);
```

### 2.2 AOSP `AlertDialog.Builder.setOnDismissListener` 语义（源码原文）

`android15-release/core/java/android/app/AlertDialog.java`：

```java
public Builder setOnDismissListener(OnDismissListener onDismissListener) {
    P.mOnDismissListener = onDismissListener;
    return this;
}
...
// in Builder.create():
dialog.setOnCancelListener(P.mOnCancelListener);
dialog.setOnDismissListener(P.mOnDismissListener);
```

→ ATL 的 Builder 在构造时已经持有一个 `AlertDialog dialog`（`AlertDialog.java:62-68`），
所以最小实现直接把 listener 转发到 `dialog.setOnDismissListener(...)` 与 AOSP `create()` 的最终效果等价
（并且也覆盖 ATL 的 Builder 直接 `show()` 路径）。

### 2.3 AOSP `JsResult` 语义（对比用）

`android15-release/core/java/android/webkit/JsResult.java`：`confirm()/cancel()` 只设 `mResult`
并调 `wakeUp()` → `mReceiver.onJsResultComplete(this)`；即 AOSP 的 `JsResult` 是**异步完成通知**
（WebView provider 等待它），并不要求在 `onJsConfirm` 调用栈内同步完成。ATL r132 的
`JsResult.java:3-27` 没有 receiver/等待机制，`WebView.internalScriptDialog` 同步读取 `isHandled()`，
这是 §0 第 3 条 reload 无法发生的根因。

---

## 3. `AlertDialog.Builder.setOnDismissListener` 最小实现方案

### 3.1 具体 file:line 改动建议

目标文件（三处树同一内容；上游 master 快照与 r127 基线已 `diff` 无差异）：

- r132 已修树：`device/out/atl-webview-dialogs-20261221/src/android_translation_layer/src/api-impl/android/app/AlertDialog.java`
- r127 基线：`device/out/atl-webview-state-r127-20261217/src/android_translation_layer/src/api-impl/android/app/AlertDialog.java`
- 上游 master 快照：`device/out/atl-r96/upstream-src/android_translation_layer/src/api-impl/android/app/AlertDialog.java`

在 `AlertDialog.java:150-152` 的 `setOnCancelListener` 之后、`:154` 的 `create()` 之前插入：

```java
		public Builder setOnDismissListener(OnDismissListener onDismissListener) {
			System.out.println("AlertDialog.Builder setOnDismissListener called");
			dialog.setOnDismissListener(onDismissListener);
			return this;
		}
```

- 类型名直接用 `OnDismissListener`（与同处 `OnCancelListener` 同源：`AlertDialog implements DialogInterface`，
  静态内嵌 `Builder` 可继承该嵌套类型；若编译器有歧义可写 `DialogInterface.OnDismissListener`）。
- 日志行与既有 `setTitle/setMessage/setPositiveButton/setNegativeButton` 的 `System.out.println` 风格一致，
  同时给验证提供机判标记。
- **不需要改 `Dialog.java`**：`Dialog.java:35` 已有字段、`:85-87` 已有 setter、`:149-156` 的 `dismiss()` 已调用
  `onDismissListener.onDismiss(Dialog.this)`。
- 不需要改 `meson.build`（没有新增 Java 文件）或 native 代码（没有新增 native 方法/`@Export` upcall）。

### 3.2 补丁草案（统一 diff，未落盘；对 r132 树 / r127 树 / 上游 master 同一 hunk）

```diff
diff --git a/src/api-impl/android/app/AlertDialog.java b/src/api-impl/android/app/AlertDialog.java
--- a/src/api-impl/android/app/AlertDialog.java
+++ b/src/api-impl/android/app/AlertDialog.java
@@ -149,6 +149,12 @@ public class AlertDialog extends Dialog implements DialogInterface {
 
 		public Builder setOnCancelListener(OnCancelListener onCancelListener) {
 			return this;
 		}
 
+		public Builder setOnDismissListener(OnDismissListener onDismissListener) {
+			System.out.println("AlertDialog.Builder setOnDismissListener called");
+			dialog.setOnDismissListener(onDismissListener);
+			return this;
+		}
+
 		public AlertDialog create() {
 			return dialog;
 		}
```

### 3.3 dismiss/cancel 路径的触发矩阵（基于现有 ATL 源码，改前已存在）

| 路径 | 源码证据 | 是否触发 `Dialog.onDismissListener` |
|---|---|---|
| AlertDialog 正/负/中性按钮点击 | `AlertDialog.java:42-48`：`button.setOnClickListener` 的 `onClick` 先 `listener.onClick(AlertDialog.this, whichButton)`，随后 `dismiss();` | **是**：`Dialog.dismiss()` 在 10 ms 后 `nativeClose` 再 `onDismissListener.onDismiss(Dialog.this)`（`Dialog.java:149-156`） |
| 窗口关闭按钮（WM close-request） | `android_app_Dialog.c:11-17` `on_close_request` → `J__DialogInterface__dismiss(env, jobj)` | **是**（走 `Dialog.dismiss()`） |
| 触摸对话框外部关闭 | `android_app_Dialog.c` `on_touch_outside` 调 `dismiss()`；是否安装 controller 取决于 `Dialog.show()` 读取 `Window_windowCloseOnTouchOutside`（`Dialog.java:105-107,163-165`） | **是**（若该属性为真） |
| `Dialog.cancel()` / `AlertDialog.cancel()` | `Dialog.java:218-220` `cancel()` 直接调用 `dismiss()` | **是**（`Dialog.cancel()` 无单独 `OnCancelListener` 触发；`OnCancelListener` 仍为空/未接线） |
| `Dialog.hide()` | `Dialog.java:212-215` 只 `nativeClose`，不调 `dismiss()`/listener | **否**（与 Android `hide()` 语义一致：hide ≠ dismiss） |
| 同一 dialog 多次 `dismiss()` | `Dialog.java:149-156` 每次 `dismiss()` 都 post 一个延迟 runnable | 每次都可能触发（无幂等门，现有行为；对本 APK 只点一次无影响） |

**注意（未来异步语义的竞争）**：Accelerrace 同时设置了 `OnClickListener`（OK→`result.confirm()`）
与 `OnDismissListener`（`onDismiss`→`result.cancel()`）。当前 ATL 按钮点击顺序是
`onClick()` → `dismiss()` → 10 ms → `onDismiss()`。在同步版 `internalScriptDialog` 下 result 早已被读走，
覆盖无影响；但若做异步 JsResult，必须先修 `JsResult` 使 `confirm()/cancel()` 只认第一次调用
（first-wins），或在 `onDismiss` 前完成读取，否则 OK 的 `confirm()` 会被 10 ms 后的 `cancel()` 覆盖。

### 3.4 预期行为与仍未知项

- 预期（推断，基于代码顺序）：`setOnDismissListener` 返回后 `.create().show()` 会走到
  `Dialog.show()`，打印 `showing the Dialog android.app.AlertDialog@...`、`nativeShow()` →
  `gtk_window_present()`（`android_app_Dialog.c:80-84`）；日志不再出现 `NoSuchMethodError`。
- **未验证**：本次故障发生在 `.create().show()` 之前；`AlertDialog` 的 GTK 布局（按钮/`GtkListView`/label 追加，
  `android_app_AlertDialog.c:41-66`）与点击回调在真实新前缀上能否正常显示、点击，尚无运行证据，需 §4 的 B 臂实测。
- 对话框窗口标题由 `Dialog.setTitle` → `nativeSetTitle`（`android_app_Dialog.c:62-68`）设置，应为
  `asafonov.org`，可作为窗口级机判标记。

---

## 4. 验证建议（现有 vscreen/ATL 前缀的单变量 A/B 与机判标记）

### 4.1 单变量 A/B 设计

- 同一枚真实 APK：`org.asafonov.accelerace_12.apk`，sha256
  `fe705a1599e6ce0c86f6a288bc361c9ffb3f6885dcfcc0baacca1921fe7a5a9e`（已有 `--check-apk` 可校验）。
- 同一 profile：`lob-remake`；同一环境：`WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1`；
  同一超时 `-t 50`（撞车约 12 s，脚本已有处理）。
- **A 臂（修前）**：现有 `device/out/atl-webview-dialogs-20261221/prefix`（只有 r132 JS 对话框补丁；
  `api-impl.jar` sha `d8af8825…`），结果应为现有 `real-fixed` 读数：回调分派成功 + `NoSuchMethodError` +
  `atl_rc=134`。
- **B 臂（修后）**：同一棵 r132 树加 §3 的 `AlertDialog.java` 补丁后重建/只替换 `api-impl.jar` 的新前缀
  （建议新目录 `device/out/atl-alertdialog-dismiss-20261222/prefix`）。因为改动只加一个非 `@Export`
  Java 方法、无新 native upcall/无新 Java 类，最严格单变量是：从 r132 前缀整树复制，只替换
  `lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar`；用
  `diff -rq --no-dereference A B` 记录差异（理想应仅 1 个 `api-impl.jar` differ；若同树完整重建，
  记录全部 differ 产物并确认均为同批产物）。
- 旧 `atl/webview/scripts/atl-webview-dialogs-real-apk.sh` 的 `real-fixed` 判据**不足以直接当 B 臂判据**：
  它只检查回调/Builder 行与旧栈帧（`verdict_of` 里 `l_ctor..l_neg` + `f_onjs`/`f_disp`），
  不检查 `showing the Dialog`、不检查 `NoSuchMethodError` 消失、不检查窗口；应新增一个 arm/判据
  （例如 `real-dismiss-fixed`）或扩展脚本，保留原有 A 臂作为 negative control。

### 4.2 建议命令（不落盘执行；供后续实现轮使用）

```bash
cd /home/xuqianhui/y700-elden
export ATL_HOST_DISPLAY=:1
bash atl/webview/scripts/atl-webview-dialogs-real-apk.sh --check-apk

# 先确认 A/B 前缀单变量（A = 现有 r132 前缀；B = 新前缀）
LC_ALL=C diff -rq --no-dereference \
  device/out/atl-webview-dialogs-20261221/prefix \
  device/out/atl-alertdialog-dismiss-20261222/prefix

# 每臂按现有 sandbox 入口跑（与 atl-webview-dialogs-real-apk.sh 的 run_one 同形）
for arm in A B; do
  case "$arm" in
    A) P=device/out/atl-webview-dialogs-20261221/prefix ;;
    B) P=device/out/atl-alertdialog-dismiss-20261222/prefix ;;
  esac
  env WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1 \
      ATL_PREFIX="$P" ATL_P2_OUT="device/out/atl-alertdialog-dismiss-20261222/run-$arm" \
      timeout -k 10 95 bash atl/runtime/scripts/atl-sandbox.sh --run -t 50 -p lob-remake \
      device/out/atl-webview-dialogs-real-apk-20261222/apk/org.asafonov.accelerace_12.apk
done
```

（`vscreen stop/start lob-remake` 若旧会话退化按现有报告 §3/§6.7 处理；抓帧可沿用现有脚本的
`/tmp/vscreen/lob-remake/run` + `grim` 方式或 `vscreen exec lob-remake -- ...`。）

### 4.3 机判标记（建议写入新判据脚本的 `verdict_of`）

**A 臂（修前，当前 r132 前缀）应满足（与现状一致）：**

- 日志含 `NoSuchMethodError` 且含 `No virtual method setOnDismissListener`；
- 栈帧含 `MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:63)`；
- `atl_rc=134`（或 `Fault message: JNI DETECTED ERROR` 命中）；
- `grep -aF 'showing the Dialog'` = 0（尚未到 `.show()`）。

**B 臂（修后，Builder 补丁前缀）期望机判（D1：对话框显示/可点击/不崩）：**

1. `grep -aF 'NoSuchMethodError'` = **0**，`grep -aF 'JNI DETECTED ERROR'` = **0**，
   `grep -aF 'MyWebChromeClient.java:63'` 不再出现在致命 `Fault message` 中；
2. 日志含 `AlertDialog.Builder setOnDismissListener called`（若采用 §3 的 print 行）≥1 次；
3. 日志含 `showing the Dialog android.app.AlertDialog`（`Dialog.java:94`）≥1 次；
4. 进程不再以 abort 结束：`atl_rc` ≠ 134（存活到超时的常见读数是 `124` + `stage=5-window` /
   `attribution=ran_ok`；按现有 `atl-sandbox.sh` 读 `stages.tsv` 记录实际值，不要把 `124` 误判失败）；
5. 窗口/截图：`vscreen exec lob-remake -- xdotool search --name '^asafonov.org$'` 返回非空窗口 id；
   抓帧显示标题 `asafonov.org`、消息 `Game over. Start again?` 与 OK/Cancel（人工/像素确认，至少记录窗口 id 与截图 md5）；
6. 点击 OK：用与 `atl/opensles-audio/scripts/atl-audio-probe.sh:173-207` 同形的 xdotool 点击（先
   `getwindowgeometry` 取 `asafonov.org` 对话框窗口，再按按钮坐标 click；或键盘 Enter/Tab 实测决定），
   点击后日志出现 `dismissing the Dialog`（`Dialog.java:144`），`xdotool search --name '^asafonov.org$'` 变为空，
   且无 `Fault message`/`atl_rc=134`。

**D2：confirm/reload 判据（当前 r132 预计不通过，需要异步 JsResult 改造后才应作为判据）：**

- 当前代码证据（`WebView.java:262-266`）：`onJsConfirm` 返回 true 但 `result.isHandled()` 为 false →
  `internalScriptDialog` 立刻返回 `"0"`；点击 OK 后 `result.confirm()` 已太晚，JS 早已得到 `false`，
  `main.js:401 location.reload()` 不会执行。
- 因此**不要把「点击 OK 后页面 reload」写成仅靠 Builder 补丁的通过条件**；否则必然失败。
- 若后续要做异步：
  - 可先加一个自写探针（如 `DialogProbeActivity` 异步变体）或直接以 Accelerrace 为真实卡点，
    验证 `confirm()` 返回 true 后 `location.reload()` 触发（需要页面级日志/截图或 JS 侧 marker；
    当前 APK 没有 console.log，`load-changed` 无日志，需在测试探针里加记录的 JS callback/URL 变化）。
  - 设计提示：C 侧 `web_view_script_dialog` 目前同步读 `J__WebView__internalScriptDialog` 返回值
    （`android_webkit_WebView.c:129-144`），要等待异步 `JsResult` 需嵌套 GTK main loop（或等价可重入
    主循环）直到 result 完成；同时处理 §3.3 的 `confirm()` → `onDismiss` `cancel()` 竞争。

---

## 5. 上游形态判定：独立 MR 还是并入 !379？

**判定：独立成一枚 MR 更合适；但不能同轮投，需排到下一轮；r133 §5 的 before/after 还缺 after 实测。**

依据：

1. **面不同**：`Builder.setOnDismissListener` 只改 `src/api-impl/android/app/AlertDialog.java`，属于
   `android.app.AlertDialog` 框架 API；!379 只改 6 个 WebView/JS 对话框文件
   （`android_webkit_WebView.c`、`JsPromptResult.java`、`JsResult.java`、`WebChromeClient.java`、
   `WebView.java`、`meson.build`），两者文件无交集、补丁可独立 review/回滚。
2. **已有明确独立缺口定位**：`atl/webview/reports/atl-webview-dialogs-real-apk-20261222.md` §6.3 与
   `atl/webview/patches/atl-webview-dialogs-20261221/README.md:82` 已把它写作「不在本 MR 面、独立缺口、需另立项」；
   `atl/TRAJECTORY.md:35` 也写「另立项」。!379 描述（`upstream/MR-DESCRIPTION.md:9`）已如实披露
   「After the callback the app calls AlertDialog.Builder.setOnDismissListener, missing in ATL (separate NoSuchMethodError).」。
3. **同仓每轮 ≤1 条**：`atl/webview/patches/atl-webview-dialogs-20261221/upstream/SENT.md` 记录 !379 于
   2026-12-22T02:41:37Z 投递、state `opened`；`PITFALLS #847` / 既有 `atl-upstream-*` README 明确
   「同仓每轮 ≤1 条，不要同轮投两件」。因此本轮不能在同一仓再发第二枚 MR（也不建议把独立 API
   面塞进在飞的 !379 增加其 scope/rebase 风险）。默认待 !379 有结论后下一轮再投；投前按 T109 三件重新查重
   （关键词建议 `setOnDismissListener` / `AlertDialog.Builder` / `OnDismissListener`）并确认上游 master 是否漂移。
4. **r133 §5 判据**（原文见 `atl/reports/atl-maintainer-reply-r133-20261219.md` §5）：
   > 2. 不再以「填能力矩阵」为理由提 MR：候选须有真实 APK 卡点 + 前后判据。
   > 1. commit message 按 Linux 上游标准：subject + ≤2 短段（≤20 行、≤75 列）……不写 AI trailer；
   >    AI 披露与可复现证据留在 MR 描述。
   - 本缺口**已有真实 APK 卡点**（Accelerrace，NoSuchMethodError/`atl_rc=134`，证据在现有报告/日志），
     满足「真实第三方 APK 卡点」；但 **before/after 判据的 after 尚未实测**（见 §4）。需先补 B 臂实测
     （对话框显示/可点击/无 NoSuchMethodError 的日志与窗口证据），才满足 §5 的「前后判据」再备料外发。
   - 外发仍需用户/外发门批准；按 `SENT.md` 的流程走。

---

## 6. 其他已知缺口评估与优先级

| 优先级 | 缺口 | 证据（file:line / 实测） | 影响与下一步建议 |
|---|---|---|---|
| **P0（当前最近）** | `AlertDialog.Builder.setOnDismissListener` 缺失 | `MyWebChromeClient.java:63`；`AlertDialog.java:150-152` 只有 `setOnCancelListener`；`atl.log:149-150,960-966` | 真实 APK 当前直接 abort；最小 Java 补丁即可消除；先做 B 臂 A/B（§4）。注意它只解决到「显示/可点/不崩」，confirm/reload 另需异步 JsResult |
| **P1** | `WebViewClient.shouldOverrideUrlLoading(WebView, WebResourceRequest)` 缺失 | app `MyWebViewClient.java:11-24` 覆写 API 35 2 参重载；ATL `WebViewClient.java:6-8` 只有 String；`WebView.java:90-92` 只调 String；`android_webkit_WebView.c:154-168` decide-policy 全导航调用 | **Accelerrace 自己的 override 是死代码**；用户点 https 链接不会按 App 意图起外部 Intent。修法需在 `WebViewClient` 加 `WebResourceRequest` 重载 + 在 `WebView`/`decide_policy` 构造 `WebResourceRequest` 实现并分派；**但必须加「初始 loadUrl / reload 不触发 shouldOverrideUrlLoading」的 AOSP 语义保护**，否则 App 的 `view.loadUrl(url); return true` 会让初始加载/`reload()` 被 ignore 或递归。优先级高于下面三个指定项（有本 APK 直接源码证据） |
| **P2** | `onPageStarted(WebView, String, Bitmap)` 3 参签名不符（ATL 为 2 参） | API 35 `javap` 只有 3 参；ATL `WebViewClient.java:4` 2 参、`WebView.java:83` 调 2 参；公开探针 `DialogProbeActivity.java:95` 3 参 override 从未触发（`review-atl-webview-dialogs-20261221.md` §4） | 属于**明确 API 35 契约错误**，改动小（加 3 参方法并调用，保留 2 参兼容可选）；但 Accelerrace 的 `MyWebViewClient` 未覆写 `onPageStarted`，无本 APK 卡点；按 r133 §5 单独提 MR 证据不足，建议与 P1 归入「WebViewClient 签名修正」的同一有卡点 MR，或等有真实 App 卡点再做 |
| **P3** | `shouldInterceptRequest`（两重载）+ `WebResourceResponse` 缺失 | API 35 有 `shouldInterceptRequest(WebView,WebResourceRequest)` 与 `(WebView,String)`，返回 `WebResourceResponse`；ATL `WebViewClient.java:1-9` 无，`android/webkit/` 无 `WebResourceResponse.java`；报告 §1/§6.6 记 Capacitor/`WebViewAssetLoader` 候选因此阻断 | 潜在覆盖面大（Capacitor 类 App 必须走它加载本地页面）；但需新增 `WebResourceResponse` 类 + 原生 WebKit 资源拦截/管线，成本高；目前只有候选扫描，无单枚真实 APK 的前后判据，按 §5 不适合马上投，适合作为下下阶段方向 |
| **P4** | Cordova `android-asset://` 白名单 | ATL `WebView.java:153,163` 把 `file:///android_asset/` 改写为 `android-asset:///assets/`；`android_webkit_WebView.c:188` 注册 scheme；报告 §6.6 记 Cordova 7 `CordovaWebViewClient` 拦下 `io.github.lufte.lona`（`Blocked (possibly sub-frame) navigation to non-allowed URL`） | 只有一个真实观测、无干净修法：要么保留 `file://` 语义（WebKit 不允许覆盖 file scheme，需别的加载方式），要么在拦截层做映射/协议兼容，影响面与风险都不小；**不建议作为下一步**，先观察/记录 |
| P3（附带） | `DialogInterface.OnCancelListener` 空接口 / cancel 监听 no-op | `DialogInterface.java:28-29` 空接口；`Dialog.java:83` no-op；`AlertDialog.java:150-152` no-op；API 35 要求 `void onCancel(DialogInterface)` | 若后续做 `AlertDialog.Builder` API 补齐，可顺便补接口方法与 `Dialog.setCancelable/setOnCancelListener` 真实语义；当前 Accelerrace 不调用，不影响本卡点 |
| 低 | `WebView.canGoBack/goBack` 缺失 | `MainActivity.java:39-40` 调用；当前 patched `WebView.java` 无实现（API 35：`boolean canGoBack()` / `void goBack()`） | 非对话框路径（硬件返回键），本次未触发；可在 WebView 面后续顺手补 |

**对「三个指定缺口哪个最值得下一步推进」的直答**：

- 若只在三者中选：**`onPageStarted` 3 参签名修正**是最小、最确定的 API 契约 bug（低成本、低风险），
  但缺少 Accelerrace 级真实卡点；**`shouldInterceptRequest`** 覆盖面/价值最大但成本最高、且目前缺单 APK
  前后证据；**Cordova 白名单** 最不确定、不建议单独投入。  
- 若按「真实 APK 卡点 + 最小可验证推进」排序（本项目 r133 §5 口径）：**先做 P0 `Builder.setOnDismissListener`
  的 A/B；其后最值得的是 P1 `shouldOverrideUrlLoading(WebResourceRequest)`（Accelerrace 自己就在用），
  再把 `onPageStarted` 3 参修正并入同一 WebViewClient 面**。`shouldInterceptRequest` 留作后续立项，
  等拿到一枚 Capacitor/WebViewAssetLoader 真实 APK 的明确 before/after 再做。

---

## 7. 矛盾 / 未确认 / 缺失证据（诚实边界）

1. **报告与本次代码解读的边界**：现有 `atl/webview/reports/atl-webview-dialogs-real-apk-20261222.md` §6.4 写「未验证
   JS 返回值回传后的重载」；本次对 r132 `WebView.internalScriptDialog` 的源码检查进一步指出：
   对 Accelerrace 这种异步 `AlertDialog.show()` 实现，**在未改异步 JsResult 前，`confirm()` 必然立即得到
   `false`，reload 不是「未验证」而是当前架构下不可达**（直接证据：`WebView.java:262-266` +
   `MyWebChromeClient.java:43-74`；这是源码解读/推断，不是新跑的设备实测）。
2. **无 after 实测**：本次只读，没有构建/运行 Builder 补丁后的前缀；`showing the Dialog`、对话框窗口可见性、
   点击后 `dismissing the Dialog`、以及 AlertDialog GTK 布局是否还有下一个墙，均**未证实**。
3. **未上机**：既有证据全部是宿主 x86-64 vscreen `lob-remake`；本机平板为 aarch64 且无 ATL 运行时，
   本次也未做设备侧动作（详见既有报告 §4）。
4. **`!379` 现态**：以本地 `atl/webview/patches/atl-webview-dialogs-20261221/upstream/SENT.md`（2026-12-22T02:41Z
   投递 / opened）为准；本次未重新调用 GitLab API 现查；投前需重查 master 是否漂移、同仓 MR/issue 查重。
5. **`Dialog.show()` 之后的潜在新错误**：由于当前故障发生在 `setOnDismissListener`（`.show()` 之前），
   不能从现有证据保证 `AlertDialog` GTK 窗口显示/按钮点击一定无新错（如 `AlertDialog` 构造里的
   `ATLLoadedApp.getSystemApplication` 良性异常仍在，`Dialog.show()` 还会读 `R.styleable.Window` 等）；
   需要 B 臂实测才能定义是否还有下一道墙。
6. **`Dialog.dismiss()` 的 10 ms `Handler` 是否在本 run 的 Looper 上执行**：ATL 既有实现（NewPipe 兼容 hack），
   本次未独立验证 `onDismiss` 实际回调打印（代码里 `onDismiss` 无 println；可用补丁的
   `setOnDismissListener called` + `dismissing the Dialog` + 窗口消失三证结合）。
7. **AOSP 源码检索分支**：使用 `android15-release` 分支的 `AlertDialog.java`/`JsResult.java`（与 API 35
   对应）；本地 `android-35/android.jar` 的 `javap` 已核对公开签名，两者一致；Android 源码对 `JsResult`
   的 provider 实现未在本报告展开（只需 API 语义）。

---

## 8. 主要证据来源（kept / 未采用）

**Kept（直接引用）**

- 真实 APK 源码证据：`device/out/atl-webview-dialogs-real-apk-20261222/evidence/source/MyWebChromeClient.java`
  （:17/:29/:43/:63/:77/:101）、`MainActivity.java`（:32-34, :39-40, :65）、`MyWebViewClient.java`（:11-24）、
  `main.js`（:396-402）、`index.html`。
- 真实 APK 运行日志：`device/out/atl-webview-dialogs-real-apk-20261222/run-real-fixed/org.asafonov.accelerace_12/raw/atl.log`
  （:130, :136-150, :852-856, :960-966）。
- ATL 源码/补丁树：
  - `device/out/atl-webview-dialogs-20261221/src/android_translation_layer/src/api-impl/android/app/AlertDialog.java`
    （:39-50, :65-68, :78-88, :112-126, :132-135, :150-161）
  - `.../android/app/Dialog.java`（:35, :85-87, :93-136, :142-157, :212-220）
  - `.../android/content/DialogInterface.java`（:18-33）
  - `.../android/webkit/WebView.java`（:78-95, :153, :163, :253-275）
  - `.../android/webkit/WebViewClient.java`（:1-9）、`WebResourceRequest.java`（:5-11）
  - `.../android/webkit/WebChromeClient.java`（:17-27）、`JsResult.java`（:3-27）、`JsPromptResult.java`（:3-15）
  - `.../src/api-impl-jni/widgets/android_webkit_WebView.c`（:118-145, :154-168, :188-195）
  - `.../src/api-impl-jni/app/android_app_Dialog.c`（:11-17, :80-91）、`android_app_AlertDialog.c`（:41-66）
  - 上游快照同文件：`device/out/atl-r96/upstream-src/android_translation_layer/src/api-impl/android/app/{AlertDialog.java,Dialog.java}`
    （与 r127 基线逐字相同）；`device/out/atl-webview-state-r127-20261217/.../AlertDialog.java`。
- 既有报告/规则：`atl/webview/reports/atl-webview-dialogs-real-apk-20261222.md`（§0/§6.3/§6.4/§6.6）、
  `atl/webview/patches/atl-webview-dialogs-20261221/README.md`（:82 等）、
  `atl/webview/reports/review-atl-webview-dialogs-20261221.md`（§4）、
  `atl/reports/atl-maintainer-reply-r133-20261219.md`（§5）、
  `atl/webview/patches/atl-webview-dialogs-20261221/upstream/SENT.md`（!379）、`TRAJECTORY.md`（:35）。
- AOSP API/源码：本机 `/home/xuqianhui/android-dev/sdk/platforms/android-35/android.jar`（`javap`）；
  `https://android.googlesource.com/platform/frameworks/base/+/refs/heads/android15-release/core/java/android/app/AlertDialog.java`；
  `.../core/java/android/webkit/JsResult.java`。

**未采用/仅作背景**

- `atl/external/projects/armlinux-atl/**` 下的同名旧路径（内容与当前 `atl/` 重复，以当前 `atl/` 为准）。
- 候选扫描中的 Capacitor/Kotlin 等名单只引报告结论，未在本轮重新扫描（无单枚 A/B 证据，仅用于 P3 评估）。

---

## 9. 后续建议（最小动作序列，供父会话排期）

1. **实现轮**：按 §3.1 在 r132 树加入 `AlertDialog.Builder.setOnDismissListener` 转发补丁（独立保存补丁草案；
   不动 r127 基线/上游快照）；按 §4 构建 B 臂前缀（优先只换 `api-impl.jar`）。
2. **验证轮**：跑 A/B 单变量两臂，新增 `real-dismiss-fixed` 判据（§4.3 的 D1 标记）并留日志/窗口/截图证据；
   明确记录 D2（confirm/reload）在 r132 上不通过及其根因。
3. **上游轮**：若 D1 通过，按 r133 §5 备料独立 MR（`AlertDialog.Builder.setOnDismissListener`）；
   等 !379 结论/下一轮再投，投前重新查重与现查 master；**不要与 !379 同轮投**。
4. **同面后续**：若要完成 Accelerrace `confirm→location.reload()`，评估异步 `JsResult`（嵌套 `GMainLoop`）
   并处理 `OnClick` vs `OnDismiss` 的 `confirm/cancel` 竞争；另可排 P1 `shouldOverrideUrlLoading(WebResourceRequest)`
   （加初始 load/reload 保护）与 P2 `onPageStarted(WebView,String,Bitmap)` 3 参修正。
