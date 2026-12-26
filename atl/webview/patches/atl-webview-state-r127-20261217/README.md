# atl-webview-state-r127-20261217 — ATL WebView 状态访问器（getUrl/getOriginalUrl/getTitle/getProgress，第 127 轮 lane B）

> 补丁对象：`out/atl-webchrome-client-r121-20261217/src/android_translation_layer`（pin `b87f0455fda749b8138eba52dee45e0105861656` + r110 + r116 + r121 补丁，只读基线）。
> **未外发**（本轮只读现查上游，零外发）。

## 内容

| 文件 | 内容 |
|---|---|
| `0001-webview-state-getters.patch` | 1 文件（`src/api-impl/android/webkit/WebView.java`），+26 行，`git apply --check` 对 r121 树 rc=0 |
| `probe/AndroidManifest.xml`、`probe/java/com/example/atlstateprobe/StateProbeActivity.java` | 判据探针（`ProbeData.DO_STATE` 两个变体：probe / blank） |

## 补了什么（一处缺口：矩阵行 9 WebView 的 App 可读状态面）

ATL 的 `android.webkit.WebView` 原本**没有** `getUrl()` / `getOriginalUrl()` / `getTitle()` / `getProgress()` 四个访问器
（r121 树 `WebView.java` 里 grep 不到这四个方法；`dexdump` 全 jar 的方法名计数 10 → 14，差集正是这 4 个）。
App 调用即 `NoSuchMethodError`（本轮基线臂实测 8 条 = 4 访问器 × 2 次读取）。

1. 四个字段 `url` / `originalUrl` / `title` / `progress`（放在 `WebView` 类上，纯 Java 状态）。
2. 既有三个 native 信号回调里落值：`internalLoadChanged(loadState, url)` → `url`（`originalUrl` 首次加载时定）、
   `internalReceivedTitle(title)` → `title`（**先落值再判 client**，无 `WebChromeClient` 时 `getTitle()` 也有值）、
   `internalProgressChanged(progress)` → `progress`。
3. 四个公开访问器：`getUrl()` / `getOriginalUrl()` / `getTitle()` / `getProgress()`（与 android.jar API 35 同签名）。

**没有**新增 `@Export`、没有新 native 符号 ⇒ 纯 Java 改动，只需替换 `api-impl.jar` 一个产物
（`build-vs-prefix.sha256` 记了构建出的 `.so` / 可执行件与本前缀现役件的 sha，二者不同是构建路径/build-id 所致，
本补丁不依赖它们；`prefix-vs-base.diff` = 只 1 个文件 `api-impl.jar` 不同）。

## 形态 / 上游判词

- 通用 API 面补齐（无平台特例、无产品分支），字面值全部来自 WebKit 已有信号 ⇒ **该提**（另轮按 T109 走）。
- 与在飞第三方 MR **!359**（`yourilima`，2026-12-14，`WebView: JavaScript interfaces, evaluateJavascript and console logging`）
  面相邻但**不重叠**：!359 覆盖 JS 接口/evaluateJavascript/console 日志，本件是 `getUrl/getOriginalUrl/getTitle/getProgress` 状态访问器。
  但两者都动 `WebView.java` ⇒ 提交前需按 T109 查重再定（`!359` 合并后 rebase）。
- 未改 `scripts/atl-sandbox.sh`、未改其它前缀/系统件、未改 r121 只读基线。

## 回退

删 `out/atl-webview-state-r127-20261217/`、`scripts/atl-webview-state.sh`、本目录即净；r121 基线前缀/树全程只读未改。

## 重放

```bash
cd "$(git rev-parse --show-toplevel)"   # 在 armlinux-atl 仓根执行
bash scripts/atl-webview-state.sh --self-test                                                        # 43/43 含 NEG
slots run <slot>:ATL-state-r127 --jobs 8 -- bash scripts/atl-webview-state.sh --build-prefix     # 只装 api-impl.jar；<slot> = 宿主 build-slot 名
bash scripts/atl-webview-state.sh --build                                                            # 两枚探针 APK
timeout -k 20 400 bash scripts/atl-webview-state.sh --run -t 40                                      # 三臂 → rc=0
```
