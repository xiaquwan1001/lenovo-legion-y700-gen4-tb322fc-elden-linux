# r110 lane C · ATL-FUNC-NEXT 回执

## 结论：PASS

选中缺口 = WebView JavaScript 接口（`WebView.evaluateJavascript` 空函数、`loadUrl("javascript:...")` 只打印 not implemented、
`ValueCallback` 空接口；r106 §6.2 明列余项）。补丁 4 文件（+69/−3）落 `webkit_web_view_evaluate_javascript` + `jsc_value_to_json`
+ `@Export internalJsResult` 回调；三臂单变量矩阵全符合契约，自检与既有脚本自检全绿，零设备动作、零外发、无 `:0`。

## 产物路径

- 报告：`reports/atl-func-r110-20261215.md`
- 判据脚本：`scripts/atl-webview-js.sh`（`--build-prefix/--build/--run/--all/--self-test`）
- 补丁 + 探针源码：`patches-userland/atl-webview-js-r110-20261215/{0001-webview-javascript-interface.patch,probe/**,README.md}`
- 造件（1.2G，已按 >200MB 例外追写 `versions/out-artifacts.tsv` 一行）：`out/atl-webview-js-r110-20261215/**`
  （含 `prefix/`、`summary.tsv`、`prefix-vs-base.diff`、`run-js-{baseline,fixed,blank}/`、`reg-webview/`）
- 日志副本：`reports/artifacts/atl-r110-func-20261215/**`
- 账本：`versions/out-artifacts.tsv`（仅 +1 行）

## 关键数字

- 三臂：`js-baseline` FAIL/eval-stub（contract=ok）↔ `js-fixed` PASS/js-eval-ok（`42` / `"ATL-R110-JS-42"` / `"ATL-R110-LOADURL"`）↔
  `js-blank` FAIL/negative-control-blank（contract=ok）；三臂 `env_spec` 相同、`stage=5-window/ran_ok`、`window_hit=1`。
- 单变量：新前缀 vs r109 前缀 diff **只 2 个产物**（`api-impl.jar` `af932035…`→`9de90ed3…`；`libtranslation_layer_main.so`
  `7307821e…`→`62439010…`）；基线前缀与基线树只读（sha 前后 OK）。
- 自检：`atl-webview-js.sh --self-test` **36/36**（含坏值必红 10 条 + 契约 8 + 环境阴性 4）；
  `atl-sandbox.sh --self-test` **17/0**（带新前缀与裸跑）；`atl-clipboard.sh --self-test` **31/31**；
  r106 WebView 双档回归读数不变（`red_frac` 0.8854 / 0 / 0）；残留进程 0；`out-status.py --check` rc=0（缺登记 0）。

## 复现命令

```bash
cd /home/xuqianhui/y700-elden
bash scripts/atl-webview-js.sh --self-test                                              # PASS=36 FAIL=0
slots run y700-elden:ATL-webview-js-r110 --jobs 8 -- bash scripts/atl-webview-js.sh --build-prefix
timeout -k 15 600 bash scripts/atl-webview-js.sh --build --run -t 40                    # 三臂
ATL_PREFIX=$PWD/out/atl-webview-js-r110-20261215/prefix timeout -k 10 180 bash scripts/atl-sandbox.sh --self-test
bash scripts/atl-clipboard.sh --self-test                                               # PASS=31 FAIL=0
python3 scripts/out-status.py --check                                                   # rc=0
```
