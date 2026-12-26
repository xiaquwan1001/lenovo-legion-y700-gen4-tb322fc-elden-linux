api-impl: AlertDialog.Builder.setOnDismissListener in src/api-impl/android/app/AlertDialog.java

AlertDialog.Builder has no setOnDismissListener(); apps that build an AlertDialog and register a dismissal callback hit NoSuchMethodError. In the real app Accelerrace 0.12 (org.asafonov.accelerace) this call follows WebChromeClient.onJsConfirm() and aborts the process (JNI DETECTED ERROR, rc=134).

The Builder already owns the AlertDialog it configures and Dialog.setOnDismissListener() already exists (Dialog.java:85), so forward the listener to that dialog at AlertDialog.java:154. No new dependency.

Unpatched run: NoSuchMethodError after onJsConfirm, abort rc=134. Patched run: "setOnDismissListener called", dialog shown, no NoSuchMethodError and no abort.

Patch: 1 file, +6/-0; applies and builds on master 2db81583 (meson setup + ninja rc=0); clang-format 22.1.0-rc3 dry-run clean.

Assisted-by: pi coding agent (LLM)
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
