# SENT — ATL MR !379 `api-impl: implement WebChromeClient JavaScript dialog callbacks`（Draft，2026-12-22，r135 更新）

- **MR**：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/379
- **iid**：379 · **state** opened · **draft** **true**（title `Draft: api-impl: implement WebChromeClient JavaScript dialog callbacks`；2026-12-22 按用户令转 Draft，闭环前保持）
- **源分支**：`feat/webview-js-dialogs`（fork `xiaquwan1001` 89936235 → upstream 23475119，经 SSH 推送）
- **提交（2 枚，均父链在 `2db81583224fa23503ef38ada9dcc25340a5652a` 上游 master 上）**：
  1. `07439a33aa700779f83f958cf4e6b92d128f303c` — `api-impl: implement WebChromeClient JavaScript dialog callbacks`（6 文件 +124/−1；r134 首投）
  2. `f8bf957e383492b39039263b744b4e2a6c234068` — `api-impl: wait for asynchronous JsResult in script dialogs`（4 文件 +64/−8；r135 增补，补异步 JsResult + first-wins）
  - 累计 `2db8158..f8bf957`：**6 文件 +180/−1**（`changes_count=6`）
- **合并态**：描述更新后 `detailed_merge_status=unchecked`（刚更新，待 GitLab 重新计算）；无冲突记录
- **CI**：pipeline **3231519558**（fork 89936235，`ref=feat/webview-js-dialogs`，sha `f8bf957e…`）= **success**；前一 pipeline 3231218213（0001）success
- **描述**：本地 `MR-DESCRIPTION.md` **1196 字符**；远端回读 `description` 逐字节一致（len 1195 去尾换行）；含 `Assisted-by:` + `Signed-off-by:`
- **门禁（r135 新版草稿）**：`upstream-gate check --channel gitlab --kind mr --repo android_translation_layer/android_translation_layer` ⇒ **rc=0，PASS 21 / FAIL 0 / WARN 0 / SKIP 0**；
  receipt `device/out/atl-upstream-send-r135-20261222/20261222T044909Z-gitlab-mr.json`（`latest.json`；绑定最终草稿 sha，TTL 4h）。
  首轮草稿 1810 字符触发 U7 WARN，压到 1196 字符后 WARN=0。
- **查重**（2026-12-22 02:36Z 现查，沿用 r134 证据 `/tmp/ug-dedup-atl.json`）：`state=all`、issues+MRs+branches 全 0 命中；
  `WebChromeClient` 仅 `!359`（JS 接口/evaluateJavascript/console，无对话框面，合并后需 rebase）
- **投前门**：上游 master 仍 `2db81583…`；0001+0002 在 `device/out/atl-upstream-send-r134-20261222/work` 干净树
  `git apply`/`git am` 序列 rc=0；`clang-format 22.1.0-rc3 --dry-run --Werror` 对改后 `android_webkit_WebView.c` rc=0（CI lint 同版）
- **r135 增补证据**：x86 同源构建点击 OK 后 `confirm()` true → `location.reload()`（16 s 内第二次弹窗，
  `device/out/atl-webview-dialogs-20261222-x86/run3-clean-atl.log`）；arm64 平板 headless weston 实测弹窗/无 abort/30 s 超时
  （`atl/reports/atl-arm64-accelerace-real-apk-20261222.md`、`device/out/atl-arm64-20261222/arm4-atl.log`）
- **未并入 !379 的相邻缺口**（同仓每轮≤1 条，另轮 MR）：`AlertDialog.Builder.setOnDismissListener`（P0，
  `atl/patches/atl-alertdialog-dismiss-20261222/`，实测仍会触发该 `NoSuchMethodError`，已在描述中如实写明）、
  `WebViewClient` API 对齐（P2，`atl/patches/atl-webview-client-r135-20261222/`）
- **报备**：`atl/reports/atl-upstream-send-r134-20261222.md`（首投）、`atl/reports/atl-arm64-accelerace-real-apk-20261222.md`、
  `atl/reports/worker-atl-accelerace-closure-20261222.md`
