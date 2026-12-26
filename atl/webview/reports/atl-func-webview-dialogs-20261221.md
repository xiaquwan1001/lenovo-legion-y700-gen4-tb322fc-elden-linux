# ATL 功能面拓展 · WebView JS 对话框回调（`onJsAlert/onJsConfirm/onJsPrompt`，第 132 轮，2026-12-21）

> 写面：`patches-userland/atl-webview-dialogs-20261221/**`（新：主补丁 + 探针 + README + `upstream/` 草案）、
> `scripts/atl-webview-dialogs.sh`（新）、`out/atl-webview-dialogs-20261221/**`（未跟踪产物）、本文件。
> **零外发、零设备动作、未 `git commit`/push、未改其他仓**；只在 `vscreen` profile `lob-remake`（本机宿主 DISPLAY=:1，
> 每臂 `verdict.txt` 的 `profile=lob-remake host_display_stripped=yes (WAYLAND_DISPLAY 断言为空, DISPLAY!=:1) GDK_BACKEND=x11` 为证）；
> 外部命令均套 `timeout -k`。基线只读：历史证据根（`$HIST`）下 `device/out/atl-webview-state-r127-20261217/{src/android_translation_layer,prefix}`
> 与上游 master 只读快照 `device/out/atl-r96/upstream-src/android_translation_layer`（`git rev-parse HEAD` = `2db81583…`）。
> `out/` 未被跟踪（`.gitignore` 未改，`git status --short` 显示 `?? out/`）；本轮无 commit/push。

## 0. 结论（一句话）

**选中缺口** = WebView 的 `WebChromeClient` **JavaScript 对话框回调**（`onJsAlert / onJsConfirm / onJsPrompt`，
r121 §6.1 / r127 §6 明列的余项；**不与**在飞 MR、第三方 `!359` 重叠）。r127 基线树里 `WebChromeClient.java` 只有三个
既有回调（无这三个）、`android.webkit` 下**没有** `JsResult` / `JsPromptResult` 两个类、native 侧没有连 WebKitGTK 的
`script-dialog` 信号。补丁（6 文件 +119 行）落地后，**单变量 A/B + 阴性对照**机判：
**`dialog-baseline` FAIL/`dialog-callbacks-missing` ↔ `dialog-fixed` PASS/`webview-dialogs-ok` ↔ `dialog-blank` FAIL/`negative-control-blank`**；
同 APK（sha `39f10ebe…`）、同 profile、同夹具 env、**只差 ATL 前缀（同一棵树打补丁前后构建出的 3 个产物）**；
`scripts/atl-webview-dialogs.sh --self-test` **44/44**（含 16 条 fixed 坏值必红 + 4 条基线/阴性变异必红 + 4 条环境阴性 rc=2）；
既有 `atl-webview-state` 43/43、`atl-webview-bridge` 37/37、`atl-webview-js` 36/36、`atl-clipboard` 31/31、
`atl-webchrome-client` 44/44、`atl-sandbox` 17/0（配齐历史环境变量后）不回归；残留 `android-translation-layer` 进程 0。
**上游化**：当前上游 `master` 头现查仍是 `2db81583224fa23503ef38ada9dcc25340a5652a`（2026-12-12，未漂移）；
面对 master 的干净补丁（`git apply --check` rc=0，且完整 `meson setup`+`ninja` 144/144 步编过）+ commit message + MR 描述草案
（含 `Assisted-by: pi coding agent (LLM)` 披露行）落 `patches-userland/atl-webview-dialogs-20261221/upstream/`；**本轮未发**。

## 1. 缺口选择与源码现查（不猜，逐条）

依据（只读）：`TRAJECTORY.md`、`reports/atl-feature-upstream-r127-20261217.md`、`reports/atl-func-r121-20261217.md`、
`reports/route-plan-20261220-atl.md`、`reports/atl-maintainer-reply-r133-20261219.md`，以及本轮源码只读现查。

| 候选 | 现查读数 | 判 | 理由 |
|---|---|---|---|
| `loadUrl` http(s) 网络路径 | 需断网夹具 + 本地 HTTP 服务 | 排除 | 既定排除项：网络夹具面，非 framework 桩 |
| 剪贴板写半边 / `!377` 读路径 | `!377` 已 closed；写半边要摸宿主剪贴板 | 排除 | 既定排除项 + 维护者安全理由 |
| unity WSI / OpenXR / 多进程 / 32 位 | T105 决策③/②/⑥；r96 判死 | 排除 | 既定排除项 |
| WebChromeClient 其余回调 `onCreateWindow/onShowFileChooser/onPermissionRequest` | 需窗口/文件选择器/权限 UI 夹具 | 排除（本轮） | 阴性对照要摸宿主 UI/文件面，机制重 |
| `evaluateJavascript` 并发 / `removeJavascriptInterface` | 与 `!359` 面相邻（JS 接口/evaluateJavascript/console） | 排除 | 与在飞第三方 `!359` 重叠 |
| **`onJsAlert / onJsConfirm / onJsPrompt` + `JsResult/JsPromptResult` + `script-dialog`** | r127 基线树：`WebChromeClient.java` 16 行（第 5/7/9 行只有 `onProgressChanged`/`onReceivedTitle`/`onConsoleMessage`，无三个 JS 对话框回调）；`src/api-impl/android/webkit/` 下 `ls \| grep -E '^Js'` 空（无 `JsResult`/`JsPromptResult`）；`android_webkit_WebView.c:156-160` 只连 `load-changed`/`decide-policy`/`notify::title`/`notify::estimated-load-progress`，无 `script-dialog`；上游 master 同面更空（`WebChromeClient.java` 4 行空类；`WebView.java:77` `setWebChromeClient(WebChromeClient dummy) {}`；C 侧 `:74-75` 只连 load-changed/decide-policy） | **选中** | r121/r127 明列余项；WebKitGTK 6.0 有一等 `script-dialog` 信号与 `WebKitScriptDialog` API（`/usr/include/webkitgtk-6.0/webkit/WebKitScriptDialog.h`）；纯程序化回调，可在无头 bwrap 机判，不碰剪贴板/网络/宿主桌面；与 `!359`、在飞 MR 无功能重叠 |

**判据设计**（`patches-userland/atl-webview-dialogs-20261221/probe/`）：
`DialogProbeActivity` 建 `WebView` + 装 `WebChromeClient` 覆写三个回调（编译期 `@Override` 对着 API 35
`android.jar`，与 `javap android.webkit.WebChromeClient` 签名同形），加载内联 JS：
`alert('ATL-R132-ALERT')` → `confirm('ATL-R132-CONFIRM-YES')`（client `confirm()`）→
`confirm('ATL-R132-CONFIRM-NO')`（client `cancel()`）→ `prompt('ATL-R132-PROMPT','ATL-R132-DEFAULT')`
（client `confirm("ATL-R132-REPLY")`）→ `document.location=` 自定义 scheme `atlprobe://dialog?...`；
`WebViewClient.shouldOverrideUrlLoading` 拦下并打 `PROBE js_result url=...`，**同时验证回调参数与返回值回传 JS**。
两变体只差 `ProbeData.DO_DIALOG`（`true`=装 client+加载页面；`false`=只建 WebView，阴性对照）。

## 2. 补丁要点（`patches-userland/atl-webview-dialogs-20261221/0001-webchrome-js-dialogs.patch`）

基线 = r127 树（pin `b87f0455fda749b8138eba52dee45e0105861656` + r110 + r116 + r121 + r127）。补丁 6 文件 **+119/−0**
（`git apply --stat`；`git -C <r127 树> apply --check` rc=0）：

| 文件 | 改动 | 要点 |
|---|---|---|
| `src/api-impl-jni/widgets/android_webkit_WebView.c` | +35 | 新增 `web_view_script_dialog()`：`webkit_script_dialog_get_dialog_type/get_message`、prompt 用 `prompt_get_default_text`；调 `J__WebView__internalScriptDialog(env, jobj, type, msg, default)`；confirm 调 `confirm_set_confirmed`，prompt 调 `prompt_set_text`（取消传 `NULL`）；constructor 里 `g_signal_connect(...,"script-dialog",...)`；`ATL_UGLY_ENABLE_WEBVIEW` 门控 |
| `src/api-impl/android/webkit/JsResult.java`（新） | +27 | `public final void cancel()/confirm()` + 包内 `isConfirmed()/isHandled()`（与 API 35 同签名） |
| `src/api-impl/android/webkit/JsPromptResult.java`（新） | +15 | `public void confirm(String result)` + 包内 `getStringResult()` |
| `src/api-impl/android/webkit/WebChromeClient.java` | +12 | 三个 `boolean onJsAlert/onJsConfirm/onJsPrompt(...)`，默认 `return false` |
| `src/api-impl/android/webkit/WebView.java` | +28 | `@Export String internalScriptDialog(int type, String message, String defaultValue)`：按 0/1/2 分派三个回调，返回 `1`/`0`/`1\n<text>`；URL 用 r127 的 `url` 字段；无 client/返回 false 时按取消/关闭处理 |
| `src/api-impl/meson.build` | +2 | 源表加 `JsPromptResult.java`、`JsResult.java` |

**构建一致性**：新增 `@Export` ⇒ `handle_cache` BSS 变大（r121 §3.3 坑）。因此 `--build-prefix` 在**同一棵树**先反打补丁构建未修基线、
再打补丁构建已修版本，并把 **3 个产物**（`api-impl.jar`、`natives/libtranslation_layer_main.so`、`bin/android-translation-layer`）
分别装进 `prefix-base` / `prefix`，两臂各自自洽；单变量证明见 §3。

## 3. 三臂读数（同一次 `--run`）

命令（在 armlinux-atl 仓根；`$HIST` = 历史证据根；`ATL_HOST_DISPLAY=:1`）：

```bash
export ATL_ART_OUT=$HIST/device/out/atl-20261204/src/art_standalone/out/host/linux-x86
export ATL_DIALOG_BASE_TREE=$HIST/device/out/atl-webview-state-r127-20261217/src/android_translation_layer
export ATL_DIALOG_BASE_PREFIX=$HIST/device/out/atl-webview-state-r127-20261217/prefix
export ATL_HOST_DISPLAY=:1
bash scripts/atl-webview-dialogs.sh --build-prefix                                   # rc=0；同树先未修后已修构建，日志 2× api-impl.jar、0 error
bash scripts/atl-webview-dialogs.sh --build                                         # rc=0；两枚探针 APK
timeout -k 20 600 bash scripts/atl-webview-dialogs.sh --run -t 40                    # rc=0
```

| 臂 | 唯一差异 | APK（sha256 前 8） | ATL 前缀 | verdict / reason | contract | stage / attribution | PROBE 读回 |
|---|---|---|---|---|---|---|---|---|
| **dialog-baseline** | 前缀 = `prefix-base`（**同树未打补丁**构建；jar sha `6a29825b…`，.so `9ea0c609…`，exe `a790ae6e…`） | `atl-dialog-probe.apk`（`39f10ebe`） | 未修 | **FAIL / dialog-callbacks-missing** | ok | `5-window / ran_ok`（`atl_rc=124 window_hit=1`） | 仅 `PROBE onCreate do_dialog=true` + `content_view_set`；**0 条 `PROBE js_*`**（WebKitGTK 走自己的默认对话框，页面未走完、无 `page_finished`） |
| **dialog-fixed** | 前缀 = `prefix`（**同树打补丁后**构建；jar `d8af8825…`，.so `75bf8576…`，exe `7378381b…`） | **同一枚** `atl-dialog-probe.apk`（`39f10ebe`） | 已修 | **PASS / webview-dialogs-ok** | ok | `5-window / ran_ok`（`atl_rc=124 window_hit=1`） | `js_alert msg=ATL-R132-ALERT url=about:blank`；`js_confirm msg=ATL-R132-CONFIRM-YES action=confirm url=about:blank`；`js_confirm msg=ATL-R132-CONFIRM-NO action=cancel url=about:blank`；`js_prompt msg=ATL-R132-PROMPT default=ATL-R132-DEFAULT url=about:blank`；`page_finished url=about:blank`；`js_result url=atlprobe://dialog?yes=true&no=false&prompt=ATL-R132-REPLY` |
| **dialog-blank**（阴性对照） | APK `DO_DIALOG=false`，同已修前缀 | `atl-dialog-blank.apk`（`1febfc1d`） | 已修 | **FAIL / negative-control-blank** | ok | `5-window / ran_ok`（`atl_rc=124 window_hit=1`） | 仅 `onCreate do_dialog=false` + `content_view_set` + `dialog_skipped (negative control)`；**0 条 `PROBE js_*`** |

- 摘要：`out/atl-webview-dialogs-20261221/summary.tsv`；每臂 `run-dialog-{baseline,fixed,blank}/verdict.txt` + `sandbox.out` +
  `atl-dialog-*/raw/atl.log` + `stages.tsv`。
- **单变量证明**：`LC_ALL=C diff -rq --no-dereference prefix-base prefix` → **只 3 个文件 differ**，正是 §2 的 3 个产物
  （见 `out/atl-webview-dialogs-20261221/prefix-vs-base.diff`；sha 见 `prefix-artifacts.sha256`）；其余 780+ MB 前缀文件逐字节相同。
- 三臂 `env_spec` 逐字相同（`WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1` 口径，逐字见 summary.tsv），
  每臂 `host_display_stripped=yes`。
- **字节码证据**（`dexdump -d` 对两枚 jar 的 `classes.dex`）：类数 **1701 → 1703**（+2 = `Landroid/webkit/JsResult;` 与
  `Landroid/webkit/JsPromptResult;`）；`onJsAlert/onJsConfirm/onJsPrompt/internalScriptDialog` 命中 **0→3/0→3/0→3/0→2**。
- **构建/产物**：`out/atl-webview-dialogs-20261221/build-prefix.log` 里 `Generating api-impl.jar` 2 次、`error:` 0 行；
  base-artifacts/fixed-artifacts 与前缀一致；`probe-apks.sha256`（probe `39f10ebe…`、blank `1febfc1d…`）。

## 4. 自检（有牙）与回归

`bash scripts/atl-webview-dialogs.sh --self-test` → **`SELF-TEST PASS: 44/44 对照符合契约（含判红阴性对照）`** rc=0：

- 正例 4：fixed 正例 / NUL 前缀行仍可解析（r109 ART NUL 坑）/ baseline 桩态 / blank 阴性；
- **fixed 坏值必红 16 条**：alert 错值、缺 alert、confirm-yes 动作错、缺 confirm-yes、confirm-no 动作错、缺 confirm-no、
  prompt default 错、缺 prompt、prompt url 错、无 `page_finished`、缺 `js_result`、返回值 prompt 错、返回值 yes=false、
  alert 重复（call-count）、空日志、缺 `content_view_set`；
- **baseline 异常 2 条**：未修前缀竟有 `js_*` 回调（判红为 `PASS unexpected-dialog-callbacks` ⇒ 契约 mismatch）、无启动行；
- **blank 变异 2 条**：出现 `js_*` 标记（`PASS criterion-vacuous` ⇒ mismatch）、缺 `dialog_skipped`；
- 臂契约 8、单变量结构 7（同 APK / blank 不同 APK / 前缀不同 / baseline 用 `*/prefix-base` / fixed·blank 同前缀 /
  三臂 env 相同 / env 含两夹具开关）、环境阴性 4（APK sha 不符 / 缺 APK / 未知臂 / 前缀缺件 ⇒ rc=2，绝不混成判 FAIL）、幂等 1。

既有脚本回归（均 `timeout -k`；读数逐字）：

| 配置 | 命令 | 读数 |
|---|---|---|
| 既有 WebView 判据 | `bash scripts/atl-webview-state.sh --self-test` | **43/43 PASS** rc=0 |
| 既有 WebView 桥判据 | `bash scripts/atl-webview-bridge.sh --self-test` | **37/37 PASS** rc=0 |
| 既有 JS 求值判据 | `bash scripts/atl-webview-js.sh --self-test` | **36/36 PASS** rc=0 |
| 既有剪贴板判据 | `bash scripts/atl-clipboard.sh --self-test` | **31/31 PASS** rc=0 |
| 既有 WebChromeClient 判据 | `bash scripts/atl-webchrome-client.sh --self-test` | **44/44 PASS** rc=0 |
| `atl-sandbox.sh`（裸跑） | `bash scripts/atl-sandbox.sh --self-test` | **PASS=8 FAIL=9 rc=1**（环境缺件：本通用仓无 `out/atl-20261204/.../atl_test_apks` 与 opensles shim ⇒ S2/S3/S8-12/S16/S17 缺夹具；非本轮回归） |
| `atl-sandbox.sh`（配齐历史环境） | `ATL_TEST_APKS=$HIST/.../atl_test_apks ATL_OPENSLES_SHIM=$HIST/.../libopensles_shim.so ATL_PREFIX=$HOME/.local/atl-wrap-20261205 ATL_ART_OUT=$HIST/.../art_standalone/out/host/linux-x86 bash scripts/atl-sandbox.sh --self-test` | **PASS=17 FAIL=0 rc=0** |

残留进程：`ps -eo comm | grep -cx android-translation-layer` = **0**。`scripts/` 只新增 `atl-webview-dialogs.sh`（未改既有 `atl-*.sh`）。
`vscreen` 收工后 `vscreen stop lob-remake`。

## 5. 上游化备料（未外发）

**现查**（GitLab API 只读；凭据只从 `~/.config/pi-auto/tokens.env` 现读、未打印/未落盘；2026-12-21T12:32:44Z）：
- 上游 `master` 头 = `2db81583224fa23503ef38ada9dcc25340a5652a`（`committed_date` 2026-12-12T14:56:45Z，未漂移）；
  只读快照 `device/out/atl-r96/upstream-src/android_translation_layer` 的 `git rev-parse HEAD` 与之一致。
- **查重**（分母 = `/tmp/atl-dedup-20261220/` 全量 `state=all`：issues **130** / MRs **377**）：
  `onJsAlert`、`onJsConfirm`、`onJsPrompt`、`JsPromptResult`、`script-dialog` 本地 grep 全 **0**；`WebChromeClient` = issues 0 / MRs **1** = 第三方 **`!359`**
  （`WebView: JavaScript interfaces, evaluateJavascript and console logging`）。另查 API search（2026-12-21）上述关键词均空；`!359` 逐文件 diff 8 文件不含
  `onJsAlert/onJsConfirm/onJsPrompt/JsResult/JsPromptResult/script-dialog` ⇒ **功能面不重叠**；两者同改 `WebChromeClient.java`/`WebView.java` ⇒
  `!359` 合并后需 rebase（文本冲突，非语义）。我方在飞 `!368/!369/!373/!374/!375/!376` 与 `#129/#130` 无此面。
- **草案文件**（均在 `patches-userland/atl-webview-dialogs-20261221/upstream/`）：
  - `upstream/0001-api-impl-webchrome-js-dialogs-on-master-2db81583.patch`：`git format-patch` 单提交，6 文件 +123/−1；
    对 pristine `2db81583` `git apply --check` rc=0；在 `/tmp` 副本上 `meson setup` + `ninja -C build` **144/144 成功**（仅编过，未在 master 前缀上跑三臂）；
  - `upstream/COMMIT-MESSAGE.txt`：12 行、最长 75 列（subject + 两短段；无 AI trailer，按 r133 §5）；
  - `upstream/MR-DESCRIPTION.md`：含前后探针读数 + `Assisted-by: pi coding agent (LLM)` 披露行。
- **关键说明**：master 上的补丁比本地 r127 补丁多补了 `webChromeClient` 字段/setter（master `setWebChromeClient` 是空函数）与 `url` 记录，
  故 6 文件 +123/−1（本地 r127 版 +119/−0）；语义相同。**本件暂不发**：按 r133 §5（新 MR 须有真实 APK 卡点 + 前后判据），
  目前只有自写探针证据，留作草案，等真实卡点或维护者要该面。

## 6. 限制 / 未证实项

1. **`WEBKIT_SCRIPT_DIALOG_BEFORE_UNLOAD_CONFIRM`**：`onbeforeunload` 对话框未处理（回调返回 `FALSE` 交回 WebKit 默认），本轮只做 alert/confirm/prompt 三型。
2. **没有默认 UI**：无 client 或 client 返回 `false` 时直接按取消/关闭处理（不弹 AOSP 式默认对话框）；文档已写明。
3. **baseline 行为**：未修前缀下 WebKitGTK 的默认对话框会阻塞页面，故 baseline 日志**没有 `page_finished`**；判据只要求
   `onCreate do_dialog=true` + `content_view_set` + 0 条 `js_*`，不要求 `page_finished`（fixed 臂才要求）。
4. **探针 `page_started` 标记未发射**：`DialogProbeActivity` 的 `onPageStarted` 用 API 35 的 3 参 `@Override`，而 ATL 的
   `WebViewClient` 调 2 参；探针源未动（与已跑 APK sha 一致），判据不依赖该行。
5. **探针源与已跑 APK**：`probe/java/.../DialogProbeActivity.java` sha256 `016dfc1bd4a71ae208738a10318bbc5e299475aa14d3c3a755c5c744323bb39d` 对应
   `atl-dialog-{probe,blank}.apk`（`39f10ebe`/`1febfc1d`）；轮中曾想改探针加 2 参 `onPageStarted`，编辑失败未落盘，源保持与已跑 APK 一致
   （见 `out/.../probe-apks.sha256`）。
6. **上游口径**：`patches-userland/atl-webview-dialogs-20261221/upstream/README.md` 记录现查/查重；r133 §5 的真实 APK 卡点门未满足 ⇒
   本件不得当「已可发」；`!359` 若合并需 rebase。
7. **未做**：16 枚全语料重基线未跑；既有 WebView 判据只跑 `--self-test`（离线）未在新前缀跑 `--run`；上游 patch 只做 `apply --check` + 编译，
   未在上游前缀上跑探针三臂（本轮要求的三臂是本地 r127 基线）。
8. **`out/` 未跟踪**：本仓 `.gitignore` 仅 `.pi/`，本轮新增 `out/atl-webview-dialogs-20261221/`（约 2.0 GB）为未跟踪产物；
   未改 `.gitignore`、未 `git add`/commit/push；后续如要入库需另行裁定是否忽略 `out/`。

## 7. 复现命令总表

```bash
cd /home/xuqianhui/projects/armlinux-atl
export HIST=<历史证据根>
export ATL_ART_OUT=$HIST/device/out/atl-20261204/src/art_standalone/out/host/linux-x86
export ATL_DIALOG_BASE_TREE=$HIST/device/out/atl-webview-state-r127-20261217/src/android_translation_layer
export ATL_DIALOG_BASE_PREFIX=$HIST/device/out/atl-webview-state-r127-20261217/prefix
export ATL_HOST_DISPLAY=:1
bash scripts/atl-webview-dialogs.sh --self-test                                    # 44/44
timeout -k 20 900 bash scripts/atl-webview-dialogs.sh --build-prefix               # 同树先后构建 prefix-base/prefix
timeout -k 20 300 bash scripts/atl-webview-dialogs.sh --build                      # 两枚探针 APK
timeout -k 20 600 bash scripts/atl-webview-dialogs.sh --run -t 40                  # 三臂 rc=0
git -C "$HIST/device/out/atl-webview-state-r127-20261217/src/android_translation_layer" \
  apply --check patches-userland/atl-webview-dialogs-20261221/0001-webchrome-js-dialogs.patch   # rc=0
git -C "$HIST/device/out/atl-r96/upstream-src/android_translation_layer" \
  apply --check patches-userland/atl-webview-dialogs-20261221/upstream/0001-api-impl-webchrome-js-dialogs-on-master-2db81583.patch  # rc=0
```
