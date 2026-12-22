<!-- 草案（未外发）。目标 = android_translation_layer MR，基线 master 2db81583224fa23503ef38ada9dcc25340a5652a -->
<!-- 建议标题：api-impl: implement WebChromeClient JavaScript dialog callbacks -->
<!-- 建议分支：feat/webview-js-dialogs -->

`WebChromeClient` declares `onJsAlert()`, `onJsConfirm()` and `onJsPrompt()`, but ATL never
calls them: `JsResult` / `JsPromptResult` do not exist, and the WebKit view's `script-dialog`
signal is not connected. `window.alert()/confirm()/prompt()` therefore fall back to
WebKitGTK's own dialog and never reach the application.

This adds both result classes, stores the client passed to `setWebChromeClient()`, and handles
the `script-dialog` signal in `android_webkit_WebView.c` through a new `WebView` upcall. The
confirm/prompt result is returned to WebKit so the page continues with the value the app chose.
Dialogs the client returns `false` for (or with no client) are dismissed as cancelled; no
default UI is shown.

Probe run with the same APK against unpatched and patched prefixes:

```
unpatched: no PROBE js_* lines (alert opens WebKitGTK's default dialog, page stalls)
patched:
  PROBE js_alert msg=ATL-R132-ALERT url=about:blank
  PROBE js_confirm msg=ATL-R132-CONFIRM-YES action=confirm url=about:blank
  PROBE js_confirm msg=ATL-R132-CONFIRM-NO action=cancel url=about:blank
  PROBE js_prompt msg=ATL-R132-PROMPT default=ATL-R132-DEFAULT url=about:blank
  PROBE js_result url=atlprobe://dialog?yes=true&no=false&prompt=ATL-R132-REPLY
```

Patch: 6 files, +123/-1. `git apply --check` and a full meson/ninja build were verified against
master `2db81583224fa23503ef38ada9dcc25340a5652a`. No tests exist in-tree; the probe lives in the
sender's local evidence tree (`scripts/atl-webview-dialogs.sh`).

Assisted-by: pi coding agent (LLM)
