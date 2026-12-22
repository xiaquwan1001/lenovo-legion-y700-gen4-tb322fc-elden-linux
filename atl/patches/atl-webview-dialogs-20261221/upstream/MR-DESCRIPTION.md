api-impl: WebChromeClient JavaScript dialog callbacks (draft)

WebChromeClient declares onJsAlert/onJsConfirm/onJsPrompt, but ATL never calls them: JsResult/JsPromptResult are missing and script-dialog is not connected.

Add the result types, store the setWebChromeClient() client, handle script-dialog in a new WebView upcall, and wait when the client returns true without answering synchronously (pump a nested main loop in slices up to 30 s; first confirm()/cancel() wins).

Probe: unpatched logs no PROBE js_*; patched logs js_alert/js_confirm/js_prompt and js_result prompt=ATL-R132-REPLY.

Accelerrace (org.asafonov.accelerace 0.12, sha256 fe705a15...): unpatched FAIL/dialog-callbacks-missing, patched PASS/webview-dialogs-ok at MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:44). On arm64 the dialog shows without abort and times out unclicked; with its missing AlertDialog.Builder method patched locally, OK confirms and reloads.

AlertDialog.Builder.setOnDismissListener is also missing (separate NoSuchMethodError).

6 files, +180/-1, 2 commits; builds on 2db81583; clang-format clean.

Assisted-by: pi coding agent (LLM)
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
