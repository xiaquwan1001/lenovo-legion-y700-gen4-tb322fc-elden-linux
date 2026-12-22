WebChromeClient declares onJsAlert/onJsConfirm/onJsPrompt, but ATL never calls them: JsResult/JsPromptResult do not exist and script-dialog is not connected, so JavaScript alert/confirm/prompt fall back to WebKitGTK's dialog.

Add the result types, store the setWebChromeClient() client, and handle script-dialog in a new WebView upcall; confirm/prompt results return to WebKit; false or missing client cancels.

Probe APK: unpatched logs no PROBE js_*; patched logs js_alert/js_confirm/js_prompt and js_result prompt=ATL-R132-REPLY.

Real app Accelerrace (org.asafonov.accelerace 0.12, sha256 fe705a15...): unpatched FAIL/dialog-callbacks-missing, frames frozen on WebKitGTK dialog "Game over. Start again?"; patched PASS/webview-dialogs-ok, hits MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:44) and WebView.internalScriptDialog(WebView.java:264). Host vscreen, not device.

After the callback the app calls AlertDialog.Builder.setOnDismissListener, missing in ATL (separate NoSuchMethodError).

Patch: 6 files, +124/-1; applies and builds on master 2db81583; clang-format 22.1.0-rc3 dry-run clean.

Assisted-by: pi coding agent (LLM)
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
