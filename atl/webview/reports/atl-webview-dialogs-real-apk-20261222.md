# ATL WebView JS 对话框 · 真实第三方 APK 卡点（Accelerrace，2026-12-22）

> 写面（归并后工作区 `~/y700-elden`，atl 主题）：`atl/webview/scripts/atl-webview-dialogs-real-apk.sh`（新）、
> `atl/webview/patches/atl-webview-dialogs-20261221/upstream/{README.md,MR-DESCRIPTION.md}`、
> `atl/webview/reports/atl-webview-dialogs-real-apk-20261222.md`（本文件）、`device/out/atl-webview-dialogs-real-apk-20261222/**`
> （未跟踪产物；`device/out/*` 已被 `.gitignore` 排除）。
> **零外发、未改 ATL 源码/补丁、未改既有 `atl-*.sh`、未 `git add device/out/`**；可视化/ATL 运行全部在 `vscreen` profile
> `lob-remake`（内层 `DISPLAY=:0`，宿主桌面 `:1` 被 `atl-sandbox.sh` 剥掉，`GDK_BACKEND=x11`）；外部命令均套 `timeout -k`。
> ATL 前缀基线只读：`device/out/atl-webview-dialogs-20261221/{prefix-base,prefix}`（r127 树同树先未修后已修构建；
> `prefix-base` vs `prefix` 现查仍只 3 个产物 differ，sha 见 §5）。

## 0. 结论（一页内数字）

- **真实第三方 APK** = **Accelerrace**（包名 `org.asafonov.accelerace`，v0.12 / versionCode 12，minSdk 29 / targetSdk 35，
  911,070 B，F-Droid 官方仓库；作者 Alexander Safonov，MIT）。APK sha256 =
  **`fe705a1599e6ce0c86f6a288bc361c9ffb3f6885dcfcc0baacca1921fe7a5a9e`**（与 F-Droid `index-v2.json` 逐字一致）。
- **为何命中**（源码 + dex + 运行日志三证）：`MainActivity.java:32-34` `setWebChromeClient(new MyWebChromeClient())` +
  `loadUrl("file:///android_asset/index.html")`；`MyWebChromeClient.java:17/43/77` 覆写 `onJsAlert/onJsConfirm/onJsPrompt`
  （弹 `android.app.AlertDialog`）；`assets/main.js:400` 撞车时 `if (confirm('Game over. Start again?')) location.reload()`。
  游戏自动开局（`Timer` 自动 tick，5.5 s 后出敌方车），**无需点击**；撞车即触发 JS `confirm()`。
- **未修/已修前后判据（宿主 vscreen，两臂，同 APK/同 profile/同 env，只差 ATL 前缀）**：
  - **real-baseline（prefix-base）**：**FAIL / `dialog-callbacks-missing`** —— App 启动（`org.asafonov.accelerace/.MainActivity`、
    onCreate/setContentView/onResume；`window_hit=1` 窗口 `Accelerrace`）；**0 条** AlertDialog/onJsConfirm 标记；
    截图 t=20/30/40/45 s **四帧逐字节相同**（md5 `31f55e0f4b8569c988604b8da84e6bc0`，画面冻结），画面停在 WebKitGTK
    自带**页内默认对话框** `JavaScript - android-asset:///assets/index.html` / `Game over. Start again?`（Cancel/OK）。
    即页面卡在 JS confirm，App 的 `onJsConfirm` 未被调用。
  - **real-fixed（prefix）**：**PASS / `webview-dialogs-ok`** —— 同 APK 启动；`AlertDialog$Builder` 构造 →
    `setTitle 'asafonov.org'` → `setMessage 'Game over. Start again?'` → `AlertDialog setMessage` → `setPositiveButton 'OK'` →
    `setNegativeButton 'Cancel'`；栈帧命中 `org.asafonov.accelerace.MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:44)`
    与 `android.webkit.WebView.internalScriptDialog(WebView.java:264)`；截图显示 WebKit 默认对话框**不再出现**
    （帧 20/30/40 s 同 md5 `dde388a14627d3c14e96de1b98912a2a`；45 s 已回桌面）。
  - **诚实边界（独立缺口，非本判据）**：App 的 `MyWebChromeClient` 在回调里接着调 `AlertDialog.Builder.setOnDismissListener`，
    ATL 的 `Builder` **没有**该方法 ⇒ `NoSuchMethodError` → `JNI DETECTED ERROR` → ART abort（`atl_rc=134`，
    `stage=4-framework/java_class`）。即：**JS 对话框回调本体已通**（未修=0 回调；已修=回调收到正确 message），
    但 Accelerrace 的对话框 UI 仍会撞上这个**另一个** ATL API 缺口。已如实记入 §6 与 MR 描述，不扩面修。
- **上机与否实数**：**未上机**（0 次设备运行）。本机平板现态在线（Linux，aarch64），ssh 现查**没有** ATL 前缀/运行时
  （`android-translation-layer`/`api-impl.jar`/`art_standalone` 全空，无 `vscreen`）；本机所有 ATL 前缀都是 **x86-64 ELF**，
  平板是 **aarch64** ⇒ 上机需先交叉构建 aarch64 的 ATL 前缀 + art_standalone（本轮无此产物；未写设备分区）。详见 §4。
- **机器可判**：`atl/webview/scripts/atl-webview-dialogs-real-apk.sh --self-test` **32/32**（fixed 坏值必红 9 + baseline 变异必红 5 +
  臂契约 6 + 单变量 4 + 环境阴性 rc=2 4 + 正例 3 + 幂等 1）；`--run` **rc=0**（两臂契约全符合）。
- **上游**：真实 APK 卡点已补进 `atl/webview/patches/atl-webview-dialogs-20261221/upstream/{README.md,MR-DESCRIPTION.md}`；
  r133 §5 要的「真实 APK 卡点 + 未修/已修前后判据」现有宿主 vscreen 证据（明确标注**未上机**）；**本轮仍未发**（外发门未过）。

## 1. 真实第三方 APK：选择与证据

**选型方法（可复跑）**：下载 F-Droid 官方索引 `https://f-droid.org/repo/index-v2.json`（78,990,098 B，2026-12-22），
筛最新版 APK **≤ 1.5 MB 的 499 个包**（≤1.0 MB 328 个 + 1.0–1.5 MB 171 个），逐个扫 `classes*.dex`：同时含
`Landroid/webkit/WebView;` 与 `onJsAlert|onJsConfirm|onJsPrompt|JsPromptResult` 任一字符串的命中 **10 个**
（清单见 `device/out/atl-webview-dialogs-real-apk-20261222/evidence/candidate-scan.txt`）。其中 5 个 Capacitor
（`WebViewAssetLoader`/`shouldInterceptRequest` 路径，ATL 走不通）、2 个 Cordova（ATL 的 `android-asset://` 改写被 Cordova
白名单拦下，见 §6）、1 个 Kotlin/AndroidX（同缺 `shouldInterceptRequest`）、2 个 asafonov 系 WebView 应用。
选中 **Accelerrace**：纯 `Activity` + `file:///android_asset` + 自写 `WebChromeClient` 三回调；同作者
`org.asafonov.monly`（同模板）对话框均由用户点击触发，非自动。

| 项 | 值（现查） |
|---|---|
| 名称 / 包名 | Accelerrace / **`org.asafonov.accelerace`** |
| 版本 | versionName `0.12`，versionCode `12`；minSdk `29`，targetSdk `35`（`aapt2 dump badging`） |
| 大小 / sha256 | 911,070 B / **`fe705a1599e6ce0c86f6a288bc361c9ffb3f6885dcfcc0baacca1921fe7a5a9e`**（与 F-Droid 索引一致） |
| APK 来源 URL | **`https://f-droid.org/repo/org.asafonov.accelerace_12.apk`**（curl -I 现查 `200 OK`） |
| 源码 / 许可 | **`https://github.com/asafonov/accelerace.apk`**（F-Droid `metadata/org.asafonov.accelerace.yml` 逐字；License MIT）；F-Droid 源码包 `org.asafonov.accelerace_12_src.tar.gz` sha256 `1a645ad470a53cc72a4d12f7fe22e8de75e263d0becc5b63adcc11d0c9ffec3e` |
| 命中证据 A（源码） | `MainActivity.java:32-34` `setWebViewClient(new MyWebViewClient()); setWebChromeClient(new MyWebChromeClient()); loadUrl("file:///android_asset/index.html")`；`MyWebChromeClient.java:17/43/77` 覆写 `onJsAlert/onJsConfirm/onJsPrompt`（`AlertDialog.Builder(...)`，标题 `asafonov.org`，`setMessage(...)`，`setPositiveButton("OK"…)`，`setNegativeButton("Cancel"…)`）；`assets/main.js:400` `if (confirm('Game over. Start again?')) { location.reload() }`（`EnemyView.isGameOver()` → `GAME_OVER` → `GameView.onGameOver()`） |
| 命中证据 B（dex） | `dexdump classes.dex`：`Class descriptor 'Lorg/asafonov/accelerace/MyWebChromeClient;'` 下方法名 `onJsAlert`/`onJsConfirm`/`onJsPrompt` 均命中 |
| 命中证据 C（运行日志） | §3 两臂原始日志（证据路径见 §5） |

## 2. 网络与下载（先测再走）

| 路径 | 读数 |
|---|---|
| 默认代理（`.curlrc` `proxy=http://127.0.0.1:7890`）→ f-droid | `curl -I https://f-droid.org/repo/index-v2.json` → 连接建立 + `200 OK`（耗时 ~4 s） |
| `--noproxy '*'` 直连 → f-droid | 超时（境外 443 直连为黑洞） |
| 直连 / 代理 → `api.github.com` | 直连 `200`；代理 `403`（诚实记录） |
| `aria2c --all-proxy=…`（大件） | `SSL/TLS handshake failure: The TLS connection was non-properly terminated` ⇒ 失败；改 `curl`（默认代理）下完 79 MB 索引（14 s）与 499 个筛查 APK（均小件） |

## 3. 前后判据（宿主 vscreen；同一次 `--run`）

命令（归并后工作区根 `~/y700-elden`；vscreen profile 先重启一次取新会话）：

```bash
cd /home/xuqianhui/y700-elden
vscreen stop lob-remake 2>/dev/null || true
export ATL_HOST_DISPLAY=:1
bash atl/webview/scripts/atl-webview-dialogs-real-apk.sh --self-test               # SELF-TEST PASS: 32/32 rc=0
timeout -k 20 360 bash atl/webview/scripts/atl-webview-dialogs-real-apk.sh --run  # rc=0；两臂契约全符合
```

`summary.tsv`（完整逐字）：

```
arm	verdict	reason	contract	apk	apk_sha256	env_spec	frames_state	window_hit	followup_gap
real-baseline	FAIL	dialog-callbacks-missing	ok	org.asafonov.accelerace_12.apk	fe705a1599e6ce0c86f6a288bc361c9ffb3f6885dcfcc0baacca1921fe7a5a9e	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1	frozen	1	none
real-fixed	PASS	webview-dialogs-ok	ok	org.asafonov.accelerace_12.apk	fe705a1599e6ce0c86f6a288bc361c9ffb3f6885dcfcc0baacca1921fe7a5a9e	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1	unfrozen	1	alertdialog-builder-missing-setOnDismissListener
```

| 臂 | 唯一差异 | ATL 前缀 | 沙箱回执 | 关键日志（`raw/atl.log`） | 页面/截图 | verdict |
|---|---|---|---|---|---|---|
| **real-baseline** | 未修前缀 `device/out/atl-webview-dialogs-20261221/prefix-base`（jar sha `6a29825b…`） | 未修 | `stage=5-window / attribution=ran_ok`、`atl_rc=124`、`window_hit=1`（`Accelerrace`） | App 启动行（`ActivityIntentInfo{… org.asafonov.accelerace/.MainActivity}`、`onCreate`、`setContentView`、`onResume`）；**0 条** AlertDialog 行；**0 条** `MyWebChromeClient.onJsConfirm` 栈帧 | 四帧 `shot-{020,030,040,045}s.png` 全同（md5 `31f55e0f4b8569c988604b8da84e6bc0`）；截图为 WebKitGTK 默认页内对话框 `JavaScript - android-asset:///assets/index.html` / `Game over. Start again?` / Cancel OK | **FAIL / dialog-callbacks-missing**（契约 ok） |
| **real-fixed** | 已修前缀 `device/out/atl-webview-dialogs-20261221/prefix`（jar sha `d8af8825…`） | 已修 | `stage=4-framework / attribution=java_class`、`atl_rc=134`（§6 独立缺口 abort）、`window_hit=1` | `making an AlertDialog$Builder as we speak, my word!`；`AlertDialog.Builder setTitle called with: 'asafonov.org'`；`AlertDialog.Builder setMessage called with: 'Game over. Start again?'`；`AlertDialog setMessage called with: 'Game over. Start again?'`；`AlertDialog.Builder setPositiveButton called with text: 'OK'`；`AlertDialog.Builder setNegativeButton called with text: 'Cancel'`；栈帧 `at org.asafonov.accelerace.MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:44)` 与 `at android.webkit.WebView.internalScriptDialog(WebView.java:264)` | 帧 20/30/40 s 同 md5 `dde388a14627d3c14e96de1b98912a2a`（无 WebKit 默认对话框），45 s 帧 `2bbc6dcbc9cc388a1b170d04344dce79`（窗口已消失） | **PASS / webview-dialogs-ok**（契约 ok） |

两臂 `env_spec` 逐字相同，profile 同为 `lob-remake`，同 APK（sha 逐字相同），**只差 ATL 前缀**（`prefix-vs-base.diff` 恰 3 个产物 differ）。

## 4. 上机与否：**未上机**（0 次设备运行）+ 阻塞点

只读现查（`device/scripts/device-ctl who`；`ssh root@192.168.7.1` 只读命令）：

- 平板**在线（Linux）**：`uname -m` = **`aarch64`**，`uname -r` = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；
  `ps` 只有 `phoc`（Phosh 合成器）等常规进程，**无** ATL 相关进程。
- **ATL 运行时全空**：`find /home /root /opt /usr/local /srv /data -maxdepth 4 \( -name android-translation-layer -o -name api-impl.jar -o -name art_standalone \)` → **空**；
  `which vscreen` → 空（只有 `/usr/local/bin/bwrap`）。
- **架构不匹配**：本机 ATL 前缀 `device/out/atl-webview-dialogs-20261221/prefix{,-base}/bin/android-translation-layer` 实测
  `ELF 64-bit LSB pie executable … x86-64`；`device/out/atl-*` 下能查到的 `android-translation-layer` 也全是 x86-64
  （`find … -maxdepth 6` 首 10 条全 x86-64），**没有 aarch64 构建**。
- **上机阻塞点**：(1) 设备无 ATL 前缀/运行时；(2) 现成前缀是 x86-64，平板 aarch64 ⇒ 需先交叉构建 aarch64 的
  `android_translation_layer` + `art_standalone`（本轮范围外、无既有产物）；(3) 上机执行只需 `device-ctl put` 传前缀+APK
  到 /tmp（不涉设备分区写），但需先有 (2) 的产物。**故本轮明确标注「未上机」，不伪造上机。**

## 5. 证据路径（`device/out/` 已被 `.gitignore` 排除，不入 git）

```
device/out/atl-webview-dialogs-real-apk-20261222/
├── apk/org.asafonov.accelerace_12.apk          # 911,070 B；sha256 fe705a15…
├── real-apks.sha256                            # APK 清单（fe705a15…）
├── real-apk-artifacts.sha256                   # 真实 APK + 两前缀 3 产物 sha
├── prefix-vs-base.diff                         # 恰 3 个产物 differ
├── summary.tsv                                 # 两臂汇总
├── evidence/
│   ├── candidate-scan.txt                      # 499 包筛查方法 + 10 命中
│   ├── real-baseline-webkit-default-dialog.png # 未修：WebKitGTK 页内默认对话框（Game over. Start again?）
│   ├── real-fixed-no-webkit-dialog.png         # 已修：无 WebKit 默认对话框（撞车冻结帧）
│   └── source/{MainActivity.java,MyWebChromeClient.java,MyWebViewClient.java,main.js,index.html}
├── run-real-baseline/
│   ├── verdict.txt / sandbox.out
│   ├── shots/shot-{020s,030s,040s,045s}.png    # 全同 md5 31f55e0f…
│   └── org.asafonov.accelerace_12/{raw/atl.log,stages.tsv,verdict.txt,bwrap-argv.txt}
└── run-real-fixed/
    ├── verdict.txt / sandbox.out
    ├── shots/shot-{020s,030s,040s,045s}.png    # 20/30/40 同 dde388a1…；45s 2bbc6dcb…
    └── org.asafonov.accelerace_12/{raw/atl.log,stages.tsv,verdict.txt,bwrap-argv.txt}
```

## 6. 限制 / 未证实项（诚实边界）

1. **未上机**（§4）：所有运行在宿主 vscreen `lob-remake`；不声称设备上验证。
2. **撞车是随机的**：`EnemyView` 随机横坐标，撞车时刻有随机性。本轮实测：fixed 撞车在拉起后约 12 s；baseline 在 t=20 s
   已冻结（四帧全同）。脚本 `-t 50`，若基线在超时前未撞车，`verdict_of` 给 `FAIL/stall-unconfirmed`（契约不符 ⇒ rc=1），
   **不会**把「没撞车」当成功判据；复跑 `--run` 重试即可。
3. **已修前缀的独立缺口**：`MyWebChromeClient` 回调里 `AlertDialog.Builder.setOnDismissListener(...)` 在 ATL 的
   `AlertDialog.Builder` 上不存在 ⇒ `NoSuchMethodError`（`MyWebChromeClient.java:63`；栈上同有 `MyWebChromeClient.onJsConfirm`
   与 `WebView.internalScriptDialog`）→ `JNI DETECTED ERROR` / `JNI CallVoidMethod` → ART abort（`atl_rc=134`）。
   结论应表述为：**本 MR 修的回调分派已生效**（onJsConfirm 收到正确 message，ATL 侧 AlertDialog.Builder 被调用），
   **但该真实 App 的对话框最终显示还被另一个 ATL API 缺口挡住**；本轮不扩面修 `setOnDismissListener`（属另一面，需另立项）。
4. **未验证 JS 返回值回传后的重载**：`onJsConfirm` 的 `result.confirm()` 只在用户点 OK 时触发，无头未点击；
   故「点 OK 后 `location.reload()`」未实测。回调参数/消息/按钮文案由日志逐字证明；返回值链路由上一轮探针 APK 的三臂证明
   （`PROBE js_result url=atlprobe://dialog?yes=true&no=false&prompt=ATL-R132-REPLY`）。
5. **只有 1 枚真实 APK**：`org.asafonov.accelerace`；未在设备跑；未找第二枚独立作者的 APK。
6. **候选阻挡原因（不属于本面）**：Cordova 7 的 `CordovaWebViewClient` 白名单会拦下 ATL 改写的 `android-asset:///assets/…`
   （实测 `io.github.lufte.lona`：`Blocked (possibly sub-frame) navigation to non-allowed URL`）；Capacitor / 部分现代 App 用
   `WebViewAssetLoader` 走 `WebViewClient.shouldInterceptRequest`，ATL r127 的 `WebViewClient` 无此回调；因此这些候选在到达
   JS 对话框前就停住，未采用。
7. **vscreen 状态**：诊断期有 1 次在旧 `lob-remake`（Xwayland 已 degraded）上得到 `window_hit=0`/无 `PROBE js_*` 的退化读数；
   `vscreen stop/start lob-remake` 取新会话后 `--run` 一次通过（§3）。旧退化读数已删，不混入证据。
8. **网络口径**：`aria2c` 走宿主代理 TLS 失败，实际下载用 `curl`；79 MB 索引为一次性筛查用，已删（证据保留 `candidate-scan.txt`）。
9. **`device/out/` 未跟踪**：`.gitignore` 含 `/device/out/*`；本轮产物 `device/out/atl-webview-dialogs-real-apk-20261222/`
   （约 174 MB，两臂 run 各 ~87 MB）为未跟踪；未改 `.gitignore`、未 `git add device/out/`。
10. **工作区归并（2026-12-22 10:04–10:07）**：原 `~/projects/armlinux-atl` 被并行任务吸收进 `~/y700-elden` 主题目录
    （`atl/` + `device/out/`，提交 `c3e33951d5`）；本轮脚本/报告已在归并后布局复跑/复验（`--self-test` 32/32、`--run` rc=0），
    证据路径一律按归并后布局书写。

## 7. 复现命令总表

```bash
cd /home/xuqianhui/y700-elden
export ATL_HOST_DISPLAY=:1

# 0) 环境：APK sha / 前缀（只读）
bash atl/webview/scripts/atl-webview-dialogs-real-apk.sh --check-apk            # sha=fe705a15…
# （APK 缺则从 https://f-droid.org/repo/org.asafonov.accelerace_12.apk 取，sha 校验见上）

# 1) 自检（离线）
bash atl/webview/scripts/atl-webview-dialogs-real-apk.sh --self-test            # SELF-TEST PASS: 32/32 rc=0

# 2) 两臂真跑（vscreen lob-remake；需要 grim 抓帧）
vscreen stop lob-remake 2>/dev/null || true
timeout -k 20 360 bash atl/webview/scripts/atl-webview-dialogs-real-apk.sh --run  # rc=0
# 只跑一臂：--arms real-fixed；换前缀：--base-prefix / --atl-prefix；换超时：-t 50
```

## 8. 上游备料更新（未外发）

`atl/webview/patches/atl-webview-dialogs-20261221/upstream/README.md` 已补「真实第三方 APK 卡点」小节（APK/URL/sha/命中证据/
前后读数/未上机+阻塞点/独立缺口）；`upstream/MR-DESCRIPTION.md` 已补真实 APK 前后判据段（保留探针读数与
`Assisted-by: pi coding agent (LLM)` 披露行）。**未 push、未建 MR/issue、未评论**；外发门仍由父会话/用户裁定。
