# SENT — ATL MR !379 `api-impl: implement WebChromeClient JavaScript dialog callbacks`（Draft，2026-12-22，r136 修三条 nit）

- **MR**：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/379
- **iid**：379 · **state** opened · **draft** **true**（title `Draft: api-impl: implement WebChromeClient JavaScript dialog callbacks`；闭环前保持 Draft）
- **源分支**：`feat/webview-js-dialogs`（fork `xiaquwan1001` 89936235 → upstream 23475119，SSH 推送）
- **提交（2 枚，父链 = 上游 master `2db81583224fa23503ef38ada9dcc25340a5652a`）**：
  1. `07439a33aa700779f83f958cf4e6b92d128f303c` — `api-impl: implement WebChromeClient JavaScript dialog callbacks`（r134 首投）
  2. `6f34527d7db5cf68c994aa37575b235a8be345de` — `api-impl: wait for asynchronous JsResult in script dialogs`
     （r135 增补 + r136 三条 nit 修订：`JsResult` 字段 `volatile`、嵌套内层取消注释、50 ms 分片改为**单个嵌套 main loop + 一次 deadline timeout + Java 侧 JsResult 命中即 quit**（带 wait id 防 late quit 误伤后续 loop））
  - 累计 `2db8158..6f34527`：**6 文件 +306/−1**（0001 = +124/−1，0002 = +192/−10；净额 +306/−1 因 0002 删掉 0001 新加 8 行并替换 2 行；`changes_count=6`）
- **CI**：pipeline **3233083422**（fork 89936235，sha `6f34527d…`）= **success**；前序 3231549238 (`59d0b28e`) 等均 success
  （注意：CI 唯一 job `lint` 只跑 clang-format，抓不到 Java 编译错——reviewer 的 P0 由本地 `meson+ninja` 复核补获）
- **master 构建实证**：r136 重新从 pristine `2db81583` 干净树 `git am` 新 0001+0002（tree 与 work 树 HEAD `6f34527` **逐字相同**），
  在 `/tmp/atl-master-nits-20261222/pristine` 上 `meson setup + ninja` = **144/144 rc=0**（日志 `device/out/atl-webview-dialogs-nits-20261222/master-{meson-setup,ninja}.log`），
  构建后仅 `generated_headers/android_webkit_WebView.h` 重生成变脏（预期）；`javap` 确认 `WebView.class` 含 `native_waitScriptDialog(long,int)` + `native_quitScriptDialogWait(long)`，`JsResult.confirmed/handled` 为 `volatile`。
- **描述**：本地 `MR-DESCRIPTION.md` **1191 字节**（内容 1190 字符 ≤1200，14 行 ≤30）；远端回读 `description` strip 后逐字节相等；
  含 `Assisted-by: pi coding agent (LLM)` + `Signed-off-by:`；已同步「nested main loop + JsResult quit + inner dialogs cancel」表述与 `+306/-1`。
- **reviewer 二复**：`atl-mr379-rereview` 结论 **OK with notes（不阻断）**；r136 已修其三条 nit（volatile、嵌套说明、50 ms 分片）。
- **门禁（r136 最终草稿）**：`upstream-gate check --channel gitlab --kind mr --repo android_translation_layer/android_translation_layer`
  ⇒ **rc=0，PASS 21 / FAIL 0 / WARN 0 / SKIP 0**；receipt `device/out/atl-webview-dialogs-nits-20261222/gate-receipt.json`
  （同目录 `latest.json`；`draft_sha256=5d2a098c…` 与 `sha256sum MR-DESCRIPTION.md` 一致，TTL 至 15:18:08Z）。
- **查重**（2026-12-22 02:36Z，沿用 r134 证据 `/tmp/ug-dedup-atl.json`）：`state=all` issues+MRs+branches 0 命中；
  仅第三方 `!359`（JS 接口/evaluateJavascript/console，无对话框面，合并后需 rebase）。
- **r135 增补证据**：x86 同源构建 + P0 本地补丁点击 OK 后 16 s 内第二次弹窗（confirm→reload，
  `device/out/atl-webview-dialogs-20261222-x86/run3-clean-atl.log`）；arm64 平板 headless weston 弹窗/无 abort/30 s 超时
  （`atl/runtime/reports/atl-arm64-accelerace-real-apk-20261222.md`、`device/out/atl-arm64-20261222/arm4-atl.log`）。
- **reviewer**：`atl-mr379-reviewer` run `cdc9f00e-399e-4b1d-9e87-c75b9dd554b0` 首轮 FAIL（P0×1、should-fix×3、nit×5）；
  P0/P1 已修（重复声明删除、描述修正、master 构建补齐）；r136 修首轮 P2 nit 三条。不得解除 Draft，待维护者评审。
- **r136 本地 r127 验证**：独立目录 `device/out/atl-webview-dialogs-nits-20261222` 从 r127 基线树应用新 0001+0002 构建新前缀
  （未写历史目录 20261221），`meson+ninja` 144/144 rc=0；`--self-test` 81/81 rc=0（复核后 F1 加 3 条断言）；`--build` 四枚探针 APK rc=0；
  五臂 `--run` rc=0，`summary.tsv` 契约全 ok（注意：探针在回调内同步 `confirm()`，新异步等待/quit 路径未被五臂触发，见报告）。
- **相邻缺口另轮 MR**：`AlertDialog.Builder.setOnDismissListener`（P0，`atl/api-impl/patches/atl-alertdialog-dismiss-20261222/`）
  **已投 Draft `!383`**（2026-12-22）；`WebViewClient` API 对齐（P2，`atl/webview/patches/atl-webview-client-r135-20261222/`）仍缺独立 after 证据且 `!359` 未合并。
- **报备**：`atl/webview/reports/atl-nits-20261222.md`（r136 nit 修复全记录）、
  `atl/reports/atl-upstream-send-r134-20261222.md`（首投记录，sha/描述为历史值，现以本文件为准）、
  `atl/runtime/reports/atl-arm64-accelerace-real-apk-20261222.md`、`atl/runtime/reports/worker-atl-accelerace-closure-20261222.md`
