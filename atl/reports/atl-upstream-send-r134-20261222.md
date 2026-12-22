---
status: active
verified_at: 2026-12-22
review_after: 2027-03-22
source_commit: 9b206add52ec9c8d83d6d2657a63dd0fa3d1c3b9
---
# ATL 上游化 r134：实投 MR `!379`（WebView JS 对话框回调）

> 触发：2026-12-22 已补真实第三方 APK 卡点（Accelerrace，未修 FAIL / 已修 PASS，宿主 vscreen、未上机），
> 满足 r133 §5「真实 APK 卡点 + 前后判据」；按项目 §7.5（ATL 上游化默认允许、发完报备）投出。
> 纪律：只投 1 条 MR（同仓每轮 ≤1 条）；零设备动作；未发邮件/评论。

## 0. 结论

- **MR**：**`!379`** <https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/379>
  （opened / `draft=false` / `mergeable` / `has_conflicts=false`，`2026-12-22T02:41:37.384Z`），
  源分支 `feat/webview-js-dialogs`（fork `xiaquwan1001` 89936235 → upstream 23475119），
  提交 **`07439a33aa700779f83f958cf4e6b92d128f303c`**（父 = upstream master `2db81583224fa23503ef38ada9dcc25340a5652a`），
  6 文件 **+124/−1**。CI pipeline **3231218213** = **success**（唯一 job `lint` 19203346968 success）。
- **门禁**：`upstream-gate check --channel gitlab --kind mr` ⇒ **rc=0**，PASS 21 / FAIL 0 / WARN 1 / SKIP 0；
  receipt 绑定草稿 sha（TTL 4h）。WARN = U1（落点组件名 `api-impl` 未出现在正文，不阻塞）。
- **投前修掉一个真红**：原补丁 3 行 clang-format 不合（CI `lint` 会红），按 CI 同版
  `clang-format 22.1.0-rc3 -Werror --dry-run` 全 `src/` 修到 rc=0 并 amend（补丁统计 +123 → +124）；
  本地 r127 补丁同步该格式修正（+119 → +120，`git apply --check` 对 r127 树 rc=0）。
- **查重（2026-12-22 现查）**：GitLab search（issues 与 merge_requests 两边，`state=all`）
  `onJsAlert/onJsConfirm/onJsPrompt/script-dialog/JsResult` 全 0；`WebChromeClient` issues 0 / MRs 1 = 第三方 `!359`
  （`yourilima`，opened，`can_be_merged`，内容仅 JS 接口/evaluateJavascript/console，无对话框面；同改两文件，合并后需 rebase）。
  分支扫描 0 命中。
- **频率**：我方在该仓 MR：7 条总（0 merged / 6 opened / 1 closed），近 7 日新建 3（!374/!375/!376），
  近 7 日评论 5，24h 内 0 MR / 0 评论（均在冷通道软线以下）。

## 1. 投前只读现查

| 项 | 读数 |
|---|---|
| 上游 master | `2db81583224fa23503ef38ada9dcc25340a5652a`（API `repository/commits/master` 现查，未漂移） |
| 通道 | `upstream-gate probe`：`archived=false`、`issues_enabled=true`、`pulls_enabled=true` |
| 贡献要求 | 无 `CONTRIBUTING*`；`.gitlab-ci.yml` `lint`（MR 才跑）= `find src/ -type f -exec clang-format -Werror --dry-run {} +`；无 DCO 要求（但 MR 描述按门禁带 `Signed-off-by:`） |
| 阻断名单 | 不在 blocklist |
| 真人偏好 | `upstream-gate prefs` 该仓无登记（U19 PASS） |
| 补丁 apply | 干净树 `git am` rc=0（commit subject/正文与 `COMMIT-MESSAGE.txt` 一致） |

## 2. 投前门与修红

```
/tmp/clangfmt-r128/build/bin/clang-format --version   # 22.1.0-rc3（与 CI 下载的 artifact 同版）
find src/ -type f -exec clang-format -Werror --dry-run {} +
  首次 rc=1：android_webkit_WebView.c:42/43/47 三行未格式化（三目与续行对齐）
clang-format -i src/api-impl-jni/widgets/android_webkit_WebView.c
  → 全 src/ 再跑 rc=0；git commit --amend（树内仅该 C 文件 3 行，统计 +124/−1）
```

`upstream-gate check`（2026-12-22T02:39:44Z receipt，`device/out/atl-upstream-send-r134-20261222/receipt.json`）：

```
--channel gitlab --kind mr --repo android_translation_layer/android_translation_layer
--placement "api-impl: WebChromeClient JS dialog callbacks in android/webkit + android_webkit_WebView.c"
--motivation ... --env "ATL master 2db81583…, host x86-64 Linux, vscreen profile lob-remake, WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1"
--repro "run Accelerrace org.asafonov.accelerace 0.12 (sha256 fe705a15…) with ATL_UGLY_ENABLE_WEBVIEW=1; game crash calls confirm('Game over. Start again?')"
--changes ... --reuse ... --topic-count 1 --files-changed 6 --reviewed-by "Qianhui Xu"
--dedup-evidence /tmp/ug-dedup-atl.json --channel-evidence /tmp/ug-probe-atl.json --flood-evidence /tmp/ug-flood-atl.json
== gitlab/mr rc=0 (FAIL=0 WARN=1 SKIP=0) ==
```

- 描述最终版 `MR-DESCRIPTION.md` = **1200 字符 / 14 行**（≤ 软线 1200 / 30），含探针 + 真实 APK 前后读数、未上机边界、
  `setOnDismissListener` 独立缺口、`Assisted-by:` 与 `Signed-off-by:`。
- `dedup` 工具对 GitLab 只查 issues 且 `-f` 被 glab 当 POST（404），本轮用临时 glab 包装（`api --method GET`）+ 手工 curl
  查 `merge_requests` 双边，读数见 §0。

## 3. 实投与投后回读

- push：`git push git@gitlab.com:xiaquwan1001/android_translation_layer.git feat/webview-js-dialogs`（SSH）→ `[new branch]`。
- 建 MR：`POST /projects/89936235/merge_requests`（`target_project_id=23475119`）→ HTTP 201，iid **379**。
- 描述首次写为 `+123/-1`，发现 amend 后实为 +124，已 `PUT` 修正并回读。

| 项 | 回读值（`device/out/atl-upstream-send-r134-20261222/mr379.json`） |
|---|---|
| iid / URL | 379 / https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/379 |
| state / draft | `opened` / `false` |
| sha / base | `07439a33aa700779f83f958cf4e6b92d128f303c` / `2db81583224fa23503ef38ada9dcc25340a5652a` |
| 合并态 | `merge_status=can_be_merged`、`detailed_merge_status=mergeable`、`has_conflicts=false`、`blocking_discussions_resolved=true` |
| 改动 | `changes_count=6`（`android_webkit_WebView.c` +35、`JsPromptResult.java` +15、`JsResult.java` +27、`WebChromeClient.java` +11、`WebView.java` +35/−1、`meson.build` +2） |
| 描述 | 远端 1199 字符（strip 后与本地 1200 字符逐字节相等）；`notes=0` |
| CI | pipeline `3231218213`（fork 89936235，`ref=feat/webview-js-dialogs`，sha `07439a33…`）= **success**；job `lint` `19203346968` success |

## 4. 落盘清单

- `atl/patches/atl-webview-dialogs-20261221/upstream/SENT.md`（新）、`MR-DESCRIPTION.md`（改为正式投递正文）、
  `README.md`（状态/统计更新）、`0001-...patch`（clang-format 修正后重生成，+124/−1）
- `atl/patches/atl-webview-dialogs-20261221/0001-webchrome-js-dialogs.patch`（同步 3 行格式，+120/−0）、`README.md`
- `atl/TRAJECTORY.md`（下一待办 → 已投 !379）
- 本报告；证据目录 `device/out/atl-upstream-send-r134-20261222/`（未跟踪：`work/`、`MR-CREATE.json`、`mr379.json`、`jobs.json`、`receipt.json`、`mr-description.md`）

## 5. 下一动作

等维护者评审（`!379`）；第三方 `!359` 若合并先 rebase 本分支。
真实 App 的 `AlertDialog.Builder.setOnDismissListener` 缺方法仍是独立缺口（不在本 MR 面）；上机验证仍需先有
aarch64 ATL 前缀 + art_standalone（本轮未做）。
