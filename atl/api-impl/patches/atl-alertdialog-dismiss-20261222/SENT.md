# SENT — ATL MR !383 `api-impl: add AlertDialog.Builder.setOnDismissListener`（Draft，2026-12-22）

- **MR**：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/383
- **iid**：383 · **state** opened · **draft** **true**（title `Draft: api-impl: add AlertDialog.Builder.setOnDismissListener`；保持 Draft，待维护者评审）
- **源分支**：`feat/alertdialog-builder-setondismiss`（fork `xiaquwan1001` 89936235 → upstream 23475119，SSH 推送）
- **提交（1 枚，父 = 上游 master `2db81583224fa23503ef38ada9dcc25340a5652a`）**：
  `2bde3cc05ea496cc79d446d3d9504d1856914a83` — `api-impl: add AlertDialog.Builder.setOnDismissListener`
  （`src/api-impl/android/app/AlertDialog.java` **1 文件 +6/−0**；commit 内无 `Signed-off-by`、无 AI trailer）
- **补丁**：`upstream/0001-alertdialog-builder-setondismiss.patch`（`git format-patch -1` 生成；对 pristine `2db81583` `git am` rc=0）
- **CI**：pipeline **3232906153**（fork 89936235，sha `2bde3cc0…`，ref `feat/alertdialog-builder-setondismiss`）= **success**；
  job `lint` **19214453464** success（28.9 s）
- **构建验证（pristine 2db81583 + 本补丁的干净树）**：`meson setup` rc=0、`ninja -C build` rc=0（末轮 119/119，0 FAILED）；
  `build/src/api-impl/hax.jar` 内 `android/app/AlertDialog$Builder.class` 经 `javap` 含
  `public android.app.AlertDialog$Builder setOnDismissListener(android.content.DialogInterface$OnDismissListener)`；
  `clang-format 22.1.0-rc3 -Werror --dry-run` 对 `AlertDialog.java` rc=0。
- **描述**：本地 `MR-DESCRIPTION.md` = 982 字符（strip）/ 12 行（门禁计 983 字符含尾换行）；远端回读 `description` strip 后逐字节相等（982 B）；
  含 `Assisted-by: pi coding agent (LLM)` + `Signed-off-by:`。
  - **关于 Signed-off-by**：用户口径 = ATL 路线不要求 Signed-off-by，commit **未加**；
    MR 描述尾的 `Signed-off-by:` 是 `upstream-gate` 对 `kind=mr` 的通用 U10 硬规则要求（仅描述，非 commit trailer），
    先不加跑门禁仅 U10 FAIL 的 receipt 见 `device/out/atl-upstream-send-alertdialog-20261222/receipt-nosob.json`；
    ATL 上游本身未要求 DCO/SOB。
- **门禁**：`upstream-gate check --channel gitlab --kind mr --repo android_translation_layer/android_translation_layer`
  ⇒ **rc=0，PASS 20 / WARN 1 / FAIL 0 / SKIP 0**；receipt
  `device/out/atl-upstream-send-alertdialog-20261222/receipt.json`（`latest.json` 同目录，绑定描述 sha `77abd740…`，TTL 4h）；
  WARN = U4（查重命中 1 条 = 我方自己的 `!379`，已给 `new:` 决策）。
- **投前查重（2026-12-22 10:44Z，GitLab API `state=all`）**：issues `setOnDismissListener`/`OnDismissListener`/`AlertDialog.Builder` 全 0；
  issues `Dialog` 命中 `#100`（JNI 异常未清，无关）；MRs `setOnDismissListener`/`OnDismissListener`/`AlertDialog.Builder`/`dismiss`
  均只命中 **`!379`**（我方上一枚 MR，主题是 WebChromeClient JS 对话框回调，仅把本缺方法写成独立缺口）；
  MRs `AlertDialog` 命中 `!379` + `!303`/`!256`/`!9`（后三为异常清理/AlertDialog 早期实现，无关）；分支 8 条 0 命中同题。
  结论：**无同题件**，不硬停。原始响应在 `device/out/atl-upstream-send-alertdialog-20261222/dedup*.json`、`branches.json`。
- **频率（2026-12-22 10:50Z 现查）**：我方该仓共 8 条 MR（0 merged / 7 opened / 1 closed）；`prs_24h=1`（`!379`）、`prs_7d=3`、
  `comments_24h=0`、`comments_7d=5`（均在冷通道软线以下）。
- **证据**：
  - 未修：真实 APK Accelerrace `org.asafonov.accelerace` 0.12 在 `onJsConfirm` 后调 `Builder.setOnDismissListener`
    ⇒ `NoSuchMethodError` + ART abort（rc=134），`atl/webview/reports/atl-webview-dialogs-real-apk-20261222.md`。
  - 已修：带本地 `setOnDismissListener` 补丁的 arm64 运行：`setOnDismissListener called` / `showing the Dialog`，
    无 `NoSuchMethodError`/abort，`atl/runtime/reports/atl-arm64-accelerace-real-apk-20261222.md`。
- **报备**：`atl/reports/atl-upstream-send-alertdialog-20261222.md`；证据目录 `device/out/atl-upstream-send-alertdialog-20261222/`。
