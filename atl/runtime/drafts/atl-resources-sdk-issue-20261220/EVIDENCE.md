# EVIDENCE — `resources-sdk-from-targetSdk` 上游口径 issue 备料（2026-12-20）

> 性质：**备料，未外发**（未创建 issue/MR、未评论、未 push、未发邮件、未碰设备）。
> 本目录只含 `DRAFT.md`（可粘贴英文正文）与本文件；投递记录待外发门批准并实际投递后再建 `SENT.md`。
> 上游对象：`android_translation_layer/android_translation_layer`（GitLab project 23475119）。
> 上游基线现查：`master` = `2db81583224fa23503ef38ada9dcc25340a5652a`（committed `2026-12-12T14:56:45Z`，2026-12-20 只读查询未漂移）。

## 1. 上游源码锚点（只读现取，`ref=master`）

| 文件:行 | 事实 |
|---|---|
| `src/api-impl/android/os/Build.java:134-138` | `SDK_INT_tmp = EarlyPackageParser.parseMinSdkInt(mainApk, SDK_INT_tmp);` |
| `src/api-impl/android/os/Build.java:144` | `/* !!! forcing a RESOURCES_SDK_INT value different from SDK_INT can cause issues, including crashes */` |
| `src/api-impl/android/os/Build.java:148` | `RESOURCES_SDK_INT = (RESOURCES_SDK_INT_str != null) ? … : SDK_INT_tmp;` |
| `src/api-impl/android/atl/EarlyPackageParser.java:23-51` | 只有 `parseMinSdkInt(File apk, int def)`（`minSdkVersion`，`:40`）；无 `parseTargetSdkInt` |
| `src/api-impl/android/content/res/AssetManager.java:130,162` | `init(android.os.Build.VERSION.RESOURCES_SDK_INT);` |
| `src/api-impl-jni/android_content_res_AssetManager.c:139-145` | `Java_android_content_res_AssetManager_init(env, this, jint sdk_version)` → `.sdkVersion = sdk_version` |

本地补丁（不随 issue 发送，只作为方向说明）：`patches-userland/atl-r74-20261210/0002-resources-sdk-from-targetSdk.patch`
（`Build.java`：`RESOURCES_SDK_INT` 默认取 `max(minSdk, targetSdkVersion)`，`SDK_INT` 保持 minSdk；
`EarlyPackageParser`：抽出 `parseUsesSdkInt(apk, attribute, def)` + 新增 `parseTargetSdkInt()`）。

## 2. 真实 APK 读数（来自 r74 已落盘报告，本轮未重跑 APK）

来源：`reports/atl-gap-r74-20261210.md` §2–§3；原始证据目录 `out/atl-r74/`（本仓当前工作区未检出该目录，读数逐字引用报告）。
APK：`views_widgets_samples_flower_finder`（ATL test APK 语料）。

APK 侧（r74 §2.1）：

```
aapt2 dump badging   => minSdkVersion:'21' targetSdkVersion:'30'
aapt2 dump resources => resource 0x7f07009a drawable/rose → (v24) (file) res/drawable-v24/rose.png type=PNG
```

before / after（同一前缀只差一个 dex jar，A→C 只换 `api-impl.jar`；`atl_args=none`）：

```
# before (r71 前缀，无 r74 补丁)
stage=5-window
attribution=ran_ok
counters=java=0 native=0 gl=0 vulkan=0 webview=0 service=3 lifecycle=2 signal=1
atl_rc=134 inner_rc=134 window_hit=1
window.png: 960x540 colors=1
关键异常：android.content.res.Resources$NotFoundException: Resource ID #0x7f07009a（×8）
          JNI DETECTED ERROR … GetObjectClass called with pending exception
          Fatal signal 6 (SIGABRT), code -6 (SI_TKILL)

# after (r74 前缀，含 0001 + 0002 补丁)
stage=5-window
attribution=ran_ok
counters=java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0
atl_rc=124 inner_rc=124 window_hit=1
window.png: 960x540 colors=619
关键异常：0 条（Resources$NotFound / NoSuchMethodError / Fatal signal / Pending exception 全 0）
```

复现命令（逐字口径见 r74 §3.2；`<ATL_TEST_APKS>` 为语料 APK 目录占位，避免写本机路径）：

```bash
# before
ATL_PREFIX=~/.local/atl-r71 ATL_P2_OUT=out/atl-r74/before \
  scripts/atl-sandbox.sh --run <ATL_TEST_APKS>/views_widgets_samples_flower_finder.apk -t 60
# after
ATL_PREFIX=~/.local/atl-r74 ATL_P2_OUT=out/atl-r74/after \
  scripts/atl-sandbox.sh --run <ATL_TEST_APKS>/views_widgets_samples_flower_finder.apk -t 60
# 判别实验（B 档：只用上游自带 --sdk-int 旋钮，不改前缀）
ATL_PREFIX=~/.local/atl-r71 ATL_P2_OUT=out/atl-r74/diag-sdk30 \
  scripts/atl-sandbox.sh --run <ATL_TEST_APKS>/views_widgets_samples_flower_finder.apk -t 60 \
  --atl-arg --sdk-int --atl-arg 30
```

## 3. 查重（`state=all`，全历史；2026-12-20T06:30–06:32Z）

凭据：只从既有本机配置现读只读 token（subshell `source`），**未打印、未落盘**；
全量 JSON 仅落临时目录，不入本仓。接口：

- `GET /projects/23475119/issues?state=all&per_page=100&order_by=created_at&sort=asc&page=1..2`
- `GET /projects/23475119/merge_requests?state=all&per_page=100&order_by=created_at&sort=asc&page=1..4`
- `GET /projects/23475119/repository/branches?per_page=100&page=1`

分母（无缺号）：

| 面 | 分母 | iid 范围 |
|---|---|---|
| issues | **130** | 1..130（无缺号） |
| merge_requests | **377** | 1..377（无缺号） |
| branches | **8** | — |

本地 grep（大小写不敏感，匹配 title + description）：

| 关键词 | issues | MRs | 命中明细 |
|---|---|---|---|
| `RESOURCES_SDK_INT` | **0** | **0** | — |
| `targetSdk` | **0** | **0** | — |
| `Resources\$NotFound` | 2 | 2 | issues `#105`(opened)、`#107`(opened)；MRs `!303`(closed)、`!376`(opened) |
| `Build\.java` | 1 | 0 | issue `#44`(closed, "SDK Version Too Low") |
| `resource qualifier` / `qualifier` | **0** | 1 | MR `!376`(opened) —— 仅作为修完 Fragment 后的「下一处无关墙」提及 |
| `minSdk` | 0 | 2 | MR `!277`(merged)、`!324`(merged) —— 无关上下文 |
| `drawable-v` / `drawable-v24` | **0** | **0** | — |
| `parseTargetSdk` | **0** | **0** | — |
| `sdkVersion` | **0** | **0** | — |
| `SDK_INT`（邻域词） | 3 | 7 | issues `#44`(closed)、`#94`(closed)、`#95`(opened)；MRs `!86 !155 !242 !247 !293 !324 !341` |
| 分支名（全部关键词） | — | — | **0** |

命中判读：

- `#44`（closed，"SDK Version Too Low"）：问为什么 `SDK_INT` 设成 GINGERBREAD、如何支持更高 API 的 APK —— 是 `SDK_INT` 口径的旧讨论，**不是** `RESOURCES_SDK_INT` / `-vNN` 资源限定符匹配问题；不等同同题。
- `#105`（JNI `ExceptionDescribe` 未 `ExceptionClear` 审计）与 `#107`（WhatsApp theme/style 属性解析）虽日志含 `Resources$NotFoundException`，但机制分别是 pending-exception 放大与主题属性解析失败，**不是** `ResTable_config` 的 `sdkVersion` 匹配。
- `!303`（JNI 异常清理）同 `#105`；`!376`（Fragment `onActivityCreated` 延后）仅在描述里提到「之后卡在资源限定符」，与本 issue 同属下一墙但未修。
- `!277`/`!324` 提到 `minSdk` 但无关。
- 分支名 0 命中。

结论：**无同题 issue / MR / 分支**；按 `upstream-pr-etiquette` §1.6，记录 `new:` 路线（不贴入 `#44` 或 `#105/#107`）。
（待审核点：是否在 issue 正文里加一句「已读 #44」以显式呼应，当前正文为长度硬线未加；见报告。）

## 4. 贡献要求与长度/风格门

- 上游根树现查（`repository/tree?ref=master`，15 项）：
  `doc hacks protocol res src tools .gitignore .gitlab-ci.yml LICENSE.txt README.md extern_upcalls.txt meson.build meson.options screenshot.png screenshot_2.png`
  ⇒ **无 `CONTRIBUTING*`、无 `.gitlab/` 模板目录**。
- `.gitlab-ci.yml` 现查：`lint`（clang-format dry-run）只对 `merge_request_event` 跑；issue 无 CI 要求。
- `README.md` §Contribute（历史已逐字读过，r104/r116 落盘）：以「真实失败点 → 补桩/修」为工作流；issue 提问口径符合该流程。
- commit 惯例：上游最近 20 条 `Signed-off-by` 计数 0（r104/r116 现查）⇒ 将来投补丁不加 SOB；本 issue 无 commit。
- 正文形态（`DRAFT.md` 的 `PASTE-BEGIN`…`PASTE-END`，逐字与本文件外的 `/tmp/issue-body.md` 一致）：
  - **12 行 / 1196 字符**（`upstream-pr-etiquette` 硬线 ≤30 行 / ≤1200 字符；`upstream-gate` gitlab issue 软线 1600 字符）。
  - 单一主题（只问口径）；无 markdown 表格、无 `###`/`####`、无 emoji、无模板小节、无 AI 腔词。
  - 含 AI 辅助披露行：`Assisted-by: pi coding agent (LLM); reviewed and edited by the author.`（human in the loop：作者校对/编辑；coding agent = pi）。
  - 证据锚点：`Build.java:134-153`、`Build.java:144`、`AssetManager.java:130`、`android_content_res_AssetManager.c:139-145`、`0x7f07009a`、真实 APK before/after 数字。
  - 无本机路径、无机型/平台词。
- 统一门禁（`upstream-gate check --no-receipt`，草案 = 粘贴正文，非发送）：
  - **rc=0，FAIL=0，WARN=4，SKIP=0**
  - WARN 逐条：`U4` 查重有 7 条邻域命中→已给 `new:` 说明（Gate 对「另起一线」给 WARN）；`U10` 无 `Signed-off-by`（ATL 不要求 DCO）；`U12` 未给 `--flood-evidence`（issue 仅 WARN）；`U15` 未给 `--reviewed-by`（独立审核尚未完成，故意留待审核后填）。

## 5. 本轮边界

- 未外发：未投 issue/MR、未评论、未 push、未发邮件；未碰设备；未重跑 APK；未改既有文件。
- 只新增本目录两个文件与 `reports/atl-resources-sdk-draft-20261220.md`。
- 草案自查：`DRAFT.md` 对本机路径/机型词 grep 命中 0（命令见报告）。
