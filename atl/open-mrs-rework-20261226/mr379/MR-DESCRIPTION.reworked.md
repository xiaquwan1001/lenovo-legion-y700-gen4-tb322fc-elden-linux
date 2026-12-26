api-impl: implement WebChromeClient JavaScript dialog callbacks

Problem: WebChromeClient declares onJsAlert/onJsConfirm/onJsPrompt, but ATL never calls them: JsResult/JsPromptResult are missing and the WebKit script-dialog signal is unconnected.

Fix: add result types, keep the client, and handle script-dialog in a WebView upcall. If the client returns true without answering synchronously, WebView runs a nested main loop (30 s timeout) that confirm()/cancel() quits; first answer wins.

Question: is a main-thread nested GMainLoop acceptable here? !377 was closed after the same pattern was called dangerous.

Verification: probe logs js_alert/js_confirm/js_prompt and js_result prompt=ATL-R132-REPLY. Accelerrace 0.12 hits onJsConfirm, then aborts on the missing AlertDialog.Builder.setOnDismissListener (!383). With !383 applied, arm64 headless runs reach Dialog.show/Dialog.onCreate without abort, then time out unclicked; !383 now has arm64 device evidence for it, but click-to-JS-reply is NOT verified on device.

6 files, +306/-1; meson+ninja clean on 2db81583 (144/144); clang-format clean.

Assisted-by: pi coding agent (LLM)
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>