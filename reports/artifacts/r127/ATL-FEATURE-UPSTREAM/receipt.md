# receipt — r127 lane B · ATL-FEATURE-UPSTREAM（2026-12-17）

## 1. 结论（一行）

功能面：WebView 状态访问器缺口（`getUrl/getOriginalUrl/getTitle/getProgress`）纯 Java 补丁落地，三臂单变量 A/B 机判
`state-baseline FAIL/state-getters-missing ↔ state-fixed PASS/webview-state-ok ↔ state-blank FAIL/negative-control-blank`（只差 `api-impl.jar` 一个文件），
self-test 43/43、既有 5 脚本自检不回归；上游化：in-flight MR `!368/!369/!373/!374/!375/!376` 与 `#129/#130` **无维护者新回复**，
新发现 `!359`（第三方 WebView JS/console）与 r110/r116/r121 重叠（→ 不新开），**本轮零外发**，剪贴板读路径草案已落但未发。

## 2. 产物（绝对路径）

- 报告：`/home/xuqianhui/y700-elden/reports/atl-feature-upstream-r127-20261217.md`
- 补丁目录：`/home/xuqianhui/y700-elden/patches-userland/atl-webview-state-r127-20261217/`
  （`0001-webview-state-getters.patch`、`README.md`、`probe/AndroidManifest.xml`、`probe/java/com/example/atlstateprobe/StateProbeActivity.java`）
- 脚本：`/home/xuqianhui/y700-elden/scripts/atl-webview-state.sh`（新；未改既有 `atl-*.sh`）
- 运行产物：`/home/xuqianhui/y700-elden/out/atl-webview-state-r127-20261217/`
  （`prefix/`、`src/android_translation_layer/`、`build/`、`atl-state-{probe,blank}.apk`、`run-state-{baseline,fixed,blank}/`、
  `summary.tsv`、`prefix-vs-base.diff`、`prefix-artifacts.sha256`、`build-vs-prefix.sha256`、`probe-apks.sha256`、`build-prefix.log`）
- 上游现查原始 JSON：`/home/xuqianhui/y700-elden/out/gitlab-r127-atl/`（`fetch_r127.py`、`fetch.log`、`mr368..376*.json`、`issue129/130*.json`、
  `master-branch.json`、`master-ClipboardManager.java`、`atl-{issues,merge_requests}-all.json`、`bionic-*-all.json`）
- 上游化总结 + 未发草案：`/home/xuqianhui/y700-elden/out/atl-upstream-r127-20261217/unsent-clipboard-read-path.md`
- 证据日志：`/home/xuqianhui/y700-elden/reports/artifacts/r127/ATL-FEATURE-UPSTREAM/`（`01-upstream-fetch.log`、`02-state-summary.tsv`、
  `02-prefix-vs-base.diff`、`02-prefix-artifacts.sha256`、`02-probe-apks.sha256`、`02-probe-{baseline,fixed,blank}.log`、
  `03-selftest-webview-state.log`、`04-build-prefix.log`、`05-build-probe.log`、`06-run-arms.log`、`07-selftest-*.log`×6、
  `08-dex-and-prefix-evidence.log`、本文件）

## 3. 关键数字 + 复现命令

- 上游：ATL `state=all` issues **130** / MRs **376**；bionic issues 8 / MRs 30；上游 `master` = `2db81583`（2026-12-12，未动）；
  在飞 6 MR notes = 2/0/1(系统)/0/0/0，**维护者新评论 0**；`!368`/`!369` = `need_rebase`；`!373–!376` = mergeable + pipeline success；
  新发现 `!359`（2026-12-14，WebView JS/console，面重叠）。
- 功能 A/B：`state-baseline` Fail `state-getters-missing`（8 条 `NoSuchMethodError`，`4-framework/java_class`，`java=8`）→
  `state-fixed` PASS `webview-state-ok`（`url=about:blank original_url=about:blank title=ATL-R127-TITLE progress=100`，`5-window/ran_ok`）；
  `state-blank` FAIL `negative-control-blank`；同 APK sha `58cd8bbe…`；`diff -rq` 前缀差异 **1 个文件**（`api-impl.jar` `c7809da7…` → `4a2751b5…`）；
  `dexdump` 方法名计数 **10 → 14（+4）**。
- 自检：`atl-webview-state.sh --self-test` **43/43**（坏值必红 14 条）；回归 `atl-webview-bridge` 37/37、`atl-webview-js` 36/36、
  `atl-clipboard` 31/31、`atl-webchrome-client` 44/44、`atl-sandbox` 17/0（裸跑 + 新前缀）；残留进程 **0**。
- 复现：

```bash
cd /home/xuqianhui/y700-elden
bash scripts/atl-webview-state.sh --self-test
slots run y700-elden:ATL-state-r127 --jobs 8 -- bash scripts/atl-webview-state.sh --build-prefix
bash scripts/atl-webview-state.sh --build
timeout -k 20 400 bash scripts/atl-webview-state.sh --run -t 40
https_proxy=http://127.0.0.1:7890 timeout -k 5 300 python3 out/gitlab-r127-atl/fetch_r127.py
```

## 4. 未决 + 待裁

1. **下一件新 MR（待裁）**：剪贴板读路径（`patches-userland/atl-clipboard-20261215/0001-clipboard-read-path.patch`）已核三前提、查重 0 撞车、
   上游 master 仍全桩，但**本轮未发**（wall 预算）；需父会话确认后下一轮做 `rebase 到 master 2db81583 → clang-format → push fork → MR → pipeline`。
2. **`!368`/`!369` 的 `need_rebase`（待裁）**：无维护者评论；是否主动 rebase 重推一次（会新增 push 但不算新件）请父会话定。
3. **`!359` 重叠（待裁）**：与 r110/r116/r121 面重叠 ⇒ 三件上游化暂停等它落定；若其合并，我们的补丁按「已上游化」退役或只留差异面。
4. **未做**：r106/r121 三臂在新前缀复跑、16 枚全语料重基线、剪贴板 patch rebase 校验。
