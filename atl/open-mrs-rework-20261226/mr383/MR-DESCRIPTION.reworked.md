api-impl: add AlertDialog.Builder.setOnDismissListener

Problem: AlertDialog.Builder has no setOnDismissListener(), so apps that register a dismissal listener on a built AlertDialog die with NoSuchMethodError. Accelerrace 0.12 calls it right after WebChromeClient.onJsConfirm() and the unhandled exception aborts the process.

Fix: the builder already holds its AlertDialog and Dialog.setOnDismissListener() exists (Dialog.java:85), so forward the listener to it. 1 file, +5/-0.

Verification: meson+ninja clean on 2db81583 (144/144, 0 failed); javap -c shows setOnDismissListener calling dialog.setOnDismissListener; clang-format dry-run clean. On arm64 device (headless weston) this exact +5/-0 jar reaches onJsConfirm -> setMessage -> setPositiveButton/setNegativeButton -> Dialog.show -> Dialog.onCreate with 0 NoSuchMethodError, 0 SIGABRT/SIGSEGV; dex vs device stock differs only in this builder body (6 vs 13 code units; 1704 classes / 41523 method signatures identical). Listener callback on click is not verified on device.

Related: found while validating !379; this MR does not depend on !379.

Assisted-by: pi coding agent (LLM)
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
