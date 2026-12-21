# R116 · lane A · ATL-FUNC-NEXT 回执（2026-12-16）

## 1. 结论

**PASS（主机侧，零设备动作、零外发、未 commit/push）**。

选中缺口 = **WebView JavaScript 桥（`WebView.addJavascriptInterface` / `removeJavascriptInterface` / `android.webkit.JavascriptInterface`）**
—— r110 §6.1 明列的头号余项、16 枚语料与既有判据（音频/输入/剪贴板读/MediaCodec/WebView 双档/WebView JS/multitouch）
及既定裁决（OpenXR runtime、Unity Vulkan WSI、多进程、32 位）之外唯一「App 真会调、源码现查是 HACK/空函数/缺类」的
framework 缺口（排除表逐条读数见 `reports/atl-func-r116-20261216.md` §1）。

单变量 A/B + 阴性对照三臂全符（同 APK、同 profile `lob-remake`、同夹具 env，**只差 ATL 前缀**）：
`bridge-baseline` **FAIL/bridge-unavailable**（`typeof="undefined"`，零桥调用）↔
`bridge-fixed` **PASS/js-bridge-ok**（`echo=ATL-R116-BRIDGE`、`add=40+2`、`typeof="object"`、无 `notExposed`）↔
`bridge-blank` **FAIL/negative-control-blank**；`contract` 三臂全 `ok`。
自检：新脚本 **37/37**（含 NEG 坏值必红；变异脚本 **35/37 FAIL** 证明有牙）；既有 `atl-webview-js.sh` **36/36**、
`atl-clipboard.sh` **31/31**、`atl-sandbox.sh` **17/0**（裸跑 + 新前缀）不回归；r110 JS 求值判据在新前缀上复跑 **PASS/js-eval-ok**；
零残留进程；`out-status --check` rc=0。

## 2. 产物路径

- 报告：`reports/atl-func-r116-20261216.md`
- 补丁 + 探针：`patches-userland/atl-webview-bridge-r116-20261216/`
  - `0001-webview-javascript-bridge.patch`（4 文件 +350/−1；新增 `android/webkit/JavascriptInterface.java`）
  - `probe/README.md`、`probe/AndroidManifest.xml`、`probe/java/com/example/atlbridgeprobe/BridgeProbeActivity.java`
- 判据脚本：`scripts/atl-webview-bridge.sh`（`--build-prefix/--build/--run/--all/--self-test`）
- 造件：`out/atl-webview-bridge-r116-20261216/`
  - `prefix/`（已修前缀）、`src/android_translation_layer/`（=基线树 + 本补丁）、`pc/`
  - `atl-bridge-probe.apk`、`atl-bridge-blank.apk`、`probe-apks.sha256`、`prefix-artifacts.sha256`
  - `prefix-vs-base.diff`（只差 2 个产物）、`summary.tsv`、`build-prefix.log`（144/144）
  - `run-bridge-{baseline,fixed,blank}/`（各 `verdict.txt` + `*/raw/atl.log` + `stages.tsv`）
  - `reg-webview-js/`（r110 JS 判据回归）、`dex-cmp/`、`mutation/`
- 证据副本：`reports/artifacts/atl-r116-func-20261216/`
  - `bridge-summary.tsv`、`bridge-{baseline,fixed,blank}-verdict.txt`、`bridge-{baseline,fixed,blank}-probe.log`、`bridge-{baseline,fixed,blank}-atl.log`
  - `prefix-vs-base.diff`、`prefix-artifacts.sha256`、`prefix-artifacts-and-symbols.log`、`dex-cmp.log`、`probe-apks.sha256`
  - `selftest-webview-bridge.log`、`selftest-webview-js.log`、`selftest-clipboard.log`、`selftest-sandbox-{bare,newprefix}.log`、`selftest-mutation.log`
  - `reg-webview-js.out`、`run1.out`、`build-prefix.out`、`out-status-check.log`
- 账本：`versions/out-artifacts.tsv` **仅追加 1 行**（`out/atl-webview-bridge-r116-20261216`，>200MB 例外），`git diff --stat` = 1 insertion

## 3. 关键数字

| 读数 | 值 |
|---|---|
| 三臂 verdict | `bridge-baseline` FAIL/bridge-unavailable · `bridge-fixed` PASS/js-bridge-ok · `bridge-blank` FAIL/negative-control-blank（contract 全 ok） |
| PROBE（fixed） | `bridge_typeof value="object"`、`bridge_called method=echo arg=ATL-R116-BRIDGE`、`bridge_called method=add arg=40+2`、无 `notExposed` |
| PROBE（baseline） | `bridge_typeof value="undefined"`，零 `bridge_called`；同 APK sha `8bb61c43…` |
| PROBE（blank） | `bridge_skipped (negative control)`，零 bridge 标记；APK sha `4ee5790e…` |
| 单变量（前缀 diff） | 基线 r110 前缀 vs 新前缀：**只 2 个文件不同**（`api-impl.jar` `9de90ed3…`→`30e06d01…`；`libtranslation_layer_main.so` `62439010…`→`b164bb18…`） |
| dex 差异 | 类集合 1698 → 1699（**+1 只** `Landroid/webkit/JavascriptInterface;`）；字符串 `atlbridge` 0→1、`internalJsMessage` 0→1、`native_addJavascriptInterface` 0→1 |
| nm -D | 新 .so 多 1 个 `Java_android_webkit_WebView_native_1addJavascriptInterface`（`0x851f3`） |
| 三臂共性 | `stage=5-window / ran_ok`、`window_hit=1`、`atl_rc=124`、`host_display_stripped=yes … DISPLAY!=:0` |
| 自检（新） | `atl-webview-bridge.sh --self-test` **37/37**；变异（`echo` 判据改 `if false`）**35/37 FAIL** |
| 自检（不回归） | `atl-webview-js.sh` **36/36**、`atl-clipboard.sh` **31/31**、`atl-sandbox.sh` **17/0**（裸跑 + 新前缀） |
| 回归（r110 判据） | 新前缀上 `js-fixed` **PASS/js-eval-ok**（同 APK `2365525a…`） |
| 残留进程 / 账本门 | `ps -eo comm \| grep -cx android-translation-layer` = 0；`out-status --check` rc=0（账本 69 条，缺登记 0） |
| 补丁规模 | 4 文件 +350/−1（422 行 diff → 446 行 patch 文件） |
| 造件体量 | `out/atl-webview-bridge-r116-20261216` = 1.3 G |

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
P=$PWD/out/atl-webview-bridge-r116-20261216
bash scripts/atl-webview-bridge.sh --self-test                                           # PASS=37 FAIL=0
slots run y700-elden:ATL-webview-bridge-r116 --jobs 8 -- bash scripts/atl-webview-bridge.sh --build-prefix
timeout -k 15 600 bash scripts/atl-webview-bridge.sh --build --run -t 40                 # 三臂：FAIL/bridge-unavailable ↔ PASS/js-bridge-ok ↔ FAIL/neg
ATL_PREFIX=$P/prefix timeout -k 10 180 bash scripts/atl-sandbox.sh --self-test           # PASS=17 FAIL=0
python3 scripts/out-status.py --check                                                    # rc=0，账本 69 条、缺登记 0
```
