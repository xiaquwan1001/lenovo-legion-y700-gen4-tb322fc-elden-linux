# SENT — ATL MR !379 `api-impl: implement WebChromeClient JavaScript dialog callbacks`（Draft，2026-12-22，r135 更新 + reviewer 修红）

- **MR**：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/379
- **iid**：379 · **state** opened · **draft** **true**（title `Draft: api-impl: implement WebChromeClient JavaScript dialog callbacks`；闭环前保持 Draft）
- **源分支**：`feat/webview-js-dialogs`（fork `xiaquwan1001` 89936235 → upstream 23475119，SSH 推送）
- **提交（2 枚，父链 = 上游 master `2db81583224fa23503ef38ada9dcc25340a5652a`）**：
  1. `07439a33aa700779f83f958cf4e6b92d128f303c` — `api-impl: implement WebChromeClient JavaScript dialog callbacks`（r134 首投）
  2. `59d0b28edb5ee51ec2507857ef5208da93a69d13` — `api-impl: wait for asynchronous JsResult in script dialogs`
     （r135 增补；**reviewer 发现 P0 重复 `native_runMainLoop` 声明后已 amend 修复**——现仅末尾 natives 区一处声明）
  - 累计 `2db8158..59d0b28`：**6 文件 +178/−1**（`changes_count=6`）
- **CI**：pipeline **3231549238**（fork 89936235，sha `59d0b28e…`）= **success**；前序 3231519558/3231218213 均 success
  （注意：CI 唯一 job `lint` 只跑 clang-format，抓不到 Java 编译错——reviewer 的 P0 由本地 `meson+ninja` 复核补获）
- **master 构建实证**：reviewer 修红后，`/tmp/atl-master-src` 为**基于 pristine `2db81583` 干净树 `git am` 0001+0002 后的树**
  （**不是** pristine 干净树；与该 MR HEAD `59d0b28e` 树只差构建重生成的 `generated_headers`），在其上跑
  `meson setup + ninja` = **144/144 rc=0**（日志 `/tmp/atl-master-build.log`；含 `api-impl.jar` 生成）。
- **描述**：本地 `MR-DESCRIPTION.md` **1195 字节**（内容 1194 字符 ≤1200）；远端回读 `description` strip 后逐字节相等；
  含 `Assisted-by: pi coding agent (LLM)` + `Signed-off-by:`；已按 reviewer P1/P2 修正 arm64/x86 证据表述、旧臂 abort、未处理对话框取舍说明。
- **reviewer 二复**：`atl-mr379-rereview` 结论 **OK with notes（不阻断）**；P0 实证清除（远端 raw/干净树 git am 同 tree/`javac` 正反例/`meson+ninja` 144/144）、描述与状态/CI/门禁全对齐。
- **门禁（r135 最终草稿）**：`upstream-gate check --channel gitlab --kind mr --repo android_translation_layer/android_translation_layer`
  ⇒ **rc=0，PASS 21 / FAIL 0 / WARN 0 / SKIP 0**；receipt `device/out/atl-upstream-send-r135-20261222/20261222T051155Z-gitlab-mr.json`
  （`latest.json`；绑定最终描述 sha，TTL 4h）；`upstream-gate verify` reviewer 复核 rc=0。
- **查重**（2026-12-22 02:36Z，沿用 r134 证据 `/tmp/ug-dedup-atl.json`）：`state=all` issues+MRs+branches 0 命中；
  仅第三方 `!359`（JS 接口/evaluateJavascript/console，无对话框面，合并后需 rebase）。
- **r135 增补证据**：x86 同源构建 + P0 本地补丁点击 OK 后 16 s 内第二次弹窗（confirm→reload，
  `device/out/atl-webview-dialogs-20261222-x86/run3-clean-atl.log`）；arm64 平板 headless weston 弹窗/无 abort/30 s 超时
  （`atl/reports/atl-arm64-accelerace-real-apk-20261222.md`、`device/out/atl-arm64-20261222/arm4-atl.log`）。
- **reviewer**：`atl-mr379-reviewer` run `cdc9f00e-399e-4b1d-9e87-c75b9dd554b0` 首轮 FAIL（P0×1、should-fix×3、nit×5）；
  P0/P1 已修（重复声明删除、描述修正、master 构建补齐）；不得解除 Draft，待维护者评审。
- **未并入 !379 的相邻缺口**（同仓每轮≤1 条，另轮 MR）：`AlertDialog.Builder.setOnDismissListener`（P0，
  `atl/patches/atl-alertdialog-dismiss-20261222/`）、`WebViewClient` API 对齐（P2，`atl/patches/atl-webview-client-r135-20261222/`，缺独立 after 证据）。
- **报备**：`atl/reports/atl-upstream-send-r134-20261222.md`（首投记录，sha/描述为历史值，现以本文件为准）、
  `atl/reports/atl-arm64-accelerace-real-apk-20261222.md`、`atl/reports/worker-atl-accelerace-closure-20261222.md`
