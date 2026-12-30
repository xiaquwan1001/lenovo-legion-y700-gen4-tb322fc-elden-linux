# MR-DESCRIPTION SKELETON — r135 WebViewClient API 35 对齐（**未定稿 / 未外发 / 不可直接投**）

> 状态：**SKELETON only**。缺「真实 APK 前后判据」；与已开 `!379`（WebChromeClient JS 对话框）在 `WebView.java`
> 尾部 `private native …` 声明区有上下文冲突，需先 rebase 到 `!379` 的 0002 提交（或等其合并）。
> 本文件不触发任何外发；投递前须补全 TODO + 过 `upstream-gate` + 用户二次核对。

Suggested title:
`Draft: api-impl: align WebViewClient callbacks with API 35 (onPageStarted Bitmap, shouldOverrideUrlLoading(WebResourceRequest), canGoBack/goBack)`

Suggested branch: `fix/webviewclient-api-align` (fork `xiaquwan1001`, base upstream `master`)
Base pin (current known): `2db81583224fa23503ef38ada9dcc25340a5652a` + (pending) rebase on `!379` 0002
Local patch: `atl/webview/patches/atl-webview-client-r135-20261222/0001-webviewclient-api-align.patch`
(README: `atl/webview/patches/atl-webview-client-r135-20261222/README.md`)

## Body skeleton

`WebViewClient` in ATL only exposes the old callback shapes and lacks navigation controls that Api 35 apps call:

- `onPageStarted(WebView, String)` — API 35 code calls the 3-argument `onPageStarted(WebView, String, Bitmap)`.
- `shouldOverrideUrlLoading(WebView, String)` — API 24+ code calls `shouldOverrideUrlLoading(WebView, WebResourceRequest)`.
- `WebView.canGoBack()/goBack()` are missing.

This adds the API-35 overloads (3-arg `onPageStarted` forwards to the legacy 2-arg form for compatibility),
a concrete `WebResourceRequest` (`NavigationRequest`), and `canGoBack()/goBack()` backed by
`webkit_web_view_can_go_back()` / `webkit_web_view_go_back()`. `decide-policy` now skips back/forward navigations,
passes redirect/gesture flags, and suppresses `shouldOverrideUrlLoading` for navigations the app started itself via
`loadUrl()/loadDataWithBaseURL()`.

### Validation (TODO: fill with real-APK before/after — currently NOT READY)

- [ ] Real APK stuck on missing callback/method (name + version + sha256):
  TODO (Accelerace was used for alertdialog; r135 README notes an independent real-APK after criterion is still missing)
- [ ] before/after on the same APK, single variable = prefix (`api-impl.jar` + `libtranslation_layer_main.so`):
  TODO (fill verdict/counters/log line pointers)
- [ ] build/self-test on a clean tree after rebase on `!379` 0002:
  TODO (`meson setup` + `ninja`, `atl-webview-dialogs.sh --self-test`, five-arm regression)

## Risks / open questions

- Conflicts with open `!379` (`WebView` tail native declarations); coordinate / rebase before sending.
- `programmaticLoadUrl` matching by URL string: self-navigation suppression heuristic — maintainer may prefer a flag in
  `decide-policy` instead. Ask in draft description.
- `isForMainFrame()` currently always true (WebKit policy decision does not expose frame).

## AI disclosure / sign-off

AI-assisted: this patch was drafted with AI assistance and reviewed by the author.
Signed-off-by: TODO (upstream-gate U10 requires a Signed-off-by line in MR description)
