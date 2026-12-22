# 独立复核 · 2026-12-21 WebView JS 对话框功能 + 上游化产出

> 复核对象（只读）：`patches-userland/atl-webview-dialogs-20261221/**`、`scripts/atl-webview-dialogs.sh`、
> `reports/atl-func-webview-dialogs-20261221.md`、`out/atl-webview-dialogs-20261221/**`（未跟踪）。
> 复核者纪律：未改任何被复核文件、未外发、无设备动作、未 `git commit`；三臂复跑写到仓外目录
> `/home/xuqianhui/atl-review-dialogs-20261221/`（复核后 `git status --porcelain` 仍是原来的 4 条 `??`，
> `find out/atl-webview-dialogs-20261221 -newermt "2026-12-21 20:45"` 空 ⇒ 被复核 `out/` 一个字节没动）。
> 复核时间：2026-12-21（本机）。所有外部命令均套 `timeout -k`。

## 复核结论

| 项 | 结果 |
|---|---|
| 1) 两枚补丁干净 apply + 文件统计与报告一致 | **PASS** |
| 2) `--self-test` 44/44 + 独立复跑三臂（baseline FAIL / fixed PASS / blank 阴性 FAIL） | **PASS** |
| 3) 既有 `atl-*.sh --self-test` 回归 + 残留进程 0 | **PASS** |
| 4) 报告数字/行号/声明逐条复核 | **PASS**（2 处精度 NOTE、1 处未独立验证项） |
| 5) `upstream/README.md`「暂不发」与 r133 §5 一致 | **PASS** |

**P0 = 0 / P1 = 0 / P2 = 3**（详见末节；P2 均为可报告性/覆盖度改进，不阻塞）。**合并/验收判定：PASS（可验收，附 3 条 P2）。**

---

## 1. 两枚补丁的 apply 与统计（独立命令 + 读数）

### 1.1 主补丁 → r127 基线树

```
$ git -C /home/xuqianhui/y700-elden/device/out/atl-webview-state-r127-20261217/src/android_translation_layer \
    apply --check -v patches-userland/atl-webview-dialogs-20261221/0001-webchrome-js-dialogs.patch
正在检查补丁 src/api-impl-jni/widgets/android_webkit_WebView.c...
正在检查补丁 src/api-impl/android/webkit/JsPromptResult.java...
正在检查补丁 src/api-impl/android/webkit/JsResult.java...
正在检查补丁 src/api-impl/android/webkit/WebChromeClient.java...
正在检查补丁 src/api-impl/android/webkit/WebView.java...
正在检查补丁 src/api-impl/meson.build...
rc=0
```

```
$ git apply --stat patches-userland/atl-webview-dialogs-20261221/0001-webchrome-js-dialogs.patch
 src/api-impl-jni/widgets/android_webkit_WebView.c |   35 +++++++++++++++++++++
 src/api-impl/android/webkit/JsPromptResult.java   |   15 +++++++++
 src/api-impl/android/webkit/JsResult.java         |   27 ++++++++++++++++
 src/api-impl/android/webkit/WebChromeClient.java |   12 +++++++
 src/api-impl/android/webkit/WebView.java          |   28 +++++++++++++++++
 src/api-impl/meson.build                          |    2 +
 6 files changed, 119 insertions(+)
```

⇒ **6 文件 +119/−0**，与报告 §2 逐字一致。

基线树形态现查（`git rev-parse HEAD` = `004f7175e996acf7a3622aa666d9978bae8ab9b4`，其父 = `b87f0455`；
r116/r121/r127 为工作树未提交改动；`git status --porcelain` 6 项修改/新增 + `ConsoleMessage.java` 未跟踪）。
未打补丁的实证：树内 `grep -rn "onJsAlert|internalScriptDialog|script-dialog" src/` **0 命中**。

### 1.2 上游补丁 → master 快照

```
$ git -C /home/xuqianhui/y700-elden/device/out/atl-r96/upstream-src/android_translation_layer rev-parse HEAD
2db81583224fa23503ef38ada9dcc25340a5652a          # 与报告 §5 逐字一致

$ git -C <同上> apply --check -v patches-userland/atl-webview-dialogs-20261221/upstream/0001-...-2db81583.patch
（6 个文件逐个 “正在检查补丁 ...”，无错误）
rc=0

$ git apply --stat patches-userland/atl-webview-dialogs-20261221/upstream/0001-...-2db81583.patch
 6 files changed, 123 insertions(+), 1 deletion(-)
```

⇒ **6 文件 +123/−1**，与报告 §2/§5、`upstream/README.md` 一致。上游快照 `git status --porcelain` 空（pristine）。

---

## 2. 自检 + 三臂独立复跑

### 2.1 `--self-test`（亲自跑）

```
$ ATL_ART_OUT=<HIST>/device/out/atl-20261204/src/art_standalone/out/host/linux-x86 \
  ATL_DIALOG_BASE_TREE=... ATL_DIALOG_BASE_PREFIX=... ATL_HOST_DISPLAY=:1 \
  timeout -k 20 300 bash scripts/atl-webview-dialogs.sh --self-test
  ...（44 条 PASS 逐行）
SELF-TEST PASS: 44/44 对照符合契约（含判红阴性对照）
rc=0
```

脚本里 `chk "` 出现次数 = **44**（`grep -c '^\s*chk "'` = 44，`grep -n 'chk "' | wc -l` = 44），
分类计数与报告 §4 一致（正例 4 + fixed 坏值必红 16 + baseline 变异 2 + blank 变异 2 +
臂契约 8 + 单变量 7 + 环境阴性 rc=2 4 + 幂等 1 = 44）。

### 2.2 三臂独立复跑（**自己跑的**，非引用既有 verdict）

把既有 `prefix` / `prefix-base` / 两枚 APK / `probe-apks.sha256` 复制到仓外目录
`/home/xuqianhui/atl-review-dialogs-20261221/`（原件 sha256 复核：jar `d8af8825…` / `6a29825b…`、
APK `39f10ebe…` / `1febfc1d…`，与 `prefix-artifacts.sha256`/`probe-apks.sha256` 逐字相同），然后：

```
$ export ATL_ART_OUT=<HIST>/device/out/atl-20261204/src/art_standalone/out/host/linux-x86 \
         ATL_HOST_DISPLAY=:1 \
         ATL_DIALOG_OUT=/home/xuqianhui/atl-review-dialogs-20261221 \
         ATL_DIALOG_PREFIX=/home/xuqianhui/atl-review-dialogs-20261221/prefix
$ timeout -k 20 700 bash scripts/atl-webview-dialogs.sh --run -t 40
[atl-webview-dialogs.sh] dialog-baseline → FAIL/dialog-callbacks-missing（contract=ok）
[atl-webview-dialogs.sh] dialog-fixed    → PASS/webview-dialogs-ok（contract=ok）
[atl-webview-dialogs.sh] dialog-blank    → FAIL/negative-control-blank（contract=ok）
[atl-webview-dialogs.sh] 判据 PASS（臂 dialog-baseline dialog-fixed dialog-blank 契约全符合）
RUN_RC=0
```

```
$ cat /home/xuqianhui/atl-review-dialogs-20261221/summary.tsv
arm	verdict	reason	contract	apk	apk_sha256	env_spec
dialog-baseline	FAIL	dialog-callbacks-missing	ok	atl-dialog-probe.apk	39f10ebe31b1d6be94d9e9a7c1896e294739d066bb4ec2c85ecfa5ae6c60e52c	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1
dialog-fixed	PASS	webview-dialogs-ok	ok	atl-dialog-probe.apk	39f10ebe31b1d6be94d9e9a7c1896e294739d066bb4ec2c85ecfa5ae6c60e52c	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1
dialog-blank	FAIL	negative-control-blank	ok	atl-dialog-blank.apk	1febfc1d0f5b5bede81cd5bc0b0833ec2ff38aa166210a02793910af0e735c99	WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1
```

复跑日志里的 PROBE 行（与我独立解析既有 `out/` 三臂 `raw/atl.log` 的读数**完全一致**）：

```
dialog-baseline: PROBE onCreate do_dialog=true / PROBE content_view_set                       （0 条 js_*）
dialog-fixed:    PROBE onCreate do_dialog=true
                 PROBE content_view_set
                 PROBE js_alert msg=ATL-R132-ALERT url=about:blank
                 PROBE js_confirm msg=ATL-R132-CONFIRM-YES action=confirm url=about:blank
                 PROBE js_confirm msg=ATL-R132-CONFIRM-NO action=cancel url=about:blank
                 PROBE js_prompt msg=ATL-R132-PROMPT default=ATL-R132-DEFAULT url=about:blank
                 PROBE page_finished url=about:blank
                 PROBE js_result url=atlprobe://dialog?yes=true&no=false&prompt=ATL-R132-REPLY
dialog-blank:    PROBE onCreate do_dialog=false / PROBE content_view_set / PROBE dialog_skipped (negative control)（0 条 js_*）
```

三臂 `sandbox.out` 均为 `stage=5-window`、`attribution=ran_ok`、
`profile=lob-remake host_display_stripped=yes (WAYLAND_DISPLAY 断言为空, DISPLAY!=:1)`。
沿用既有 vscreen profile `lob-remake`（sway pid 2067924，Xwayland socket X0 于 20:09 建立；宿主机桌面 `:1` 全程被剥，
内层实见 `DISPLAY=:0` 即该 profile 的 Xwayland）——**没有碰宿主 `:1`/其他显示，也未启停任何 vscreen 会话**。

### 2.3 单变量与字节码证据（独立复核）

```
$ cd out/atl-webview-dialogs-20261221 && LC_ALL=C diff -rq --no-dereference prefix-base prefix
Files prefix-base/bin/android-translation-layer and prefix/bin/android-translation-layer differ
Files .../api-impl.jar and .../api-impl.jar differ
Files .../natives/libtranslation_layer_main.so and .../natives/libtranslation_layer_main.so differ
（恰 3 个产物）
```

`base-artifacts/*` 与 `prefix-base/*`、`fixed-artifacts/*` 与 `prefix/*` 的 3 个 sha256 逐字相同
（`a790ae6e… / 6a29825b… / 9ea0c609…`、`7378381b… / d8af8825… / 75bf8576…`）。

```
$ dexdump classes.dex | grep -c "Class descriptor"     # prefix-base → 1701，prefix → 1703
$ dexdump -d classes.dex | grep -c <symbol>
onJsAlert 0→3 / onJsConfirm 0→3 / onJsPrompt 0→3 / internalScriptDialog 0→2
新增类：'Landroid/webkit/JsResult;'、'Landroid/webkit/JsPromptResult;'（prefix-base 里 0 命中）
```

⇒ 报告 §3 的 `1701→1703`、`0→3/0→3/0→3/0→2` 逐条成立。

`build-prefix.log`：`grep -c "Generating api-impl.jar"` = **2**，`grep -c "error:"` = **0**。

---

## 3. 既有脚本回归 + 残留进程

| 命令 | 读数（本次实跑） | 报告声称 | 判 |
|---|---|---|---|
| `bash scripts/atl-webview-state.sh --self-test` | `SELF-TEST PASS: 43/43` rc=0 | 43/43 | ✔ |
| `bash scripts/atl-clipboard.sh --self-test` | `SELF-TEST PASS: 31/31` rc=0 | 31/31 | ✔ |
| `bash scripts/atl-webview-bridge.sh --self-test` | `SELF-TEST PASS: 37/37` rc=0 | 37/37 | ✔ |
| `bash scripts/atl-webchrome-client.sh --self-test` | `SELF-TEST PASS: 44/44` rc=0 | 44/44 | ✔ |
| `bash scripts/atl-webview-js.sh --self-test` | `SELF-TEST PASS: 36/36` rc=0 | 36/36 | ✔ |
| `bash scripts/atl-sandbox.sh --self-test`（裸跑） | `PASS=8 FAIL=9` rc=1 | PASS=8 FAIL=9 rc=1 | ✔ |
| `ATL_TEST_APKS=… ATL_OPENSLES_SHIM=… ATL_PREFIX=~/.local/atl-wrap-20261205 ATL_ART_OUT=… bash scripts/atl-sandbox.sh --self-test` | `PASS=17 FAIL=0` rc=0 | 17/0 | ✔ |

残留进程：`ps -eo comm | grep -cx android-translation-layer` = **0**（三臂复跑后仍 0）。
`git status --porcelain` 仅 `?? out/`、`?? patches-userland/atl-webview-dialogs-20261221/`、
`?? reports/atl-func-webview-dialogs-20261221.md`、`?? scripts/atl-webview-dialogs.sh` ⇒ **既有 `atl-*.sh` 未改**。

---

## 4. 报告数字/行号/声明逐条复核

| 报告声明 | 独立读数 | 判 |
|---|---|---|
| 基线 `WebChromeClient.java` 16 行，第 5/7/9 行 = `onProgressChanged/onReceivedTitle/onConsoleMessage`，无三个 JS 回调 | `wc -l` = 16；`sed -n` 核对第 5/7/9 行一致；无 `onJsAlert/onJsConfirm/onJsPrompt` | ✔ |
| 基线 `android_webkit_WebView.c:156-160` 只连 load-changed / decide-policy / notify::title / notify::estimated-load-progress，无 `script-dialog` | 156/157/159/160 行逐字吻合；`grep script-dialog` 0 命中 | ✔ |
| `src/api-impl/android/webkit/` 下 `ls \| grep -E '^Js'` 空 | rc=1（空） | ✔ |
| 上游 master `WebChromeClient.java` 4 行空类；`WebView.java:77 setWebChromeClient(WebChromeClient dummy) {}`；C 侧 `:74-75` 只连两条信号 | 逐条吻合（空类、第 77 行、第 74/75 行） | ✔ |
| `JsResult/JsPromptResult`/三回调签名与 API 35 同形 | `javap -cp android-35/android.jar android.webkit.{JsResult,JsPromptResult,WebChromeClient}`：`public final void cancel()/confirm()`、`public void confirm(String)`、三个 `boolean onJs*(…)` 逐字同形；探针用 `@Override` 对着 API 35 编过（`build/probe/javac.log` 空） | ✔ |
| 主补丁 6 文件 +119/−0；上游补丁 6 文件 +123/−1 | `git apply --stat` 逐字一致 | ✔ |
| `!359` = 第三方 `yourilima`《WebView: JavaScript interfaces, evaluateJavascript and console logging》 | 本地 `state=all` 落盘 `/tmp/atl-dedup-20261220/merge_requests-all.jsonl`：iid 359 / yourilima / 该标题 / state=opened | ✔ |
| 查重分母 issues 130 / MRs 377；`onJsAlert/onJsConfirm/onJsPrompt/JsPromptResult/script-dialog` 0/0；`WebChromeClient` issues 0 / MRs 1 | `wc -l` = 130 / 377；逐关键词 `grep -ci`：五次 0/0，`WebChromeClient` 0/1 | ✔ |
| 在飞 `!368/!369/!373/!374/!375/!376`、`#129/#130` 无 JS 对话框面 | 快照标题逐条现查（libandroid/AKeyEvent、Vulkan、queueInputBuffer、ViewGroup/WindowInsets、OpenXR、FragmentTransaction；issue 129/130 为 OpenXR NULL 跳转与 ViewGroup stub）——均无此面 | ✔ |
| 探针源 sha `016dfc1b…` 对应 `atl-dialog-{probe,blank}.apk` | `sha256sum DialogProbeActivity.java` = `016dfc1bd4a71ae208738a10318bbc5e299475aa14d3c3a755c5c744323bb39d`；APK 与清单一致 | ✔ |
| 探针 `onPageStarted` 用 3 参 `@Override`，ATL 走 2 参 ⇒ 日志无 `page_started`（限制 #4） | `DialogProbeActivity.java:95` 是 3 参；r127 `WebView.java:83` 调 2 参，`WebViewClient.java:4` 只有 2 参 ⇒ 该行确不会被调 | ✔ |
| `COMMIT-MESSAGE.txt` 12 行、最长 ≤75 列、无 AI trailer；`MR-DESCRIPTION.md` 有 `Assisted-by: pi coding agent (LLM)` | `wc -l` = 12；`awk '{print length}' \| sort -n \| tail -1` = **75**；trailer 在 MR 描述里（第 32 行），commit message 无 | ✔ |
| `out/` 未跟踪、`.gitignore` 未改 | `.gitignore` 仅 `.pi/`；`git status` 4 条 `??` | ✔ |
| 无外发：无 SENT.md、本轮无 commit/push | 新目录内无 `SENT.md`；`git log` 末条仍是 `a39fb0d`（外发资源面 issue #131，与本轮无关）；`reports/` 无本轮外发记录 | ✔ |
| 无产品/机型名红线 | 对全部新文件 `grep -rnE "elden\|TB322FC\|Lenovo"` **0 命中**；`python3 tools/redline-check.py` → `REDLINE OK: 43 files / 95 hits <= frozen baseline` rc=0（该工具只扫 tracked，故另做了 untracked 全量 grep 补证） | ✔ |
| 复现命令总表 §7 可用 | `--help` 自述与脚本默认值一致；按 §7 环境变量实跑 `--self-test` / `--run` 均 rc=0 | ✔ |

**两处精度 NOTE（非实质问题）**

1. 报告 §2/`README.md` 写「基线 = pin `b87f0455` + r110 + r116 + r121 + r127」；实测该树 `HEAD` = `004f7175`
   （「r110 state (copied from out/atl-webview-js-r110-20261215, temp base for r116 patch)」，其父才是 `b87f0455`），
   r116/r121/r127 为工作树未提交改动。构成描述正确，但「pin」字样易被读成 `HEAD`（建议一并写出 `004f7175`）。
2. 报告 §6.8 写 `out/atl-webview-dialogs-20261221/` 约 **1.6 GB**；本次 `du -sh` = **2.0G**（`getconf DIR_BLKSIZE` 口径差 + 三臂 run 各 86M）。量级描述无碍。

**未独立验证项（如实标注，不算失实）**

- 上游补丁在 `2db81583` 上 `meson setup + ninja` **144/144** 编译通过：`/tmp` 无留存构建目录/日志，全量重编成本高，
  本次**未复现**；已用 `apply --check` rc=0 + 与已编译过的 r127 补丁同构（r127 侧产物与 dex 已证实）间接佐证。
- 2026-12-21T12:32:44Z 的 GitLab 只读 API 现查（master 头未漂移、search API 空、`!359` 8 文件 diff 清单）：
  属外发通道，本次**未重查**（不外发原则）；仅以本地快照 `2db81583` 与本地 dedup 落盘交叉印证。
- 「未改其他仓」：仓库内无痕迹可证，也无可反驳痕迹。

---

## 5. 「暂不发」与仓内既有决策的一致性

`patches-userland/atl-webview-dialogs-20261221/upstream/README.md` 与主 `README.md`、「报告 §5/§6.6」的口径一致：
「按 r133 §5（不再以『填能力矩阵』为由提 MR，候选须有真实 APK 卡点 + 前后判据），目前只有自写探针证据 ⇒ 留作草案」。

对照 `reports/atl-maintainer-reply-r133-20261219.md` §5「规则更新（写入 `TASKS/next/T109.md`）」第 2 条：

> 2. 不再以「填能力矩阵」为理由提 MR：候选须有真实 APK 卡点 + 前后判据。

⇒ **一致**。且 §5 第 1 条（commit message：subject + ≤2 短段、≤20 行、≤75 列、不写 AI trailer，AI 披露留在
MR 描述）在本件被逐条遵守（12 行 / 最长 75 列 / trailer 仅在 `MR-DESCRIPTION.md`）。
同目录 `upstream/README.md` 还自列「投递前剩余步骤」（`clang-format` 门、再查重、外发门、`SENT.md`），未出现
「已可发」「已提」的越界表述。**无虚假/夸大外发声称。**

---

## 发现（P0/P1/P2）

**P0 = 0，P1 = 0，P2 = 3。**

### P2-1 判据脚本把「夹具/路径不可用」报成判据 FAIL（contract=mismatch, rc=1）而非 rc=2

- 位置：`scripts/atl-webview-dialogs.sh` 的 `run_one()`（只以「有无 `raw/atl.log`」区分环境不可用）。
- 证据（本次实测）：把 `ATL_DIALOG_OUT` 放到 `/tmp` 下复跑时，三臂全部得到
  `verdict=FAIL reason=no-probe-output contract=mismatch`、`RUN_RC=1`，而 `raw/atl.log` 内容是
  `bwrap: execvp /tmp/atl-review-dialogs-20261221/prefix/bin/android-translation-layer: No such file or directory`，
  `sandbox.out` 明写 `stage=2-art-boot`、`attribution=unclear`、`window_hit=0`。根因是 `atl-sandbox.sh` 把
  每臂的 `tmp` 目录 `--bind … /tmp`，于是位于 `/tmp` 下的 `ATL_PREFIX` 在沙箱内不可见。
- 影响：仅影响把 `--out` 指到 `/tmp` 的复跑者（默认 `out/` 在仓内，不受影响）；但脚本自述「环境不可用 ⇒ rc=2，
  绝不混成判 FAIL」在这一路径上没守住，可能把环境故障读成判据失败。
- 最小修法：`run_one()` 在解析 `verdict` 前，若 `sandbox.out` 不含 `stage=5-window`（或含
  `attribution=unclear`/`window_hit=0`）则 `return 2`；并在用法头注一行「`--out` 不得位于 `/tmp`」。

### P2-2 探针未覆盖 prompt 取消与「client 返回 false / 无 client」两条分支

- 位置：`probe/java/com/example/atldialogprobe/DialogProbeActivity.java:65-91`（三个回调一律 `return true`，
  prompt 只走 `result.confirm(REPLY)`）、`0001-webchrome-js-dialogs.patch` 中
  `android_webkit_WebView.c` 的 `webkit_script_dialog_prompt_set_text(dialog, … ? … : NULL)` 与
  `WebView.internalScriptDialog` 的 `return "0"` 兜底分支。
- 证据：三臂日志里只有 `js_prompt msg=ATL-R132-PROMPT default=ATL-R132-DEFAULT`（confirm 路径），
  无 prompt 取消；`verdict_of` 也无对应断言 ⇒ C 侧 `set_text(NULL)` 与 Java 侧「未处理⇒按取消」分支
  在本轮**未被任何机判覆盖**（WebKit 文档 `WebKit-6.0.gir:13348-13352` 说明默认实现非 OK 即置 NULL，
  行为上应安全，但仍是未测路径）。
- 最小修法（后续轮）：探针加第二枚 prompt（client `result.cancel()`，断言返回值 `prompt=null`/空串），
  以及一枚「client 不覆写回调」的对照变体；属需重编 APK 的改动，**不建议在无审批下改已跑证据**。

### P2-3 报告 §6.8 的 `out/` 体量数字偏小

- 位置：`reports/atl-func-webview-dialogs-20261221.md` §6.8「约 1.6 GB」；实测 `du -sh out/atl-webview-dialogs-20261221` = **2.0G**。
- 影响：纯描述精度。最小修法：改为「约 2 GB」。

---

## 可复跑命令总表（本次实际使用的）

```bash
cd /home/xuqianhui/projects/armlinux-atl
HIST=/home/xuqianhui/y700-elden/device/out
export ATL_ART_OUT=$HIST/device/out/atl-20261204/src/art_standalone/out/host/linux-x86
export ATL_DIALOG_BASE_TREE=$HIST/device/out/atl-webview-state-r127-20261217/src/android_translation_layer
export ATL_DIALOG_BASE_PREFIX=$HIST/device/out/atl-webview-state-r127-20261217/prefix
export ATL_HOST_DISPLAY=:1

# 1) 两枚补丁 apply
git -C "$ATL_DIALOG_BASE_TREE" apply --check patches-userland/atl-webview-dialogs-20261221/0001-webchrome-js-dialogs.patch
git -C "$HIST/device/out/atl-r96/upstream-src/android_translation_layer" apply --check \
  patches-userland/atl-webview-dialogs-20261221/upstream/0001-api-impl-webchrome-js-dialogs-on-master-2db81583.patch

# 2) 自检 + 三臂（复跑写到仓外，避免覆盖既有 verdict）
bash scripts/atl-webview-dialogs.sh --self-test                     # 44/44 rc=0
mkdir -p /home/xuqianhui/atl-review-dialogs-20261221
cp -a out/atl-webview-dialogs-20261221/{prefix,prefix-base,atl-dialog-probe.apk,atl-dialog-blank.apk,probe-apks.sha256} \
      /home/xuqianhui/atl-review-dialogs-20261221/
ATL_DIALOG_OUT=/home/xuqianhui/atl-review-dialogs-20261221 \
ATL_DIALOG_PREFIX=/home/xuqianhui/atl-review-dialogs-20261221/prefix \
  timeout -k 20 700 bash scripts/atl-webview-dialogs.sh --run -t 40   # rc=0，三臂契约全符合

# 3) 回归
for s in atl-webview-state atl-webview-js atl-webview-bridge atl-webchrome-client atl-clipboard; do
  timeout -k 10 180 bash scripts/$s.sh --self-test
done
ATL_TEST_APKS=$HIST/atl-20261204/src/atl_test_apks \
ATL_OPENSLES_SHIM=$HIST/atl-t107-20261205/lib/libopensles_shim.so \
ATL_PREFIX=$HOME/.local/atl-wrap-20261205 ATL_ART_OUT=$ATL_ART_OUT \
  bash scripts/atl-sandbox.sh --self-test                            # PASS=17 FAIL=0

# 4) 残留
ps -eo comm | grep -cx android-translation-layer                     # 0
```

> 复核产生的临时证据目录 `/home/xuqianhui/atl-review-dialogs-20261221/`（1.8 GB）可随时 `rm -rf` 清除；
> 仓内 `out/atl-webview-dialogs-20261221/` 未被本次复核改动。

## 最终判定

**PASS**（P0=0 / P1=0 / P2=3）。补丁可干净 apply、统计与报告逐字一致；`--self-test` 44/44；
三臂经**独立复跑**重现 `baseline FAIL/dialog-callbacks-missing ↔ fixed PASS/webview-dialogs-ok ↔
blank FAIL/negative-control-blank`（rc=0，同 APK、同 profile、只差 3 个前缀产物）；
既有 5 个 `atl-*.sh` 自检与 `atl-sandbox`（配齐环境 17/0）不回归；残留进程 0；
「暂不发」与 r133 §5 一致，无虚假/夸大外发声称；无产品/机型名红线。
三条 P2 均为可报告性与覆盖度改进，建议后续轮处理（P2-1 为一行级脚本加固，可顺手做）。
