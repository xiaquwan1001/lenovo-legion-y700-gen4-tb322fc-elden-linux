# upstream/ — 面对上游 master 的 MR 备料与投递记录

> 状态：**已投 MR `!379`（Draft）**（2026-12-22 首投 0001；r135 增补 0002 异步 JsResult；r136 修三条 P2 nit，HEAD `6f34527d`；CI 3233083422 success；见 `SENT.md`）。
> 投递门：真实第三方 APK 卡点（Accelerrace，宿主 vscreen + arm64 平板 headless weston）+ 前后判据 + `upstream-gate check` r136 rc=0（PASS 21 / FAIL 0 / WARN 0 / SKIP 0）。
> 证据：`atl/webview/reports/atl-webview-dialogs-real-apk-20261222.md`（宿主）与 `atl/runtime/reports/atl-arm64-accelerace-real-apk-20261222.md`（arm64 平板：弹窗/无 abort/30s 超时；x86 同源点击 OK 实测 confirm→reload）。
> 投递时补了 clang-format 门：原补丁 3 行未格式化，amend 后 0001 为 +124/−1；r136 后 0002 为 +192/−10（净额 +306/−1 因 0002 删掉 0001 新加 8 行并替换 2 行），合计 **6 文件 +306/−1**。
>
> **下一步**：等评审；闭环前保持 Draft（`!359` 合并后需 rebase）；`AlertDialog.Builder.setOnDismissListener` 与 `WebViewClient` API 对齐另轮投递。
> **已知 note（不阻断，MR 冻结 Draft 中保留）**：`git` 跟踪的 `generated_headers/android_webkit_WebView.h` 未随补丁更新（构建会重生成，树会变脏）；reviewer 首轮三条 P2 nit 已于 r136 修完（`volatile`、嵌套注释、单嵌套 loop + deadline + JsResult quit）。

## 文件

| 文件 | 内容 |
|---|---|
| `0001-api-impl-webchrome-js-dialogs-on-master-2db81583.patch` | `git format-patch` 首 commit（6 文件 +124/−1），对上游 master `2db81583` apply rc=0 |
| `0002-api-impl-wait-for-asynchronous-jsresult-on-master-2db81583.patch` | r136 第二 commit（4 文件 +192/−10：异步 JsResult 等待 + first-wins + volatile + 单嵌套 loop/quit），父 0001 |
| `COMMIT-MESSAGE.txt` / `COMMIT-MESSAGE-0002.txt` | 两枚 commit message 正文（不含 AI trailer —— 披露写在 MR 描述） |
| `MR-DESCRIPTION.md` | 已投 MR 描述正文（1191 字节，内容 1190 字符；含 `Assisted-by:` / `Signed-off-by:` 与前后读数；远端回读一致） |
| `SENT.md` | 投递记录（MR !379、sha、CI、门禁、查重回读） |

## 现查基线（只读 API，2026-12-21T12:32:44Z）

- 上游 `master` 头 = `2db81583224fa23503ef38ada9dcc25340a5652a`（`committed_date` 2026-12-12T14:56:45Z，未漂移）。
- 上游快照（本机只读副本）= 历史证据根 `device/out/atl-r96/upstream-src/android_translation_layer`（`git rev-parse HEAD` 逐字 = 上值）。
- 本补丁对 **pristine 2db81583**：r136 新 0001+0002 `git am` 依次 rc=0（tree 与 work 树 HEAD `6f34527d` 逐字相同）；
  并在 `/tmp/atl-master-nits-20261222/pristine`（pristine `2db81583` 干净树 `git am` 新 0001+0002 后的树；
  构建后只差重生成的 `generated_headers`）上跑通完整 `meson setup` + `ninja -C build`
  （144/144 步，日志 `device/out/atl-webview-dialogs-nits-20261222/master-{meson-setup,ninja}.log`，
  产出 `api-impl.jar`、`libtranslation_layer_main.so`、`android-translation-layer`）。**未修改**上游快照/历史证据仓。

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
- **复跑**：`atl/webview/scripts/atl-webview-dialogs-real-apk.sh --run`（`--self-test` 32/32；缺环境 rc=2）；
  证据 = `device/out/atl-webview-dialogs-real-apk-20261222/{summary.tsv,run-real-{baseline,fixed}/,evidence/}`；
  详报 `atl/webview/reports/atl-webview-dialogs-real-apk-20261222.md`。**未上机**（平板无 ATL 运行时 + 前缀 x86-64 vs 平板 aarch64）。

## 投递记录与后续

1. 2026-12-22 已按上列步骤投递：`2db81583` 干净树 `git am` → clang-format 22.1.0-rc3 `-Werror --dry-run` 全 `src/` rc=0 → 查重与频率现查 →
   `upstream-gate check` rc=0（receipt 绑定草稿 sha）→ push fork `feat/webview-js-dialogs` → MR `!379` → 回读（description 逐字节一致、
   `changes_count=6`、`mergeable`、CI `lint` success）→ `SENT.md`。
2. 等待维护者评审；`!359` 若合并需 rebase（同改 `WebChromeClient.java`/`WebView.java`，文本冲突非语义冲突）。
