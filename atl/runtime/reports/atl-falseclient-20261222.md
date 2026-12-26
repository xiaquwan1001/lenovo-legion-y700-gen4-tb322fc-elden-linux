# ATL 遗留待办收口 · 2026-12-22 晚（client 返回 false 变体 + 软链护栏 + 遗留逐项核对）

> 纪律：只改 `atl/` 主题内文件；不 commit / 不 push / 不投上游 / 不改远端 MR（远端只读核对一次）；
> 历史证据目录 `device/out/atl-webview-dialogs-20261221` 只读（`prefix`/`prefix-base` mtime 仍 2026-12-04 10:36，
> 未写穿）；新证据写独立目录 `device/out/atl-webview-dialogs-falseclient-20261222/`（含指向历史前缀的软链）；
> 设备侧动作：无（仅宿主 `lob-remake` profile 经 `vscreen` 跑，未碰宿主可见窗口）。

## 1. 范围：上一轮 `atl-p2-fixes-20261222.md` 的「遗留 / 未做」

| # | 上一轮遗留 | 本轮处置 | 读数 |
|---|---|---|---|
| 1 | 探针未单独覆盖「client 覆写回调并 `return false`」分支 | **已补**：探针加 `ProbeData.RETURN_FALSE` 与第四变体 `falseclient`，脚本加第五臂 `dialog-falseclient` | `--self-test` **78/78** rc=0；五臂 `--run` rc=0；`dialog-falseclient PASS/falseclient-cancelled-ok` |
| 2 | `!379` 描述 P1（未处理对话框取舍）与 arm64 句措辞 | **已闭合（非本轮改）**：本地 `upstream/MR-DESCRIPTION.md` 已含两句修正，远端只读回读与本地 `strip()` 逐字节相等 | 远端 `description` len=1194、`strip_equal=True`、含 `Unhandled dialogs are dismissed` 与 `old x86 prefix no fix`；MR 仍 `opened/Draft`、sha `59d0b28e` |
| 3 | `generated_headers` 未随补丁更新与首轮 nit | **保持已知 note**（上一轮明示不在该轮修；本轮不动 `!379` 冻结面） | `upstream/README.md` 仍登记；两枚补丁 / MR 描述 / commit message 未改 |
| 4 | 软链前缀目录跑 `--build-prefix` 会写穿历史前缀 | **已加护栏**：`do_build_prefix()` 见 `$OUT/prefix-base` 或 `$PREFIX` 是软链即 `die_env` rc=2 | 在软链目录实跑 `--build-prefix` ⇒ `[env-unavailable] 拒绝写穿软链前缀…` rc=**2** |

## 2. `falseclient` 变体实现（不改 `!379` 补丁面）

- 探针 `atl/webview/patches/atl-webview-dialogs-20261221/probe/.../DialogProbeActivity.java`：
  `ProbeData` 加 `RETURN_FALSE`；装 client 且 `RETURN_FALSE=true` 时三个回调照打原日志
  （`js_alert` / `js_confirm` ×2 / `js_prompt` ×2）后打 `js_return type=alert|confirm|prompt return=false`
  并 `return false`（不调 `result.confirm()/cancel()`）。
- 脚本 `atl/webview/scripts/atl-webview-dialogs.sh`：
  - `gen_probe_data` / `build_variant` / `do_build` 支持四变体
    `probe(true,true,false)` / `blank(false,true,false)` / `unhandled(true,false,false)` / `falseclient(true,true,true)`，
    产出 `atl-dialog-falseclient.apk` 并写入 `probe-apks.sha256`；
  - 新增臂 `dialog-falseclient`（同已修 `prefix`、同夹具 env，换 `falseclient` APK），
    `verdict_of` 要求：5 条回调日志逐字匹配（alert/confirm×2/prompt×2）+ `js_return ... return=false` 1/2/2 条 +
    `page_finished` + `js_result url=atlprobe://dialog?yes=false&no=false&prompt=null&prompt_cancel_null=true`；
    期望 `PASS falseclient-cancelled-ok`；
  - 自测补正例 1 条 + 阴性 5 条（缺 `js_return`、无回调日志、结果非取消/null、少一条 return=false、缺 page_finished）
    + 契约 2 条 + 单变量结构 3 条（同前缀、不同 APK、五臂 env 相同）。
- 探针日志（真实五臂运行）：

```
PROBE onCreate do_dialog=true
PROBE content_view_set
PROBE js_alert msg=ATL-R132-ALERT url=about:blank
PROBE js_return type=alert return=false
PROBE js_confirm msg=ATL-R132-CONFIRM-YES action=confirm url=about:blank
PROBE js_return type=confirm return=false
PROBE js_confirm msg=ATL-R132-CONFIRM-NO action=cancel url=about:blank
PROBE js_return type=confirm return=false
PROBE js_prompt msg=ATL-R132-PROMPT default=ATL-R132-DEFAULT action=confirm url=about:blank
PROBE js_return type=prompt return=false
PROBE js_prompt msg=ATL-R132-PROMPT-CANCEL default=ATL-R132-DEFAULT2 action=cancel url=about:blank
PROBE js_return type=prompt return=false
PROBE page_finished url=about:blank
PROBE js_result url=atlprobe://dialog?yes=false&no=false&prompt=null&prompt_cancel_null=true
```

## 3. 自测与实测读数

| 命令 | rc | 读数 |
|---|---|---|
| `bash -n atl/webview/scripts/atl-webview-dialogs.sh` | 0 | 语法通过 |
| `bash atl/webview/scripts/atl-webview-dialogs.sh --self-test` | 0 | `SELF-TEST PASS: 78/78 对照符合契约（含判红阴性对照）` |
| `ATL_DIALOG_OUT=…/atl-webview-dialogs-falseclient-20261222 bash atl/webview/scripts/atl-webview-dialogs.sh --build` | 0 | 四枚 APK 已编（sha 见 `probe-apks.sha256`） |
| `ATL_HOST_DISPLAY=:2 ATL_DIALOG_OUT=… timeout -k 20 900 bash atl/webview/scripts/atl-webview-dialogs.sh --run -t 40` | 0 | 五臂契约全符合（基线/已修/阴性/无 client/client return false） |
| `ATL_DIALOG_OUT=… bash atl/webview/scripts/atl-webview-dialogs.sh --build-prefix`（软链目录） | 2 | `[env-unavailable] 拒绝写穿软链前缀…`（历史前缀未写穿） |
| `python3 atl/scripts/tools/redline-check.py` | 0 | `REDLINE OK: 76 files / 186 hits <= frozen baseline (76 allowlisted paths)`（新报告无红线词） |
| `python3 atl/scripts/tools/trajectory-check.py` | 0 | `TRAJECTORY OK … (today=2026-12-22)`（`--selftest` 另跑 rc=0） |
| `ps -eo comm \| grep -cx android-translation-layer` | 0 | 残留进程 0 |

五臂 `summary.tsv`（证据 `device/out/atl-webview-dialogs-falseclient-20261222/summary.tsv`）：

```
arm	verdict	reason	contract	apk	apk_sha256	env_spec
dialog-baseline	FAIL	dialog-callbacks-missing	ok	atl-dialog-probe.apk	cec90d7ac1c7f1da539638ed1f87aaed03592e83ada6a6260b414a44421e18ea	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1
dialog-fixed	PASS	webview-dialogs-ok	ok	atl-dialog-probe.apk	cec90d7ac1c7f1da539638ed1f87aaed03592e83ada6a6260b414a44421e18ea	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1
dialog-blank	FAIL	negative-control-blank	ok	atl-dialog-blank.apk	82fcbc213488631eabfded558c49eb2687b2e16b6eb568fe4c8f011499c23d56	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1
dialog-unhandled	PASS	unhandled-dismissed-ok	ok	atl-dialog-unhandled.apk	658dbccf01ea846c81daa039893e63166579139ffe028fb5599f2772d59a6314	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1
dialog-falseclient	PASS	falseclient-cancelled-ok	ok	atl-dialog-falseclient.apk	86849d0c08a990cbef71bcd662a10642cad55f4cadde793cbe5e5cc216a32945	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1
```

- 五臂 `sandbox.out` 均 `stage=5-window` / `attribution=ran_ok` / `window_hit=1`；
  `dialog-falseclient` 臂 `sandbox=bwrap(ro: …/falseclient-20261222/prefix …)`，证明走软链只读绑定。
- APK 实际 sha256 与 `probe-apks.sha256` 逐字一致（见上表）；`build/falseclient/src/gen/.../ProbeData.java`
  为 `(true,true,true)`。
- 历史 `device/out/atl-webview-dialogs-p2-20261222/` 四臂证据与 `device/out/atl-webview-dialogs-20261221/` 前缀均未改。

## 4. 文档同步

- `atl/webview/patches/atl-webview-dialogs-20261221/README.md`：探针改四变体、标记补 `js_return`、自测 78/78、五臂；
- `atl/webview/reports/atl-p2-fixes-20261222.md` 末追加「后续闭合」状态（不改原历史读数）；
- `atl/TRAJECTORY.md` §4 WebView 对话框条目补五臂（含 `falseclient`）现状。

## 5. 未改 / 仍留

- `!379` 补丁、`MR-DESCRIPTION.md`、`COMMIT-MESSAGE*.txt`、`upstream/` 冻结面未改；
  `generated_headers` 与首轮 nit 仍为已知 note。
- 相邻缺口补丁（`atl-alertdialog-dismiss-20261222/`、`atl-webview-client-r135-20261222/`）仍待另轮 MR（同仓每轮 ≤1 条）。
- 新证据目录 `device/out/atl-webview-dialogs-falseclient-20261222/` 未跟踪；其 `prefix`/`prefix-base` 为只读历史前缀软链。
