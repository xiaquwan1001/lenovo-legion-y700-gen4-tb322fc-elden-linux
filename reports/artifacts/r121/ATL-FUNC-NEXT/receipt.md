# r121 lane A（ATL-FUNC-NEXT）回执 — 2026-12-17

## 1. 结论

**PASS**。选中并补上 WebView `WebChromeClient` 回调缺口（`onConsoleMessage` / `onProgressChanged` / `onReceivedTitle` +
`android.webkit.ConsoleMessage` 类）：单变量 A/B + 阴性对照机判
`chrome-baseline` **FAIL/chrome-client-noop** ↔ `chrome-fixed` **PASS/webchrome-client-ok** ↔ `chrome-blank` **FAIL/negative-control-blank**（`--run` rc=0）；
新脚本 `--self-test` **44/44**（含 12 条坏值必红；变异脚本 43/44 rc=1）；既有脚本自检不回归
（bridge 37/37、js 36/36、clipboard 31/31、sandbox 17/0 裸跑与新前缀各一）；r116 JS 桥与 r110 JS 求值判据在新前缀复跑仍 PASS。
零设备动作、零外发、未 commit/push、未碰 `:0`。

## 2. 产物路径

- 判据脚本：`scripts/atl-webchrome-client.sh`
- 补丁 + 探针：`patches-userland/atl-webchrome-client-r121-20261217/0001-webchrome-client-callbacks.patch`（5 文件 +188/−1）、
  `patches-userland/atl-webchrome-client-r121-20261217/probe/{AndroidManifest.xml,README.md,java/com/example/atlchromeprobe/ChromeProbeActivity.java}`
- 造件：`out/atl-webchrome-client-r121-20261217/`（2.3G；`prefix/`、`base-prefix/` 对照前缀、`src/`、两枚 APK、`run-chrome-{baseline,fixed,blank}/`、
  `run-chrome-fixed-fail-20261217T034340Z/` 首轮失败证据、`reg-webview-{bridge,js}/`、`mutation/`、`summary.tsv`、`prefix-artifacts.sha256`、
  `prefix-vs-base.diff`、`prefix-vs-r116-prefix.diff`、`probe-apks.sha256`、`build-prefix.log`）
- 报告：`reports/atl-func-r121-20261217.md`
- 证据：`reports/artifacts/atl-r121-func-20261217/`（`chrome-{summary.tsv,*}`、`dex-and-symbols.log`、`old-exe-handle-cache-crash.log`、
  各 `selftest-*.log`、`out-status-check.log`）
- 账本：`versions/out-artifacts.tsv` 追加 `out/atl-webchrome-client-r121-20261217` 一行（`out-status.py --check` rc=0）

## 3. 关键数字

- 三臂：`chrome-baseline` FAIL/chrome-client-noop · `chrome-fixed` PASS/webchrome-client-ok · `chrome-blank` FAIL/negative-control-blank；`--run` rc=0
- 单变量：`prefix` vs `base-prefix` diff = **2 个文件**（`api-impl.jar` `30e06d01→c7809da7`、`libtranslation_layer_main.so` `b164bb18→53670983`；
  可执行件两侧同 sha `0e587322`）；CHROME probe APK sha `57267908`（baseline/fixed 同一枚）、blank APK `e1d0ea23`
- dex 类集合 2189→2191，差集仅 `Landroid/webkit/ConsoleMessage;` 与 `Landroid/webkit/ConsoleMessage$MessageLevel;`（removed 0）
- fixed 臂 PROBE：`chrome_progress value=10` / `100`、`chrome_console msg=ATL-R121-CONSOLE level=LOG`、`msg=ATL-R121-ERROR level=ERROR`、
  `chrome_title value=ATL-R121-TITLE`；baseline 臂零 chrome 标记；三臂 `stage=5-window/ran_ok/window_hit=1`、`host_display_stripped=yes`
- 自检：new 44/44（变异 43/44 rc=1）· bridge 37/37 · js 36/36 · clipboard 31/31 · sandbox 17/0（裸跑 + 新前缀）
- 回归：r116 bridge-fixed PASS/js-bridge-ok · r110 js-fixed PASS/js-eval-ok；`ps -eo comm | grep -cx android-translation-layer` = 0
- 首轮坑（照实记）：旧可执行件 `handle_cache` 0x770(1904B) vs 新 .so 0x798(1944B) ⇒ `internalReceivedTitle` 压 `stderr` ⇒
  `JNI DETECTED ERROR … invalid jmethodID`（`atl_rc=134`）；`--build-prefix` 现同批装可执行件并造对照前缀

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
bash scripts/atl-webchrome-client.sh --self-test                                              # PASS=44 FAIL=0
slots run y700-elden:ATL-webchrome-r121 --jobs 8 -- bash scripts/atl-webchrome-client.sh --build-prefix
timeout -k 15 600 bash scripts/atl-webchrome-client.sh --build --run -t 40                    # 三臂：FAIL/chrome-client-noop ↔ PASS/webchrome-client-ok ↔ FAIL/neg
ATL_PREFIX=$PWD/out/atl-webchrome-client-r121-20261217/prefix timeout -k 10 180 bash scripts/atl-sandbox.sh --self-test
```
