# ATL 功能面拓展 + 上游化跟进 · 第 127 轮 lane B（ATL-FEATURE-UPSTREAM，2026-12-17）

> 写面：`patches-userland/atl-webview-state-r127-20261217/**`（补丁 + 探针 + README）、`scripts/atl-webview-state.sh`（新）、
> `out/atl-webview-state-r127-20261217/**`、`out/gitlab-r127-atl/**`、`out/atl-upstream-r127-20261217/**`、
> `reports/artifacts/r127/ATL-FEATURE-UPSTREAM/**`、本文件。
> **零设备动作、零外发、未 `git commit`/push、未改 TASKS/INDEX/PITFALLS/versions/AGENTS.md**；窗口只在 `vscreen` profile `lob-remake`
> （三臂 `sandbox.out` 均 `profile=lob-remake host_display_stripped=yes (WAYLAND_DISPLAY 断言为空, DISPLAY!=:0) GDK_BACKEND=x11`）；外部命令均套 `timeout -k`。
> 基线只读：`out/atl-webchrome-client-r121-20261217/{prefix,src/android_translation_layer}`（本轮 `prefix-vs-base.diff` 由它对比得来，未改）。
> 网络命令走代理 `http://127.0.0.1:7890`；token 只由 `glab` 自身读取，**未打印/未落盘**。

## 0. 结论（一句话）

**功能面**：选中缺口 = WebView 状态访问器（`getUrl` / `getOriginalUrl` / `getTitle` / `getProgress` —— r121 树里四个方法**都不存在**），
纯 Java 补丁（1 文件 +26 行）落地后**单变量 A/B + 阴性对照**机判：
**`state-baseline` FAIL/`state-getters-missing`（8 条 `NoSuchMethodError`，`4-framework/java_class`）↔ `state-fixed` PASS/`webview-state-ok`
（`url=about:blank original_url=about:blank title=ATL-R127-TITLE progress=100`，`5-window/ran_ok`）↔ `state-blank` FAIL/`negative-control-blank`**；
同 APK（sha `58cd8bbe…`）、同 profile、同夹具 env、**只差 ATL 前缀的 `api-impl.jar` 一个文件**；
`scripts/atl-webview-state.sh --self-test` **43/43**（含坏值必红）；既有 `atl-webview-bridge` 37/37、`atl-webview-js` 36/36、
`atl-clipboard` 31/31、`atl-webchrome-client` 44/44、`atl-sandbox` 17/0（裸跑 + 新前缀）不回归；残留进程 0。
**上游化**：`!368/!369/!370/!373/!374/!375/!376` 与 `#129/#130` **均无维护者新评论**（`!368`/`!369` 状态 `need_rebase`，其余 mergeable）；
**本轮零外发**；新发现 = 第三方 `!359`（WebView JS 接口/console）与 r110/r116/r121 面重叠（按 #802 **不新开**）；
下一件新 MR 候选 = 剪贴板读路径（已逐条查重 + 核实上游 master 仍是桩），草案落 `out/atl-upstream-r127-20261217/unsent-clipboard-read-path.md`，**未发**（wall 预算）。

## 1. 上游化现查（只读，2026-12-17 19:1x CST）

拉取：`out/gitlab-r127-atl/fetch_r127.py`（`glab api`，`state=all` 全量 + in-flight 逐件 + notes/pipelines），log = `reports/artifacts/r127/ATL-FEATURE-UPSTREAM/01-upstream-fetch.log`。
上游 `master` 头 = `2db81583224fa23503ef38ada9dcc25340a5652a`（2026-12-12），**与 r116 投 MR 时相同**。

| 件 | 时间（UTC 最后更新） | 状态 | 结论 | URL |
|---|---|---|---|---|
| `!368` `libandroid: add AKeyEvent_getAction and AInputEvent_getDeviceId` | 2026-12-08T01:05Z | opened / **need_rebase** / sha `403c0cfb` / notes 2 | 无新维护者评论（最后维护者 note = Mis012 2026-12-07，我们 2026-12-08 已回 `4421398970`）；`need_rebase` 属新状态但无评论 ⇒ 本轮不动 | https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/368 |
| `!369` `libandroid: refuse a Vulkan surface without native handles` | 2026-12-06T11:19Z | opened / **need_rebase** / sha `0763f77b` / notes 0 | 无新评论 | https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/369 |
| `!373` `media: honour the (offset, size) payload of queueInputBuffer` | 2026-12-14T14:36Z | opened / mergeable / sha `53bfa02c` / pipeline `3196584350` success / notes 1（系统） | 无维护者新评论 | https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/373 |
| `!374` `api-impl: add ViewGroup.setTransitionGroup and WindowInsets.inset stub` | 2026-12-15T02:04Z | opened / mergeable / sha `a8d32560` / pipeline `3199700360` success / notes 0 | 无评论 | https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/374 |
| `!375` `libandroid: fail cleanly when no OpenXR runtime is present` | 2026-12-15T08:07Z | opened / mergeable / sha `10ac6a43` / pipeline `3200681163` success / notes 0 | 无评论 | https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375 |
| `!376` `FragmentTransaction: defer onActivityCreated to Activity.onPostCreate` | 2026-12-16T10:03Z | opened / mergeable / sha `79b5042c` / pipeline `3206763392` success / notes 0 | 无评论 | https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/376 |
| `#129` OpenXR `xr_lazy_call()` NULL 跳转 | 2026-12-13T15:22Z | opened / notes 1（系统，`!375` 引用） | 无评论 | https://gitlab.com/android_translation_layer/android_translation_layer/-/issues/129 |
| `#130` compose stubs | 2026-12-13T15:23Z | opened / notes 1（系统，`!374` 引用） | 无评论；`#128`（NewPipe Flatpak）2026-12-12 **closed** | https://gitlab.com/android_translation_layer/android_translation_layer/-/issues/130 |
| **`!359`** `WebView: JavaScript interfaces, evaluateJavascript and console logging`（`yourilima`） | 2026-12-14T09:04Z | opened | **新发现**：与 r110（evaluateJavascript）/r116（JS 桥）/r121（console）**面重叠** ⇒ 按 PITFALLS #802 **不新开**；其合并后我们三件优先转「退役/回帖」 | https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/359 |
| `bionic_translation` opened MR 5 / issues 8 | — | `!28` `!27` `!25` `!21` `!10`；`#8 #7 #6 #5 #2` | 与台账 #4（pthread mutex 早拒）撞车状态不变，无新件 | https://gitlab.com/android_translation_layer/bionic_translation/-/merge_requests/28 |

**查重分母（`state=all` 全量落盘后本地 grep）**：ATL issues **130** / MRs **376**；bionic issues 8 / MRs 30。
关键词命中：`clipboard` = 1（`!220` merged 2026-02-09，Toasts/sharing API）· `WebChromeClient`/`ConsoleMessage`/`javascript interface`/`loadUrl` = 各 1（均 `!359`）·
`setTransitionGroup` = 2（`#130`+`!374`）· `queueInputBuffer` = 1（`!373`）· `xr_lazy_call` = 3（含 closed `#55`）。

**外发判词 = 本轮零外发**：
① 在飞 6 MR + 2 issue 均无维护者新回复 ⇒ 无「回应/改版」动作；
② 新件候选（剪贴板读路径）核过三前提（无 `CONTRIBUTING*`、CI lint = `clang-format -Werror --dry-run`、`state=all` 查重 `clipboard` 仅 `!220`、
上游 master `ClipboardManager.java` 仍全桩：`out/gitlab-r127-atl/master-ClipboardManager.java`），但**未发** —— 本轮 wall 预算用于功能面构建+三臂，
没有余量做「rebase 到 master `2db81583` → clang-format → push fork → MR → pipeline 轮询」；草案与四步下一轮动作落
`out/atl-upstream-r127-20261217/unsent-clipboard-read-path.md`（**无 SENT.md**，因为没发）。

## 2. 功能面缺口选择（候选对比 + 现查读数）

| 候选 | 现查读数 | 判 | 理由 |
|---|---|---|---|
| WebView `loadUrl` 网络夹具面 | 源码 `loadUrl` 已走 `webkit_web_view_load_uri`；缺的是 `--net` 断网下本地 HTTP 服务夹具（r110 §6.1 / r116 §1 同判） | 排除 | 属夹具面，无 framework 补丁可落（本任务要求补丁落 `patches-userland/atl-*`） |
| 剪贴板写半边（内容 URI / 非文本 MIME / 变更监听） | r109 §6.3 + r121 §1：判据要摸宿主剪贴板（PITFALLS #938 禁 `wl-copy` 裸写） | 排除 | 阴性对照无法不碰用户会话构造 |
| 新语料 APK | `out/atl-coverage-r51-20261208/matrix-r51.tsv` 16 枚；余下 4 枚 = 既定裁决/墙（unity = 决策③；oculus×2 = 无真 OpenXR runtime；#128 closed 面） | 排除 | 无新可判缺口 |
| PiliNara api-impl 缺类链 | r121 §1：墙前移到 `Bitmap.copyPixelsFromBuffer` / `Path.conicTo`，链不闭合（无 5-window/PASS 里程碑） | 排除 | 无法构造阴性对照 |
| **WebView 状态访问器 `getUrl/getOriginalUrl/getTitle/getProgress`** | r121 树 `WebView.java` **四个方法均无**（`dexdump` 方法名计数 10 → 14，差集 = 这 4 个）；r121 §6.1 明列「`getUrl`」为未做项；三个值源信号**已存在**（`internalLoadChanged` 的 url、`notify::title`、`notify::estimated-load-progress`） | **选中** | 真缺口（App 调用即 `NoSuchMethodError`——本轮基线臂实测 8 条）；纯 Java、通用、无平台特例；判据严格单变量（同 APK，只差 jar 一个文件）且**只差 1 个产物**（比 r121 的 2 产物更干净） |

**选它的另一个硬理由**：`!359` 在飞占着 WebView JS/console 面（撞车），而状态访问器不在 `!359` 标题/描述面内 ⇒ 是 WebView 面里**不撞车**的下一口。

## 3. 定因与实现（补丁 `patches-userland/atl-webview-state-r127-20261217/0001-webview-state-getters.patch`）

改前（r121 树 = pin `b87f0455` + r110 + r116 + r121）：`WebView.java` 无 `getUrl()` / `getOriginalUrl()` / `getTitle()` / `getProgress()`；
`internalReceivedTitle` / `internalProgressChanged` 只在有 `WebChromeClient` 时转发（无 client 时值直接丢）。

改后（1 文件 `src/api-impl/android/webkit/WebView.java`，+26 行）：
1. 字段 `url` / `originalUrl` / `title` / `progress`；
2. `internalLoadChanged(loadState, url)` 落 `url`（`originalUrl` 首次加载时定）、`internalReceivedTitle` 落 `title`（**先落值再判 client**）、`internalProgressChanged` 落 `progress`；
3. 四个公开访问器 `getUrl()` / `getOriginalUrl()` / `getTitle()` / `getProgress()`（与 android.jar API 35 同签名）。
   **无**新增 `@Export` / native 符号 ⇒ 不触碰 r121 §3.3 的 `handle_cache` BSS 布局坑，只需换 jar 一个产物。

探针：`patches-userland/atl-webview-state-r127-20261217/probe/`（`StateProbeActivity` + `AndroidManifest.xml`）——
`loadDataWithBaseURL("about:blank", HTML(title=ATL-R127-TITLE), …)`，在 `onPageFinished` 及 **2 s 后延迟读**各打印四个访问器；
访问器缺失时**逐项** catch `Throwable` 打 `state_<name> error=<类名>`（不吞）。
（实测证明延迟读必要：`onPageFinished` 瞬间 `state_title=null`，2 s 后 `state_title=ATL-R127-TITLE` —— 判据取**最后一条**，见 `02-probe-fixed.log`。）

## 4. 单变量 A/B 读数（三臂，同一次 `--run`）

```
slots run y700-elden:ATL-state-r127 --jobs 8 -- bash scripts/atl-webview-state.sh --build-prefix   # rc=0，8.9 s，144/144
bash scripts/atl-webview-state.sh --build                                                          # 两枚探针 APK
timeout -k 20 400 bash scripts/atl-webview-state.sh --run -t 40                                    # rc=0
```

| 臂 | 唯一差异 | APK（sha256 前 8） | ATL 前缀 | verdict / reason | contract | stage / attribution | PROBE 读回 |
|---|---|---|---|---|---|---|---|
| **state-baseline** | 前缀 = r121 前缀（只读，未修 jar `c7809da7…`） | `atl-state-probe.apk`（`58cd8bbe`） | r121 前缀 | **FAIL / state-getters-missing** | ok | `4-framework / java_class`（`java=8`） | 4 访问器 × 2 次读 = **8 条 `state_* error=java.lang.NoSuchMethodError`** |
| **state-fixed** | 前缀 = `out/atl-webview-state-r127-20261217/prefix`（已修 jar `4a2751b5…`） | **同一枚** `atl-state-probe.apk`（`58cd8bbe`） | 已修前缀 | **PASS / webview-state-ok** | ok | `5-window / ran_ok`（`java=0`） | `state_url value=about:blank` · `state_original_url value=about:blank` · `state_title value=ATL-R127-TITLE` · `state_progress value=100` |
| **state-blank**（阴性对照） | APK `DO_STATE=false`，同已修前缀 | `atl-state-blank.apk`（`200e011d`） | 已修前缀 | **FAIL / negative-control-blank** | ok | `5-window / ran_ok` | 只有 `state_skipped (negative control)`，**零 state 标记** |

- 摘要：`out/atl-webview-state-r127-20261217/summary.tsv`（副本 `reports/artifacts/r127/ATL-FEATURE-UPSTREAM/02-state-summary.tsv`）；
  原始日志：`out/atl-webview-state-r127-20261217/run-state-{baseline,fixed,blank}/atl-state-probe/raw/atl.log` + `verdict.txt` + `sandbox.out`；
  PROBE 摘录 `reports/artifacts/r127/ATL-FEATURE-UPSTREAM/02-probe-{baseline,fixed,blank}.log`。
- **单变量证明**：`LC_ALL=C diff -rq --no-dereference BASE_PREFIX PREFIX` → **只 1 个文件 differ**，就是 `api-impl.jar`
  （`c7809da7429ec93ec9e0b9a8eecee2800b8541eb7f21352b4184b33b37eab628` → `4a2751b51e999d6eaaca8ff090d7756d30360307dc9b782400ec132b6e74edcd`）；
  见 `out/atl-webview-state-r127-20261217/prefix-vs-base.diff`（副本 `02-prefix-vs-base.diff`）。
- **字节码证据**：`dexdump -d` 全 jar 方法名计数 `getUrl|getOriginalUrl|getTitle|getProgress` = **10 → 14（+4）**，
  已修侧逐名 getOriginalUrl 1 / getProgress 3 / getTitle 7 / getUrl 3（`reports/artifacts/r127/ATL-FEATURE-UPSTREAM/08-dex-and-prefix-evidence.log`）。
- 三臂 `atl_rc=124 inner_rc=124 window_hit=1`（夹具到点收尸），`env_spec` 逐字相同（`WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1`）。

## 5. 自检（有牙：坏值必红）与回归

`scripts/atl-webview-state.sh --self-test` → **`SELF-TEST PASS: 43/43 对照符合契约（含判红阴性对照）`**
（日志 `reports/artifacts/r127/ATL-FEATURE-UPSTREAM/03-selftest-webview-state.log`）：
正例 3 + ART NUL 前缀行 1 + **坏值必红 14 条**（url 错值 / 缺 url / original_url 错值 / 缺 original_url / title 错值 / 缺 title /
progress=50 / progress=120 越界 / progress=NaN 非数 / 缺 progress / 出现 error 行 / 空日志 / 无 page_finished）+
baseline 竟有 state 值 1 + baseline 无 page 1 + baseline 无 state 行 1 + blank 竟有值 1 + blank 竟有错 1 + blank 空日志 1 +
臂契约 8 + 单变量结构 7 + 环境阴性 4（APK sha 不符 / 缺 APK / 未知臂 / 前缀缺件 ⇒ rc=2，绝不混成判 FAIL）+ 幂等 1。

| 回归脚本 | 读数 | 日志 |
|---|---|---|
| `atl-webview-bridge.sh --self-test` | PASS=37/37 rc=0 | `07-selftest-webview-bridge.log` |
| `atl-webview-js.sh --self-test` | PASS=36/36 rc=0 | `07-selftest-webview-js.log` |
| `atl-clipboard.sh --self-test` | PASS=31/31 rc=0 | `07-selftest-clipboard.log` |
| `atl-webchrome-client.sh --self-test` | PASS=44/44 rc=0 | `07-selftest-webchrome.log` |
| `atl-sandbox.sh --self-test`（裸跑） | PASS=17 FAIL=0 rc=0 | `07-selftest-sandbox-bare.log` |
| `ATL_PREFIX=<新前缀> atl-sandbox.sh --self-test` | PASS=17 FAIL=0 rc=0 | `07-selftest-sandbox-newprefix.log` |

残留进程：`ps -eo comm | grep -cx android-translation-layer` = **0**。脚本 `git diff --stat scripts/` 只新增 `scripts/atl-webview-state.sh`（未改任何既有 `atl-*.sh`）。

## 6. 限制 / 未决 / 待裁

1. **限制（语义边界）**：`getOriginalUrl()` 取「首次 `load-changed` 的 url」（ATL 的 native 侧只透传一个 url，无重定向链信息），
   多跳重定向后它与 `getUrl()` 可能相同；`getProgress()` 是 `estimated-load-progress`（估算值，非字节级）；`getUrl()` 初值为 `null`
   （Android 上未加载时也返回 `null`，同形）。
2. **探针时序要点（供复核/后续轮）**：`onPageFinished` 当刻 `getTitle()` 仍 `null`（`notify::title` 晚到），判据必须取**最后一条**读值
   （本轮探针 2 s 后再读一次）；若后续有人把判据改成只取第一条会出假阴性。
3. **上游化未决（待裁）**：本轮零外发。下一轮新 MR 候选 = **剪贴板读路径**（草案已落 `out/atl-upstream-r127-20261217/unsent-clipboard-read-path.md`，
   需父会话确认后按 T109 常设授权发，≤1 条/仓/轮）；`!368`/`!369` 的 `need_rebase` 是否需要 rebase 推一次（无维护者评论，本轮判「不动」）请父会话裁定；
   `!359` 与 r110/r116/r121 重叠 ⇒ r110/r116/r121 三件上游化**暂停**等 `!359` 落定（若其合并，我们的补丁按「已上游化」退役/只留 console 差异）。
4. **未做**：r106 WebView 双档 / r121 chrome 三臂未在新前缀上复跑（只做了 4 个既有一致性自检 + sandbox 自检；新前缀只多 4 个 Java 方法，未触及 native/渲染面）；
   16 枚全语料重基线未跑；`patches-userland/atl-clipboard-20261215` 未 rebase 到 master `2db81583`；`atl-webview-state.sh --build-prefix`
   的 `build-vs-prefix.sha256` 显示构建出的 `.so`/可执行件与 r121 现役件 sha 不同（构建路径/build-id 差异），本补丁不依赖它们（只装 jar）。
5. **新建脚本自检顺序**：43/43 是在 `--build-prefix` 之前跑过（不依赖产物）；`--build-prefix` 后重跑仍 43/43（同一份日志覆盖写）。

## 7. 复现命令

```bash
cd /home/xuqianhui/y700-elden
bash scripts/atl-webview-state.sh --self-test                                                        # 43/43
slots run y700-elden:ATL-state-r127 --jobs 8 -- bash scripts/atl-webview-state.sh --build-prefix     # rc=0，只装 api-impl.jar
bash scripts/atl-webview-state.sh --build                                                            # 两枚探针 APK
timeout -k 20 400 bash scripts/atl-webview-state.sh --run -t 40                                      # 三臂 rc=0
ATL_PREFIX=$PWD/out/atl-webview-state-r127-20261217/prefix timeout -k 10 180 bash scripts/atl-sandbox.sh --self-test   # 17/0
```

回退：`rm -rf out/atl-webview-state-r127-20261217 scripts/atl-webview-state.sh patches-userland/atl-webview-state-r127-20261217 out/atl-upstream-r127-20261217 out/gitlab-r127-atl` 即净（`out/atl-webchrome-client-r121-20261217` 只读未改）。
