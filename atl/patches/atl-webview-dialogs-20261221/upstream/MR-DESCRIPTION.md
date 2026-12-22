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

Real third-party app check — Accelerrace (`org.asafonov.accelerace` v0.12/12, F-Droid,
sha256 `fe705a1599e6ce0c86f6a288bc361c9ffb3f6885dcfcc0baacca1921fe7a5a9e`): it overrides
`onJsAlert/onJsConfirm/onJsPrompt` in `MyWebChromeClient` and its auto-running game calls
`confirm('Game over. Start again?')` on crash. Same APK, same profile/env, unpatched vs patched
prefix:

```
unpatched (prefix-base): FAIL / dialog-callbacks-missing
  app started + window shown; 0 AlertDialog/onJsConfirm markers; frames frozen on
  WebKitGTK's own in-page dialog: "JavaScript - android-asset:///assets/index.html" /
  "Game over. Start again?"
patched (prefix): PASS / webview-dialogs-ok
  AlertDialog.Builder setTitle called with: 'asafonov.org'
  AlertDialog.Builder setMessage called with: 'Game over. Start again?'
  AlertDialog.Builder setPositiveButton called with text: 'OK'
  AlertDialog.Builder setNegativeButton called with text: 'Cancel'
  stack: org.asafonov.accelerace.MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:44)
         android.webkit.WebView.internalScriptDialog(WebView.java:264)
```

Note: after `onJsConfirm` is dispatched, that app's builder also calls
`AlertDialog.Builder.setOnDismissListener`, which ATL's `Builder` lacks, so it hits
`NoSuchMethodError` (a separate app-compat gap, not the JS-dialog dispatch fixed here).
The real-app run was on the host headless display (vscreen), not on a device: no ATL runtime
is present on the tablet and it is aarch64 while the built ATL prefix is x86-64.

Patch: 6 files, +123/-1. `git apply --check` and a full meson/ninja build were verified against
master `2db81583224fa23503ef38ada9dcc25340a5652a`. No tests exist in-tree; the probes live in the
sender's local evidence tree (`atl/scripts/atl-webview-dialogs.sh`,
`atl/scripts/atl-webview-dialogs-real-apk.sh`).

Assisted-by: pi coding agent (LLM)
