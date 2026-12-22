# atl-alertdialog-dismiss-20261222 — AlertDialog.Builder.setOnDismissListener（P0）

- 基线：r127 + 0001/0002；补丁 `0001-alertdialog-builder-setondismiss.patch`（`AlertDialog.java` +6 行，转发到 `Dialog.setOnDismissListener`）。
- 真实 APK 卡点：Accelerrace `MyWebChromeClient.onJsConfirm` 回调后调
  `Builder.setOnDismissListener` ⇒ 原前缀 `NoSuchMethodError` + ART `JNI DETECTED ERROR` + abort（rc=134）；
  打本补丁后弹窗显示、`setOnDismissListener called`、无 abort（arm64 平板与 x86 均见
  `atl/reports/atl-arm64-accelerace-real-apk-20261222.md`）。
- 状态：**未投上游**（同仓每轮 ≤1 条；`!379` 仍 Draft）。下一轮单独 MR，需按 upstream-gate 走披露/门禁。
- 回退：`patch -p1 -R` 或直接还原该文件。
