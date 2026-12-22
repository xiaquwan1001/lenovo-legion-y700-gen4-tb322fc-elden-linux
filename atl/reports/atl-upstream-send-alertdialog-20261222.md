---
status: active
verified_at: 2026-12-22
review_after: 2027-03-22
source_commit: da91ae22c0dabaa956420f912d6d421c272e1c37
---
# ATL 上游化：实投 Draft MR `!383`（`AlertDialog.Builder.setOnDismissListener`）

> 触发：真实第三方 APK Accelerrace 在 `WebChromeClient.onJsConfirm` 回调后调
> `AlertDialog.Builder.setOnDismissListener` ⇒ `NoSuchMethodError` + ART abort（rc=134）；
> 带本地补丁的 arm64 运行显示弹窗且 `setOnDismissListener called`、无 abort。
> 用户口径：ATL 路线不要求 Signed-off-by；ATL 上游目前未对我方 MR/issue 频率施加约束，可投新 Draft MR
> （不再沿用「同仓每轮≤1条」旧限制）。零设备动作；未发邮件/评论；主仓未 `git add`/`git commit`。

## 0. 结论

- **MR**：**`!383`** <https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/383>
  （opened / `draft=true` / `merge_status=can_be_merged` / `has_conflicts=false`，创建 2026-12-22T10:51Z），
  源分支 `feat/alertdialog-builder-setondismiss`（fork `xiaquwan1001` 89936235 → upstream 23475119，SSH 推送），
  提交 **`2bde3cc05ea496cc79d446d3d9504d1856914a83`**（父 = 上游 master `2db81583224fa23503ef38ada9dcc25340a5652a`），
  **1 文件 +6/−0**（`src/api-impl/android/app/AlertDialog.java`），`changes_count=1`。
- **CI**：pipeline **3232906153**（fork 89936235，sha `2bde3cc0…`，ref 同 source branch）= **success**；
  job `lint` **19214453464** success（28.9 s）。
- **门禁**：`upstream-gate check --channel gitlab --kind mr` ⇒ **rc=0，PASS 20 / WARN 1 / FAIL 0 / SKIP 0**；
  receipt `device/out/atl-upstream-send-alertdialog-20261222/receipt.json`（同目录 `latest.json`，绑定描述 sha `77abd740…`，TTL 4h）。
  WARN = U4（仅命中我方自己的 `!379`，给 `new:` 决策，不阻塞）。
- **Signed-off-by 口径**：commit 内**无** `Signed-off-by`、无 AI trailer；`Assisted-by: pi coding agent (LLM)` 在 MR 描述。
  先不加 SOB 跑门禁 → 仅 U10 FAIL（rc=1，receipt `device/out/atl-upstream-send-alertdialog-20261222/receipt-nosob.json`）；
  按现有 `!379` 做法在 **MR 描述尾**加 `Signed-off-by:` 后重跑至 rc=0。该行是 `upstream-gate` 对 `kind=mr` 的通用硬规则，
  ATL 上游本身不要求 DCO/SOB（无 `CONTRIBUTING*`，CI 只跑 clang-format）。
- **投前查重（2026-12-22 10:44Z 现查）**：无同题件。详见 §2。
- **频率（2026-12-22 10:50Z 现查）**：`prs_24h=1`（`!379`）、`prs_7d=3`、`comments_24h=0`、`comments_7d=5`、`merged_total=0`
  （我方共 8 条 MR：0 merged / 7 opened / 1 closed；均在冷通道软线以下）。

## 1. 提交/补丁与验证

- 工作树：`device/out/atl-upstream-send-alertdialog-20261222/work`（clone 自 pristine `device/out/atl-r96/upstream-src/android_translation_layer`，
  HEAD 检出于 `2db81583224fa23503ef38ada9dcc25340a5652a`，分支 `feat/alertdialog-builder-setondismiss`）。
- commit message = `atl/patches/atl-alertdialog-dismiss-20261222/COMMIT-MESSAGE.txt`（`git cat-file commit HEAD` 正文与之逐字节相同）。
- `git format-patch -1 --stdout` → `atl/patches/atl-alertdialog-dismiss-20261222/upstream/0001-alertdialog-builder-setondismiss.patch`
  （与生成输出 `diff` 逐字节相同）。

| 验证 | 命令 | 结果 |
|---|---|---|
| patch apply | pristine 2db81583 临时 clone 上 `git am .../upstream/0001-...patch` | rc=0；`git diff 2db81583 --stat` = 1 file, +6 |
| patch stat | `git apply --stat upstream/0001-...patch` | `AlertDialog.java \| 6 ++++++`，1 file changed, 6 insertions(+) |
| reverse check | 已打补丁树 `git apply --check --reverse` | rc=0 |
| clang-format | `/tmp/clangfmt-r128/build/bin/clang-format -Werror --dry-run src/api-impl/android/app/AlertDialog.java`（22.1.0-rc3，与 CI 同版） | rc=0 |
| javac（裸源树） | `javac -sourcepath src/api-impl src/api-impl/android/app/AlertDialog.java` | rc=1（缺 `android.icu.text`/`org.xmlpull.v1`/`dalvik.system` 等依赖 jar，裸 javac 不带 meson deps，非本补丁问题） |
| 构建 | 在干净树按既有选项 `meson setup build`（PKG_CONFIG_PATH 指既有 art 前缀，-Dasm*/getopt* 指既有 atl-java-tools），然后 `ninja -C build` | setup rc=0；首轮 ninja 在 `[23/144] api-impl.jar` 处 `dx: can't find dx.jar`（缺 `LD_LIBRARY_PATH`，环境问题）；补 `LD_LIBRARY_PATH` 后末轮 **rc=0，119/119，0 FAILED** |
| 产物检查 | `unzip build/src/api-impl/hax.jar 'android/app/AlertDialog$Builder.class'` + `javap -p` | 含 `public android.app.AlertDialog$Builder setOnDismissListener(android.content.DialogInterface$OnDismissListener)` |
| redline 扫描 | 手工按 `redline-check.py` 同款产品/机型三词 regexp 扫 5 个新/改文件（patch、COMMIT-MESSAGE、MR-DESCRIPTION、SENT、README）及本报告 | 0 命中 |
| 仓内红线棘轮 | `python3 atl/scripts/tools/redline-check.py` | rc=0，`REDLINE OK: 76 files / 186 hits <= frozen baseline` |

## 2. 投前查重与通道/频率现查

查重（`curl` GitLab API `/projects/23475119/search`，`state=all`，全历史，issue + merge_request 两边；原始 JSON 见
`device/out/atl-upstream-send-alertdialog-20261222/dedup*.json` 与 `branches.json`）：

| 关键词 | issues | MRs |
|---|---|---|
| `setOnDismissListener` | 0 | 1 = **`!379`**（我方自己的 WebChromeClient JS 对话框 MR） |
| `OnDismissListener` | 0 | 1 = **`!379`** |
| `AlertDialog.Builder` | 0 | 1 = **`!379`** |
| `dismiss` | 0 | 1 = **`!379`** |
| `AlertDialog` | 0 | 4 = `!379`、`!303`（异常清理审计）、`!256`（AlertDialog fixes，已 merged）、`!9`（Implement android.app.AlertDialog，已 merged） |
| `Dialog` | 1 = `#100`（JNI 异常未清，无关） | 22（均无本缺方法，除 `!379` 提及） |

- 分支扫描 `/projects/23475119/repository/branches` 8 条：无 `setOnDismissListener`/alertdialog 同题分支。
- 结论：**唯一命中是我方 `!379`**（主题 = WebChromeClient JS 对话框回调；其描述仅把 `AlertDialog.Builder.setOnDismissListener`
  写成独立缺口，本 MR 正是实现该缺口）⇒ **无同题件，不停止**；gate 用 `--attach-decision "new: ..."` 记录（U4 WARN）。
- 通道（10:50Z API）：`archived=false`、`issues_enabled=true`、`merge_requests_enabled=true`。
- 频率：见 §0；原始聚合 `device/out/atl-upstream-send-alertdialog-20261222/flood.json`（`prs_24h=1` 为当日已投 `!379`）。

## 3. 门禁调用与 receipt

```
upstream-gate check --channel gitlab --kind mr \
  --repo android_translation_layer/android_translation_layer \
  --draft atl/patches/atl-alertdialog-dismiss-20261222/MR-DESCRIPTION.md \
  --placement "api-impl: AlertDialog.Builder listener in src/api-impl/android/app/AlertDialog.java" \
  --motivation "apps building AlertDialog with setOnDismissListener hit NoSuchMethodError after WebChromeClient dialog callback" \
  --reuse "existing AlertDialog.Builder-owned AlertDialog and Dialog.setOnDismissListener" \
  --env "ATL master 2db81583224fa23503ef38ada9dcc25340a5652a, host x86-64 Linux, vscreen profile" \
  --repro "run Accelerrace org.asafonov.accelerace 0.12 (sha256 fe705a15...) with ATL_UGLY_ENABLE_WEBVIEW=1; after onJsConfirm the app calls AlertDialog.Builder.setOnDismissListener" \
  --changes "add AlertDialog.Builder.setOnDismissListener forwarding to Dialog.setOnDismissListener (1 file, +6/-0)" \
  --topic-count 1 --files-changed 1 --reviewed-by "Qianhui Xu" \
  --dedup-evidence .../dedup.json --channel-evidence .../probe.json --flood-evidence .../flood.json \
  --attach-decision "new: only hit is own earlier MR !379 (different topic); it explicitly leaves this method as a separate gap" \
  --receipt-file device/out/atl-upstream-send-alertdialog-20261222/receipt.json
```

- 无 SOB 先跑：**rc=1，FAIL=1 WARN=1**（唯一 FAIL = U10 缺 Signed-off-by）；receipt `.../receipt-nosob.json`。
- MR 描述尾加 `Signed-off-by:` 后重跑：**rc=0，PASS=20 WARN=1 FAIL=0 SKIP=0**；receipt `.../receipt.json`、`.../latest.json`。
- 描述本地 = **982 字符（strip）/ 983 字符（含尾换行）/ 12 行**（≤1200 / ≤30），含 `Assisted-by:` 与 `Signed-off-by:`，
  无产品/机型词；不含 commit 内 AI trailer（commit 保持干净）。

## 4. 实投与投后回读

- push：`git push git@gitlab.com:xiaquwan1001/android_translation_layer.git feat/alertdialog-builder-setondismiss` → `[new branch]`，rc=0。
- 建 MR：`POST /projects/89936235/merge_requests`（`target_project_id=23475119`、`target_branch=master`）→ HTTP **201**，iid **383**；
  响应存 `device/out/atl-upstream-send-alertdialog-20261222/MR-CREATE.json`。

| 项 | 回读值（`device/out/atl-upstream-send-alertdialog-20261222/mr383.json`） |
|---|---|
| iid / URL | 383 / https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/383 |
| 标题 | `Draft: api-impl: add AlertDialog.Builder.setOnDismissListener` |
| state / draft | `opened` / `true`（`work_in_progress=true`） |
| sha / base | `2bde3cc05ea496cc79d446d3d9504d1856914a83` / `2db81583224fa23503ef38ada9dcc25340a5652a` |
| 合并态 | `merge_status=can_be_merged`、`detailed_merge_status=draft_status`、`has_conflicts=false`、`blocking_discussions_resolved=true` |
| 改动 | `changes_count=1`（`src/api-impl/android/app/AlertDialog.java`，`@@ -151,6 +151,12 @@`，+6） |
| 描述 | 远端 strip 后与本地 strip 逐字节相等（982 B = 982 B）；`notes=0` |
| CI | pipeline `3232906153` = **success**（job `lint` `19214453464` success） |

## 5. 落盘清单

- `atl/patches/atl-alertdialog-dismiss-20261222/upstream/0001-alertdialog-builder-setondismiss.patch`（新）
- `atl/patches/atl-alertdialog-dismiss-20261222/{COMMIT-MESSAGE.txt,MR-DESCRIPTION.md,SENT.md}`（新）
- `atl/patches/atl-alertdialog-dismiss-20261222/README.md`（改为已投 Draft MR `!383`；去掉「同仓每轮≤1条」旧说法）
- 本报告（新）
- 证据目录 `device/out/atl-upstream-send-alertdialog-20261222/`（未跟踪）：`work/`、`MR-CREATE.json`、`mr383.json`、
  `mr383-changes.json`、`receipt.json`、`receipt-nosob.json`、`latest.json`、`dedup*.json`、`branches.json`、
  `probe.json`、`flood.json`、`pipelines.json`、`pipeline-3232906153*.json`
- 未改 `AGENTS.md`、未改 `phosh/`、未改 `TRAJECTORY.md`、未碰 `atl-webview-dialogs-20261221/**`；主仓未 `git add`/`git commit`。

## 6. 下一动作

等维护者评审 `!383`（保持 Draft）；不重复投同题；若 `!379` 与本件同改 `AlertDialog`/`WebView` 相关面需协调可由维护者决定。
