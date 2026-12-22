# upstream/ — 面对上游 master 的草案（未外发）

> 状态：**仅备料**。未 push、未建 MR/issue、未评论、未发信；本轮零外发。
> **未发原因（除本轮纪律外）**：r133 §5 新规 = 不再以「填能力矩阵」为由提 MR，候选须有**真实 APK 卡点 + 前后判据**。
> 2026-12-22 已补**真实第三方 APK 卡点**（Accelerrace，见下「真实第三方 APK 卡点」与 `MR-DESCRIPTION.md`）；
> 证据是 **宿主 vscreen（未上机）**——平板现查无 ATL 运行时且前缀仅 x86-64（平板 aarch64），详见
> `atl/reports/atl-webview-dialogs-real-apk-20261222.md` §4。**外发门仍未过 ⇒ 本件仍不发**，是否够发由父会话/用户裁定。
>
> **上一待办（用户 2026-12-21 确认，2026-12-22 部分完成）**：找真实第三方 APK 在 ATL 下因
> `onJsAlert/onJsConfirm/onJsPrompt` 缺失而卡住的现场，录「未修/已修」前后判据。**已找到并录好（宿主 vscreen）**；
> 剩余：**上机**（需 aarch64 ATL 前缀 + art_standalone，本轮无产物）与**外发门**。

## 文件

| 文件 | 内容 |
|---|---|
| `0001-api-impl-webchrome-js-dialogs-on-master-2db81583.patch` | `git format-patch` 单提交（6 文件 +123/−1），对上游 master `2db81583` `git apply --check` rc=0 |
| `COMMIT-MESSAGE.txt` | commit message 正文（12 行，≤75 列；不含 AI trailer —— r133 §5 口径，披露写在 MR 描述） |
| `MR-DESCRIPTION.md` | MR 描述草案（含 `Assisted-by: pi coding agent (LLM)` 披露行 + 前后探针读数） |

## 现查基线（只读 API，2026-12-21T12:32:44Z）

- 上游 `master` 头 = `2db81583224fa23503ef38ada9dcc25340a5652a`（`committed_date` 2026-12-12T14:56:45Z，未漂移）。
- 上游快照（本机只读副本）= 历史证据根 `device/out/atl-r96/upstream-src/android_translation_layer`（`git rev-parse HEAD` 逐字 = 上值）。
- 本草案补丁对 **pristine 2db81583**：`git apply --check` rc=0；`git apply --stat` 6 文件 +123/−1；
  并且在 `/tmp` 副本上跑通完整 `meson setup` + `ninja -C build`（144/144 步，产出 `api-impl.jar`、`libtranslation_layer_main.so`、
  `android-translation-layer`）。**未修改**上游快照/历史证据仓。

## 查重证据（只读）

- 分母（2026-12-20 全量落盘 `/tmp/atl-dedup-20261220/`）：ATL issues **130**、MRs **377**（`state=all`）。
  本地 grep 关键词命中：`onJsAlert` / `onJsConfirm` / `onJsPrompt` / `JsPromptResult` / `script-dialog` = **全 0**；
  `WebChromeClient` = issues 0 / MRs **1** = **第三方 `!359`**（`yourilima`，`WebView: JavaScript interfaces,
  evaluateJavascript and console logging`）。
- 2026-12-21T12:32:44Z 再查 GitLab search API（issues/MRs，`onJsAlert|onJsConfirm|onJsPrompt|JsPromptResult|script-dialog`）均返回空；
  另查我方在飞 MR `!368/!369/!373/!374/!375/!376` 与 `#129/#130` 均为 libandroid/media/api-impl 其他面，**无 JS 对话框面**。
- `!359` 逐文件 diff 现查（`merge_requests/359/changes`，8 文件 = `ConsoleMessage.java`、`JavascriptInterface.java`、
  `ValueCallback.java`、`WebChromeClient.java`、`WebView.java`、`meson.build`、`android_webkit_WebView.h/.c`）：
  内容是 JS 接口 / `evaluateJavascript` / console 日志，**不含** `onJsAlert/onJsConfirm/onJsPrompt`、`JsResult/JsPromptResult`、
  `script-dialog`。与本件**功能面不重叠**，但两者都改 `WebChromeClient.java` / `WebView.java` ⇒ `!359` 合并后需 rebase 本补丁
  （文本相邻冲突，非语义冲突）。

## 与本地 r127 基线补丁的差别（为什么两份 patch 不一样）

- `../0001-webchrome-js-dialogs.patch` 打在 **r127 树**（pin `b87f0455` + r110 + r116 + r121 + r127 本地补丁）：该树已有
  r121 的 `webChromeClient` 字段与 r127 的 `url` 字段，所以只加 3 个回调 + 2 个类 + `internalScriptDialog` + C 侧 signal。
- 本目录的 master 补丁打在 **2db81583**：master 只有空 `WebChromeClient` 类和空 `setWebChromeClient(WebChromeClient dummy) {}`，
  且 `WebView` 没有 `url` 字段 ⇒ 补丁额外补上 `webChromeClient` 字段/setter 与 `internalLoadChanged` 里记 `url`，
  使 `onJsAlert(view, url, ...)` 的 `url` 参数可用（探针实测 `url=about:blank`）。
- 两份补丁的语义一致：`JsResult`/`JsPromptResult` 类、三个 callback 声明与分派、`script-dialog` 回调、prompt 文本回传。

## 真实第三方 APK 卡点（2026-12-22 补；宿主 vscreen，未上机）

- **APK**：Accelerrace，包名 `org.asafonov.accelerace`，v0.12 / versionCode 12，minSdk 29 / targetSdk 35，911,070 B；
  F-Droid 官方仓库 `https://f-droid.org/repo/org.asafonov.accelerace_12.apk`；sha256
  `fe705a1599e6ce0c86f6a288bc361c9ffb3f6885dcfcc0baacca1921fe7a5a9e`（与 F-Droid `index-v2.json` 逐字一致）；
  源码 `https://github.com/asafonov/accelerace.apk`（MIT；F-Droid 元数据逐字）。
- **为何命中**：`MainActivity.java:32-34` 装 `MyWebChromeClient` 并 `loadUrl("file:///android_asset/index.html")`；
  `MyWebChromeClient.java:17/43/77` 覆写 `onJsAlert/onJsConfirm/onJsPrompt`（`android.app.AlertDialog`）；
  `assets/main.js:400` 撞车时 `if (confirm('Game over. Start again?')) location.reload()`。游戏自动开局、无需点击，
  撞车即触发 JS `confirm()`（随机横坐标，本轮约 12 s 撞车；未修臂截图 t=20/30/40/45 s 四帧全同 = 冻结）。
- **未修/已修判据（同 APK、同 `lob-remake` profile、同 env `WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1`，只差 ATL 前缀）**：
  - 未修 `prefix-base`：**FAIL / `dialog-callbacks-missing`** —— App 启动出窗（`window_hit=1`），0 条 AlertDialog/回调标记；
    画面冻结在 WebKitGTK 页内默认对话框 `JavaScript - android-asset:///assets/index.html` / `Game over. Start again?`。
  - 已修 `prefix`：**PASS / `webview-dialogs-ok`** —— `AlertDialog.Builder setTitle 'asafonov.org'` /
    `setMessage 'Game over. Start again?'` / `setPositiveButton 'OK'` / `setNegativeButton 'Cancel'`；栈帧
    `org.asafonov.accelerace.MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:44)` 与
    `android.webkit.WebView.internalScriptDialog(WebView.java:264)`；WebKit 默认对话框不再出现。
  - **独立缺口（不在本 MR 面）**：回调后 App 调 `AlertDialog.Builder.setOnDismissListener`，ATL 的 Builder 没有该方法 ⇒
    `NoSuchMethodError` → ART abort（`atl_rc=134`）。即回调分派已通，但该 App 的对话框 UI 仍被另一个 ATL API 缺口挡住。
- **复跑**：`atl/scripts/atl-webview-dialogs-real-apk.sh --run`（`--self-test` 32/32；缺环境 rc=2）；
  证据 = `device/out/atl-webview-dialogs-real-apk-20261222/{summary.tsv,run-real-{baseline,fixed}/,evidence/}`；
  详报 `atl/reports/atl-webview-dialogs-real-apk-20261222.md`。**未上机**（平板无 ATL 运行时 + 前缀 x86-64 vs 平板 aarch64）。

## 投递前剩余步骤（若父会话批准外发）

1. 在 `2db81583` 干净树 `git am` 本目录 `.patch`；核对 `clang-format` 门（本件改 C 文件 `android_webkit_WebView.c`，需 CI 同版本
   `clang-format -Werror --dry-run` 对改后 C 文件 rc=0；`.java` 不在 CI 检查面）。
2. 按 T109 三件前提再查一次 `state=all` 查重（`!359` 是否已合并 ⇒ 合并后先 rebase）。
3. 外发门（用户批准 + 每仓每轮 ≤1 条）→ push fork 分支 → 建 MR（描述粘贴 `MR-DESCRIPTION.md` 正文，含披露行）→ 记录 `SENT.md`。
4. 若后续真实 APK 卡点出现，把真实 App 前后读数替换/补充进 MR 描述（满足 r133 §5）。
