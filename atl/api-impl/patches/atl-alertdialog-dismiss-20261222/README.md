# atl-alertdialog-dismiss-20261222 — AlertDialog.Builder.setOnDismissListener（P0）

- 基线：r127 + 0001/0002；交付前裸补丁 `0001-alertdialog-builder-setondismiss.patch`（`AlertDialog.java` +6 行，转发到 `Dialog.setOnDismissListener`）。
- 真实 APK 卡点：Accelerrace `MyWebChromeClient.onJsConfirm` 回调后调
  `Builder.setOnDismissListener` ⇒ 原前缀 `NoSuchMethodError` + ART `JNI DETECTED ERROR` + abort（rc=134）；
  打本补丁后弹窗显示、`setOnDismissListener called`、无 abort（arm64 平板与 x86 均见
  `atl/runtime/reports/atl-arm64-accelerace-real-apk-20261222.md`）。
- 状态：**已投上游 Draft MR `!383`**（<https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/383>，
  opened / draft=true / 1 file +6−0 / CI success）。按用户口径 ATL 上游当前未对我方 MR/issue 频率施加约束，可投新 Draft MR
  （不再沿用「同仓每轮≤1条」旧限制）；同主题仍先查重。上游件在 `upstream/0001-alertdialog-builder-setondismiss.patch`，
  投递记录见 `SENT.md`、描述见 `MR-DESCRIPTION.md`、commit message 见 `COMMIT-MESSAGE.txt`。
- 回退：`patch -p1 -R` 或直接还原该文件；上游 MR 侧可关闭 `!383` 并删 fork 分支 `feat/alertdialog-builder-setondismiss`。
