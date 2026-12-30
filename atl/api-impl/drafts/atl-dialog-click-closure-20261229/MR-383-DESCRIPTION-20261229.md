api-impl: add AlertDialog.Builder.setOnDismissListener

Problem: AlertDialog.Builder has no setOnDismissListener(), so apps that register a dismissal listener on a built AlertDialog die with NoSuchMethodError. Accelerrace 0.12 calls it right after WebChromeClient.onJsConfirm().

Fix: the builder already holds its AlertDialog and Dialog.setOnDismissListener() exists (Dialog.java:85), so forward the listener to it. 1 file, +5/-0.

Verification: meson+ninja clean on 2db81583 (144/144), javap -c shows the forwarding call. On arm64 device (headless weston) this +5/-0 jar reaches onJsConfirm, the buttons, Dialog.show and Dialog.onCreate with 0 NoSuchMethodError/SIGABRT/SIGSEGV. Closing the dialog via AT-SPI window.close without a button dismissed it once, no JsResult timeout in 40 s; only the dismissal listener can answer on that path. Listener callback on click is not verified on device (first answer wins; OK/Cancel cannot distinguish it).

Related: found while validating !379; this MR does not depend on !379.

Assisted-by: pi coding agent (LLM)
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
