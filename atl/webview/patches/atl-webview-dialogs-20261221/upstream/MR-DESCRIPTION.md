api-impl: WebChromeClient JavaScript dialog callbacks

WebChromeClient declares onJsAlert/onJsConfirm/onJsPrompt, but ATL never calls them: JsResult/JsPromptResult are missing and script-dialog is not connected.

Add result types, keep the client, handle script-dialog in a WebView upcall. If the client returns true without a synchronous answer, run one nested main loop (30 s timeout; JsResult quits it); first confirm()/cancel() wins; inner dialogs cancel. Unhandled dialogs dismiss (no WebKit default).

Probe: patched logs js_alert/js_confirm/js_prompt and js_result prompt=ATL-R132-REPLY; unpatched none.

Accelerrace (org.asafonov.accelerace 0.12, sha256 fe705a15...): unpatched FAIL/dialog-callbacks-missing; patched hits MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:44), then aborts on the missing AlertDialog.Builder method (old x86 prefix no fix). With a local setOnDismissListener fix, arm64 (headless) shows the dialog without abort and times out unclicked; x86 clicking OK confirms and reloads.

6 files, +306/-1; builds on 2db81583 (meson+ninja 144/144); clang-format clean.

Assisted-by: pi coding agent (LLM)
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
