# atl-open-mrs-rework-20261226 — ATL 8 个 open MR 本地整改（只读复核 + 本地改稿）

> 主题：`android_translation_layer/android_translation_layer` 我方 open MR
> `!368 !369 !373 !374 !375 !376 !379 !383`。
> 依据：`upstream/reports/inflight-mr-audit-20261226/lane-b-gitlab-other.md` §3.2–3.9。
> 授权边界：**只做本地整改**（`/tmp/atl-rework-20261226/` 分支 + `atl/drafts/atl-open-mrs-rework-20261226/`），
> **未执行任何外发**（不 push、不改 MR 描述/标题/draft、不发评论、不 resolve 线程、不删附件、不写设备）。
> 仓内只写 `atl/`；未改 `upstream/versions/upstream-watch.tsv`；未在仓根 `git add/commit`。
> 阶段二（2026-12-26T04:25Z）：已按设备报告 `device/reports/device-tests-atl-gtk-misc-20261226.md` 将 `!383` 真机证据/边界
> 回填到 `!383`/`!379` 描述与本目录草稿、重跑 gate preflight（receipt TTL→`2026-12-26T08:25Z`）；仍未执行任何外发。

## 0. 结论（数字）

- **8 个 MR 全部只读复核**（2026-12-26 API 快照 `atl/drafts/atl-open-mrs-rework-20261226/evidence/`）：
  live 状态 = `!368 !369 !373 !374 !375 !376` opened/非 Draft/`mergeable`，
  `!379 !383` opened/**Draft**/`draft_status`。
- **本地整改 6 件**：`!383`（删调试 `System.out.println`，代码 +6→**+5/−0**）、`!373`（线程 resolve 备料 + 描述改稿）、
  `!374` `!375` `!376` `!379`（commit message 短文化建议稿 + 干净分支补丁）；`!379` 另出描述改稿。
- **无需整改 3 件**：`!368` `!369` `!376`（审计无风险；`!376` 只备了可选文案稿）。
- **干净分支构建 6/6**：`meson setup` rc=0、`ninja` **rc=0，144/144，0 FAILED**；
  `clang-format 22.1.0-rc3 -Werror --dry-run` 全改文件 **rc=0**。
- **`!383` 删 println 后**：`javap -c` 证实 `setOnDismissListener` 只调 `dialog.setOnDismissListener`，无 `System.out.println`。
- **`!383` 真机（2026-12-26，`device/reports/device-tests-atl-gtk-misc-20261226.md` §2）**：删 println 后的 +5/−0 rework jar
  `0312a976…` 在 arm64 设备（TB322FC/elden、headless weston）**dialog-path PASS**（`onJsConfirm` → `setMessage` →
  `setPositiveButton`/`setNegativeButton` → `showing the Dialog` → `Dialog.onCreate`；0 `NoSuchMethodError` /
  0 `JNI DETECTED ERROR` / 0 SIGABRT / 0 SIGSEGV；dex vs 设备 stock 仅 builder 代码体 13→6 code units，
  1704 类 / 41523 方法签名一致；stock 对照臂复现调用点）；**listener 点击（dismiss）回调闭环未证实**；
  设备已恢复 stock `f5f765df…` 且无残留。
- **gate preflight 3/3 rc=0**（2026-12-26T04:25Z 重跑，TTL→`2026-12-26T08:25Z`）：`!383` PASS 21/WARN 0；
  `!379` PASS 21/WARN 0；`!373` PASS 20/WARN 1（U7 长度）；回帖草稿 2/2 rc=0（`!375`、`!374`，未重跑）。
  receipt 在 `atl/drafts/atl-open-mrs-rework-20261226/mr*/gate-*.json`。
- **待放行外发 0 执行**：push ×5、描述 PUT ×3、resolve ×3、回帖 POST ×3（均可选/待确认）、转 ready ×1，
  全部列在 `atl/drafts/atl-open-mrs-rework-20261226/OUTBOUND-COMMANDS.md` 并标 **待放行**。

## 1. 逐 MR 处理

| MR | live | 审计命中 | 本地整改（已做） | 干净分支 / 补丁 | 待放行外发 | 状态 |
|---|---|---|---|---|---|---|
| `!368` | `a8abcf5d` 非 Draft | 无 | 只读复核（2 commit 各 7 行/1 段，无未 resolve 线程） | — | 无 | 无风险 |
| `!369` | `e1de0b74` 非 Draft | 无 | 只读复核（1 commit 9 行/1 段，只有 1 条我方 system note） | — | 无 | 无风险 |
| `!373` | `c123b762` 非 Draft | R3：3 resolvable 线程未 resolve + 描述含本机路径/表格 | resolve 2 条 discussion 的命令 + 可选短回帖（`mr373/thread-replies.md`）；描述改稿 12 行/1315 字符（去本机路径、去表格） | `mr373`（1 file +10/−1，build 144/144，clang-format rc=0） | resolve 2 discussion；可选 `PUT description` | 线程未 resolve（待放行） |
| `!374` | `df703178` 非 Draft | R3：commit 仍 10 行/2 段，口径无回执；R2 观察两 API 桩同 MR | message 建议稿（subject+2 行+`Closes #130`，≤71 列）；可选回帖草稿 | `mr374`（2 files +6，build 144/144） | 人工逐字确认 → force-push；可选回帖 | **未证实**（维护者口径） |
| `!375` | `e3c7efba` 非 Draft | R3 硬：冗长 + 「must be fully human-written」，线程未 resolve | message 建议稿（subject+3 行+`Closes #129`）；回帖草稿（含 `XR_ERROR_FUNCTION_UNSUPPORTED` 提问）；resolve 命令 | `mr375`（1 file +14，build 144/144） | 人工逐字重写 → force-push → 回帖 → resolve | **未证实**（维护者口径） |
| `!376` | `184d2a7a` 非 Draft | 无硬命中（弱 R3 观察：message 9 行/2 段） | 复核记录 + 可选 message 建议稿（subject+3 行） | `mr376`（2 files +5/−1，build 144/144） | 仅在作者决定改 message 时 push；无评论可回 | 无风险 |
| `!379` | `6f34527d` **Draft** | R3：两 commit 12/14 行且晚于 12-18 口径；R5：主线程嵌套 `GMainLoop` 30 s 未获口径、真机只到超时不点击、与 `!383` 未互链 | 两条 message 建议稿（≤4 行/≤3 行）；描述改稿 14 行/1195 字符（**显式提问 nested GMainLoop + 引 `!377`**、**标真机点击闭环未证实**、**记 `!383` 已获 arm64 真机 dialog-path 证据**、**补 `!383` 互链**）；可选短评论 | `mr379` 两枚 commit（6 files +306/−1，与 live 一致，build 144/144） | 人工逐字确认两 message → force-push → `PUT description` →（可选）评论；**保持 Draft** | 设计 **未证实**；真机点击 **未上机/未证实**（`!383` dialog-path 已 PASS） |
| `!383` | `2bde3cc0` **Draft** | R3+R4+R5+R2：夹带 `AlertDialog.java:155` println 且当验证证据、commit 14 行/3 段、描述不像描述、Draft 就绪度不符 | **删 println**（+6→+5）；message 建议稿（subject+3 行）；描述改稿 12 行/1198 字符（Problem/Fix/Verification/Related `!379`，Verification 写 **arm64 device dialog-path PASS**、**listener 点击回调未证实**） | `mr383-20261226`（1 file **+5/−0**，build 144/144，javap 无 println；arm64 真机 dialog-path PASS） | 人工逐字确认 → force-push → `PUT description`；**是否转 ready** 见 §3 | **真机 dialog-path PASS**（dismiss listener 点击闭环未证实） |

### 1.1 关键改稿要点

- **`!383` 代码**：`AlertDialog.Builder.setOnDismissListener` 只保留 `dialog.setOnDismissListener(onDismissListener); return this;`；
  删掉 155 行 `System.out.println("AlertDialog.Builder setOnDismissListener called")`。
  该 println 正是原描述里「Patched run: "setOnDismissListener called"」的来源 ⇒ 该证据作废，描述改稿不再用它。
- **`!383` 描述**：`Problem / Fix / Verification / Related: found while validating !379; this MR does not depend on !379.`；
  Verification 写 arm64 真机 dialog-path PASS（`Dialog.show`/`Dialog.onCreate`、0 异常、dex 仅 builder 代码体 13→6 code units）、
  `Listener callback on click is not verified on device`；保留 `Assisted-by: pi coding agent (LLM)` + `Signed-off-by:`（gate U9/U10）。
- **`!379` 描述**：新增 `Question: is a main-thread nested GMainLoop acceptable here? !377 was closed after the same pattern was called dangerous.`；
  `Verification` 明写 arm64 headless 只到 `reach Dialog.show/Dialog.onCreate without abort, then time out unclicked`，
  `!383 now has arm64 device evidence for it, but click-to-JS-reply is NOT verified on device`；
  `!383` 互链（`missing AlertDialog.Builder.setOnDismissListener (!383)` + `With !383 applied...`）。
- **`!373` 描述**：删 `out/atl-offset-size-20261214/` 本机路径与 markdown 表格，改 Problem/Fix/Verification 叙述。
- **commit message 建议稿（`!374 !375 !376 !379 !383`）**：全部 subject ≤72 列、正文 ≤1 短段 ≤4 行、≤72 列。
  **均由 agent 起草，按 Mis012 12-18「commit messages must be fully human-written」，须作者人工逐字复核/重写后才可 push**（人工门）。
- **`!373`/`!375` 线程**：只给 resolve API 命令 + 可选短回帖；不再刷长回帖（`!373` 我方 `4526598676` 已回「Applied your simplification」）。

## 2. 验证（本机 2026-12-26，全部 `atl/` 之外只读/临时目录）

| 项 | 命令 / 依据 | 结果 |
|---|---|---|
| 分支基线 | `/tmp/atl-rework-20261226/base` clone 自 `device/out/atl-r96/upstream-src/android_translation_layer`，检出于 upstream master `2db81583` | clean |
| 补丁可应用 | 6 件补丁在 pristine `2db81583` 上 `git am` | 6/6 rc=0（`mr383/mr374/mr375/mr376/mr379(×2)`） |
| diff 与 live 对齐 | 各分支 `git diff --stat 2db81583` | `!373` 1f+10−1、`!374` 2f+6、`!375` 1f+14、`!376` 2f+5−1、`!379` 6f+306−1（与 live API `changes` 一致）；`!383` 1f**+5−0** |
| 构建 | `meson setup build-<br>` + `ninja -C build-<br>`（依赖前缀 `atl/external/projects/armlinux-atl/out/atl-webview-dialogs-20261221/prefix`，pc 改写新路径） | 6/6 setup rc=0、ninja **rc=0 / 144/144 / 0 FAILED** |
| 格式 | `clang-format 22.1.0-rc3 -Werror --dry-run` 各分支改文件 | 6/6 rc=0（`!383` 1、`!373` 1、`!374` 2、`!375` 1、`!376` 2、`!379` 6 文件） |
| `!383` 字节码 | `javap -p` / `javap -c -p android/app/AlertDialog$Builder.class` | 方法存在；字节码只有 `getfield dialog`→`invokevirtual AlertDialog.setOnDismissListener`→`areturn`，**无 println** |
| `!383` 真机（设备侧） | `device/reports/device-tests-atl-gtk-misc-20261226.md` §2；佐证 `device/reports/artifacts/device-tests-atl-gtk-misc-20261226/` | **arm64 device dialog-path PASS**（rework jar `0312a976…`；`showing the Dialog` + `Dialog.onCreate`，0 `NoSuchMethodError`/0 SIGABRT/0 SIGSEGV；stock 对照臂复现调用点；dex 仅 builder 代码体 13→6 code units）；设备已恢复 stock `f5f765df…` |
| gate preflight（04:25Z 重跑） | `upstream-gate check --channel gitlab --kind mr` ×3（`!383`/`!379`/`!373` 描述改稿） | 3/3 **rc=0**（`!383` PASS21/WARN0；`!379` PASS21/WARN0；`!373` PASS20/WARN1 U7 1315>1200）；TTL→`2026-12-26T08:25Z` |
| gate 回帖预检 | `--kind reply` ×2（`!375`/`!374` thread-reply） | 2/2 **rc=0**（仅 WARN） |

构建日志：`/tmp/atl-rework-20261226/full-<branch>-{setup,ninja}.log`；gate 复跑命令见
`atl/drafts/atl-open-mrs-rework-20261226/GATE-PREFLIGHT.md`（receipt TTL 4h，外发前须重跑）。
**本轮没有跑单测**（上游 ATL 无单测；CI 仅 `lint`=clang-format）；`!373` 的 AOSP 探针（3030 色）与 `!379` 探针读数为历史记录，本轮未重跑。

## 3. 待放行外发（**未执行**）

完整精确命令：`atl/drafts/atl-open-mrs-rework-20261226/OUTBOUND-COMMANDS.md`。

1. `!383`：人工确认 message → 重建 `feat/alertdialog-builder-setondismiss` → `--force-with-lease` push →
   `PUT /merge_requests/383` 换描述。
   **是否转 non-Draft（建议，不执行）**：**可以转 ready**（+5/−0 功能、`meson+ninja` 144/144、`javap` 已证、
   arm64 真机 dialog-path PASS、master 未漂移），前提是作者接受「dismiss-listener 点击回调闭环未在真机证实」的边界
   （描述已明写）；若想等 `!379` 一起，则保留 Draft（描述已写 `Related ... !379`）。
   转 ready 命令（`title` 去 `Draft: `）列在 §1，未执行。
2. `!373`：resolve 两条 discussion（`5757f6e9…`、`c77471c4…`，共 3 条 note）；可选 `PUT description`。
3. `!374` / `!376`：人工确认 message → `--force-with-lease` push；`!374` 可选回帖。
4. `!375`：人工逐字重写 message → push → 回帖（`thread-reply.md`）→ resolve `77d57c9d…`。
5. `!379`：人工逐字确认两 message → 重建两枚 commit → push → `PUT description` →（可选）短评论；**保持 Draft**。
6. `!368` / `!369`：**不动**（无风险，无动作）。

外发前置人工门：① commit message/回帖由作者**人工逐字**确认（Mis012 12-18 口径）；② 刷新 dedup/probe/flood 证据
（当前 `/tmp/ug-*.json` 为 2026-12-22 快照）；③ 重跑 gate preflight 刷新 TTL。

## 4. 上机风险与未证实项

**已上机**
- `!383` 删 println 后的 +5/−0 树：arm64 设备（TB322FC/elden，headless weston）**dialog-path PASS**
  （证据 `device/reports/device-tests-atl-gtk-misc-20261226.md` §2；设备已恢复 stock `f5f765df…`、无残留）。

**未上机**
- `!383` 的 dismiss-listener 点击回调闭环（headless weston 无输入注入；
  上一轮/旧读数来自含 println 的 +6 二进制已作废）；
- `!373` 解码探针在 arm64 上；`!374`/`!376`/`!375` 行为改动在真机上；`!379` 真机「弹窗→点击→JS 回值」闭环。

**未证实**
- `!379` 设计：维护者是否接受主线程嵌套 `GMainLoop` 30 s 等待（同类 `!377` 已因「危险」被否）——描述里已显式提问，**未证实**；
- `!379` 真机：arm64 只证到「弹窗出现、**超时未点击**」，点击闭环**未证实**；x86 点击确认依赖 `!383`；
  `!383` 已获真机 dialog-path 证据，但不等于 `!379` 点击闭环已证；
  `ATL_UGLY_ENABLE_WEBVIEW` 未设走 WebKit 默认 dialog 是否合维护者预期；
- `!379`/`!383`/`!374`/`!375` 新文案是否符合「fully human-written」口径：**未证实**（无回执，且本轮草稿是 agent 文案，须作者改写）；
- `!373` 简化后是否被 julianwi/Mis012 接受；`!373` 描述改稿后 U7 WARN（1315>1200 软线）**未解**（可选再压缩）；
- `!383` 真机：`Dialog` 内部 `mDismissListener` 是否被赋值只能按代码路径 + 无异常到达 `Dialog.show()` 推断，无独立运行时读数。
- 其他主题未上机（不属 ATL，仅指针）：GTK !10837 与 droid-juicer !46 均**未上机/未证实**（见同一设备报告 §3/§4：
  设备无 patched `libgtk-4.so` 可部署、无 droid-juicer 可执行面且 unit masked）。
- 各 MR 合入与上游 CI 对**新 sha** 的 `lint` 结果（fork CI 只跑 `lint`，不编译 Java/C）——**未证实**，
  本地 `meson+ninja` 144/144 与 `clang-format` rc=0 是人工补足；
- 本轮 gate 复用 12-22 的 dedup/probe/flood 快照，**未刷新**（外发前须重跑）；
- `!374` 描述缺 `Signed-off-by:` 未改（本轮不动其描述）；`!374` 是否应拆两个 MR——**未证实**。

## 5. 产物清单

```
atl/reports/atl-open-mrs-rework-20261226.md                     # 本报告
（设备实测证据：device/reports/device-tests-atl-gtk-misc-20261226.md +
device/reports/artifacts/device-tests-atl-gtk-misc-20261226/，不属 atl/ 树）
atl/drafts/atl-open-mrs-rework-20261226/
  README.md  OUTBOUND-COMMANDS.md  GATE-PREFLIGHT.md
  evidence/   mr{368,369,373,374,375,376,379,383}.json + -commits/-discussions/-changes.json + mr379-commit-*-diff.json
  mr368/README.md  mr369/README.md
  mr373/{README.md, MR-DESCRIPTION.reworked.md, thread-replies.md, gate-receipt.json, latest.json}
  mr374/{README.md, COMMIT-MESSAGE.txt, 0001-compose-missing-stubs.patch, thread-reply.md, gate-reply-receipt.json, latest.json}
  mr375/{README.md, COMMIT-MESSAGE.txt, 0001-openxr-fail-cleanly.patch, thread-reply.md, resolve-thread.md, gate-reply-receipt.json, latest.json}
  mr376/{README.md, COMMIT-MESSAGE.txt, 0001-fragment-activity-created.patch}
  mr379/{README.md, COMMIT-MESSAGE-1.txt, COMMIT-MESSAGE-2.txt, MR-DESCRIPTION.reworked.md,
         0001-webchrome-js-dialog-callbacks.patch, 0002-wait-for-async-jsresult.patch, gate-receipt.json, latest.json}
  mr383/{README.md, COMMIT-MESSAGE.txt, MR-DESCRIPTION.reworked.md,
         0001-alertdialog-builder-setondismiss.patch, gate-receipt.json, latest.json}
```

临时工作树（不在仓内）：`/tmp/atl-rework-20261226/{base,pc,msgs,patches,fp,full-*.log}`。
