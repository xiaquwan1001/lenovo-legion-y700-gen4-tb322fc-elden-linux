# Lane B 在途 MR 审计报告 — GNOME 非 Phosh / freedesktop / gitlab.com

审计日期：2026-12-26（UTC）；抓取时间 01:20–01:30Z；全部为只读 API 拉取（未改代码/补丁/远端/设备）。

---

## 0 数字结论

- **Lane B 我方 open MR 审计数 = 10**：GNOME 1（`GNOME/gtk!10837`）、freedesktop 0、gitlab.com 9（ATL 8：`!368 !369 !373 !374 !375 !376 !379 !383`；droid-juicer 1：`!46`）。
  - 其中 Draft = 2（`ATL!379`、`ATL!383`），非 Draft = 8。
  - 全部 10 个 MR 的 diff 都已逐 hunk 实拉核对；commits / discussions / notes / pipelines / approvals 亦逐项拉取。
- **命中风险类型的 MR 数（按 R1..R5）**：

| 风险 | 命中 MR 数 | 命中项 |
|---|---|---|
| R1（无关缩进/空白/格式/类型夹带） | **0** | 无（10 个 diff 无纯格式/纯缩进/纯注释重排 hunk；`ATL!383` 有一行调试 `System.out.println`，属功能无关行但不是格式噪声，记入 R2 观察项） |
| R2（范围不聚焦：混行为改动 + 机械重构/多主题） | **0**（观察项 1） | 无硬命中；观察项：`ATL!374` 一个 MR 装两个不同 API 桩（ViewGroup + WindowInsets，同属 "Compose 缺桩" 主题）；`ATL!383` 夹带一行调试输出 |
| R3（review 未闭环 / 维护者口径冲突 / 披露与 commit message 问题） | **6** | `gtk!10837`、`ATL!373`、`ATL!374`、`ATL!375`、`ATL!379`、`ATL!383` |
| R4（CI 覆盖/失败掩盖、Draft 与就绪度不符、分支过时） | **3**（含弱命中 1） | `gtk!10837`（上游无 CI、`merge_status=unchecked`、落后 main 61 提交、17 天零 review）、`ATL!383`（Draft 与就绪度不符）、`droid-juicer!46`（弱：35 天零 review，只有 fork pipeline） |
| R5（行为改动缺上游口径 / 需上机实测未证实） | **4**（含弱命中 1） | `ATL!379`、`ATL!383`、`droid-juicer!46`、`gtk!10837`（弱：行为改动未获维护者口径确认） |

- **至少命中 R1..R5 之一 = 7 个 MR**（`gtk!10837`、`ATL!373`、`ATL!374`、`ATL!375`、`ATL!379`、`ATL!383`、`droid-juicer!46`）；**无命中 = 3 个**（`ATL!368`、`ATL!369`、`ATL!376`）。
- **最高优先级 3 件**：
  1. `GNOME/gtk!10837`：**未按 GTK `AI Contribution Policy` 披露 AI 使用**（issue #8610 与 MR 描述都没有披露）；issue 里还**附了 `patch-proposal.diff`**，直接违反 CONTRIBUTING「Do **not** attach a diff or a patch file to a GitLab issue」。
  2. `ATL!379` + `ATL!383`：**12-18 Mis012 的硬口径「commit messages must be fully human-written / overly verbose」之后**（2026-12-22 提交）仍带 12–14 行 LLM 风格 commit message；`ATL!383` 还夹带 `System.out.println` 调试行。
  3. `ATL!373` / `ATL!375`：GitLab 上 **resolvable 讨论线程 `resolved=false`**（共 5 条 note 未 resolve），即使已回帖/已改代码也没点 resolve。

---

## 1 身份与枚举（可复现）

- 账号确认（`GET /api/v4/user`，token 从 `~/.config/pi-auto/tokens.env` 读取，未打印）：
  - `gitlab.gnome.org` → **xuqianhui1001**（id 176517）
  - `gitlab.freedesktop.org` → **xuqianhui**（id 1271298）
  - `gitlab.com` → **xiaquwan1001**（id 43246011）
- 枚举方式：
  - GNOME / gitlab.com：实例级 `GET /api/v4/merge_requests?scope=all&state=opened&author_username=<user>&per_page=100`（GNOME 返回 6：5 个 Phosh 系属 Lane A —— `phosh-mobile-settings!418`、`phoc!838`、`phoc!829`、`stevia!350`、`phosh!2018` —— + 本 Lane 的 `gtk!10837`；gitlab.com 返回 9）。
  - freedesktop：实例级 `merge_requests?author_username=` **不可用**（对 `emersion` 也返回 `[]`），故逐项目 + 逐 group 枚举：本地记录过的 20 个项目（wayland/wayland-protocols、wayland/weston、wayland/wayland、wlroots/wlroots、mesa/mesa、pipewire/pipewire、pipewire/wireplumber、drm/misc、drm/msm、feedbackd/feedbackd、agx/feedbackd、xdg/xdg-sound-theme、mobile-linux/libssc、lumag/msm、devrtz/cellbroadcastd、xorg/xserver、pwithnall/malcontent、mstoeckl/waypipe、NetworkManager/NetworkManager、hadess/iio-sensor-proxy；其中 `drm/misc`、`mobile-linux/libssc` 在该实例 404）与 4 个 group（wayland / mesa / pipewire / xorg）→ **我方 open MR = 0**。
- 限制（未证实边界）：freedesktop 只能保证「本地记录过的项目/组内无我方 open MR」；实例级按作者查询不可用 ⇒ 若存在本地从未记录过的 fd 项目并且我们在那里开过 open MR，本报告无法覆盖（记为**未证实**，非「不存在」）。
- 每 MR 拉取：`merge_requests/:iid`、`/changes`、`/commits`、`/discussions`、`/notes`、`/pipelines`、`/approvals`、`/closes_issues`；另拉 `gtk` issue #8610（含 description/notes/attachments）、fd issue `wayland-protocols#343`、`pipewire#5659`、`iio-sensor-proxy#441`、ATL issue `#129/#130/#131`。

---

## 2 逐 MR 总表（Lane B，10 件）

| # | MR | 状态 / CI | diff | 维护者互动（note id） | 命中 | 一句话结论 / 建议动作 |
|---|---|---|---|---|---|---|
| 1 | `GNOME/gtk!10837` `entrycompletion: use a stable row height for the popup` | opened / **非 Draft** / fork pipeline `1162005` success；**GNOME/gtk 项目 665 无该 sha 的 pipeline**；`merge_status=unchecked`；落后 main 61 提交 | 1 文件 `gtk/deprecated/gtkentrycompletion.c` +13/−1（单 hunk `@@ -1158,7 +1158,19 @@`） | **0 条**人类评论、无 reviewer/assignee（唯一 note `2961501` 是 system） | **R3（硬）+ R4 + R5（弱）** | 补 AI 披露（issue+MR）；删 issue 里的 patch 附件；触发上游 CI / rebase；补 `Closes #8610` |
| 2 | `ATL!368` `libandroid: add AKeyEvent_getAction and AInputEvent_getDeviceId` | opened / 非 Draft / `mergeable` / fork pipeline `3221266881` success | 1 文件 `src/libandroid/input.c` +17/−0（two hunks 106/280） | Mis012 `4418760836`（LINKER_DIE_AT_RUNTIME）→ 我方 `4421398970`（12-08）已回 | 无 | 等维护者复查；无未 resolve 线程；无需动作 |
| 3 | `ATL!369` `libandroid: refuse a Vulkan surface without native handles` | opened / 非 Draft / `mergeable` / `3221267313` success | 1 文件 `src/libandroid/native_window.c` +6/−0（hunk 406/416） | 无评论 | 无 | 等维护者复查 |
| 4 | `ATL!373` `media: honour the (offset, size) payload of queueInputBuffer` | opened / 非 Draft / `mergeable` / `3221264655` success | 1 文件 `MediaCodec.java` +10/−1（hunk 150/175；新行 153-157、176-183） | julianwi `4522377895`（建议简化，**resolvable 未 resolve**）、Mis012 `4521411055`（`@julianwi opinions?` 未 resolve）、julianwi `4522386684`（未 resolve）；我方 `4526598676` 已回「Applied your simplification」 | **R3** | 已应用建议后把 3 个线程点 resolve；删描述里上游不可见的本机证据路径 |
| 5 | `ATL!374` `api-impl: add ViewGroup.setTransitionGroup and WindowInsets.inset stubs` | opened / 非 Draft / `mergeable` / `3221265018` success | 2 文件 +6/−0（`ViewGroup.java:633`、`WindowInsets.java:28-31`） | Mis012 `4521406221`（overly verbose commit message）→ 我方 `4526598856`（reworded） | **R3（口径未闭环）** | commit 仍 9 行（+6 行 diff 讲 2 段）；维护者要求「人工逐字撰写」未获回执；建议人工复核/缩短 message，并在 thread 里确认 |
| 6 | `ATL!375` `libandroid: fail cleanly when no OpenXR runtime is present` | opened / 非 Draft / `mergeable` / `3221265735` success | 1 文件 `native_window.c` +14/−0（hunk 501/557） | Mis012 `4521436271`（**overly verbose + commit messages must be fully human-written，resolvable 未 resolve**）→ 我方 `4521535982` 口头 ack、`4526599062` reworded | **R3** | 线程未 resolve；message 仍 9 行 2 段；须人工逐字复核后 resolve |
| 7 | `ATL!376` `FragmentTransaction: defer onActivityCreated to Activity.onPostCreate` | opened / 非 Draft / `mergeable` / `3221266269` success | 2 文件 +5/−1（`Activity.java:160-167`、`FragmentTransaction.java:80` 删 1 行） | 无评论 | 无 | 等维护者复查 |
| 8 | `ATL!379` `Draft: api-impl: implement WebChromeClient JavaScript dialog callbacks` | **Draft** / `draft_status` / `3233083422` success | 6 文件 +306/−1（`JsResult.java` 新 64 行、`JsPromptResult.java` 新 17 行、`WebView.java`(+80/−1，hunk 62 起)、`android_webkit_WebView.c`(+132)、`WebChromeClient.java`(+11)、`meson.build`(+2)）；2 commits | **0 评论**（只有我方 system note） | **R3 + R5** | commit message 12/14 行、2 段，晚于 12-18「must be fully human-written」；设计含**主线程嵌套 main loop 30 s**（需维护者先点头，参考 `!377` 被否）；arm64 真机只证到「弹窗出现、超时未点击」，未证闭环 |
| 9 | `ATL!383` `Draft: api-impl: add AlertDialog.Builder.setOnDismissListener` | **Draft** / `draft_status` / `3232906153` success | 1 文件 `AlertDialog.java` +6/−0（新行 154-159） | 0 评论 | **R3 + R4 + R5 + R2（观察）** | **夹带 `System.out.println("AlertDialog.Builder setOnDismissListener called")`（AlertDialog.java:155）**；commit 14 行 3 段（+6 行 diff）；MR 描述开头是裸句、未与 `!379` 互链；Draft 但已构建+真机 APK 验证（就绪度不符）；证据「setOnDismissListener called」来自补丁自带的 println（弱证据） |
| 10 | `mobian1/droid-juicer!46` `configs: add Lenovo Legion Y700 Gen4 (TB322FC)` | opened / 非 Draft / `mergeable` / fork pipeline `3148829954` success；open 35 天（2026-11-21 起） | 1 新文件 `configs/lenovo,elden.toml` +95；2 commits（`ea9fe3d5` 配置主体、`b8795b9c` VPU 固件） | **0 评论/0 review** | **R5 + R4（弱）** | 描述/commit 自陈「Not verified on hardware yet」；35 天无人接单，建议 ping 维护者（不重开新 MR） |

---

## 3 逐 MR 证据与建议动作

### 3.1 `GNOME/gtk!10837`（最高优先级）

URL：https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10837 ；issue：https://gitlab.gnome.org/GNOME/gtk/-/work_items/8610

- 状态：`state=opened`、`draft=false`、`detailed_merge_status=unchecked`、`has_conflicts=false`、`updated_at=2026-12-09T10:04Z`（此后 17 天零维护者互动）。
- diff（R1 核查通过，无格式噪声）：`gtk/deprecated/gtkentrycompletion.c` 单 hunk `@@ -1158,7 +1158,19 @@`，新增行 1161-1173；把 `height` 改为 `if (matches > 0 && tree_req.height > 0) height = (tree_req.height + matches - 1) / matches; else gtk_tree_view_column_cell_get_size(...)`。
- 提交：1 枚 `640a0634`，message 19 行 / 4 段 / 最长 **76 列**（GTK CONTRIBUTING 要求首行 ≤72，正文按 GNOME 习惯一般 ≤72）。
- **R3-①：AI 披露缺失（硬）**。GTK `CONTRIBUTING.md` §AI Contribution Policy 原文（`projects/665/repository/files/CONTRIBUTING.md/raw?ref=main` 第 269-306 行）：「**Always disclose the use of LLM/GenAI tools when creating an issue or a merge request.**」—— issue #8610 描述（全文已拉）与 MR !10837 描述、commit message 均**无任何 AI/LLM 披露**；本仓自己的记录（`phosh/phoc/reports/`、`atl/` 等）显示此类工作普遍由 AI 助手起草并经人工复核，即实际有 AI 使用而未披露。同节还写「Reject changes that appear to be unverified LLM/GenAI output」「Do NOT feed the review feedback to an LLM」。
- **R3-②：issue 里附 patch 文件**。issue #8610 附件含 `patch-proposal.diff`（upload `/uploads/ae1743e3b13c8bea25c5fd1ed80d1602/patch-proposal.diff`）；CONTRIBUTING「Important: **Do not** attach a diff or a patch file to a GitLab issue. Patches cannot be reviewed, and do not go through the CI pipeline.」
- **R3-③：commit 引用不是 Closing 语法**。commit 末行 `See: GNOME/gtk#8610`，而 CONTRIBUTING 要求「use the GitLab syntax… `Closes #1234` / `Fixes: …`」，否则 issue #8610 合入后不会自动关闭。
- **R4：上游 CI 未覆盖**。`GET /projects/665/pipelines?sha=640a0634…` = `[]`；MR 的 pipelines 只有 fork `xuqianhui1001/gtk` 的 `1162004 / 1162005`（success）。项目 `only_allow_merge_if_pipeline_succeeds=true`，`merge_status` 一直 `unchecked`；分支落后 `main`（`9fae511e`，12-22）**61 个提交**（`compare?from=640a0634&to=main` 得 61），但 `gtk/deprecated/gtkentrycompletion.c` 自 12-09 起无上游改动 ⇒ 冲突风险低、仍需 rebase 才能让上游 CI/合并闸判定。
- **R5（弱）：行为改动未获口径确认**。`<10` 行时行高由 `cell_get_size()` 的 minimum（22 px）变为 tree view natural（≈25 px），MR 描述自认「rows are no longer clipped…popup is up to matches-average minus cell-minimum pixels taller per row」；另描述里留了「remaining ~8.8% … could be short-circuited separately」的开放话题，属维护者可能追问的点。已自测 4.18.5 + 4.22.4（issue note `2961500` 撤回 4.6.9/4.20.1/4.24.1 的旧结论，属诚实更正）。
- 未证实：GTK 维护者是否会因 AI 政策直接拒收（无回复）；`merge_status=unchecked` 下的真实 mergeability（GitLab 懒计算，非冲突）。
- 建议动作：（1）在 issue #8610 与 MR !10837 描述**加 AI 使用披露**（注意 GTK 政策禁止在 commit 里加 `Assisted-by:`/`Co-authored-by:` trailer —— 现 commit 无 trailer 正好合规）；（2）从 issue 删除 `patch-proposal.diff` 附件（或注明「已改由 MR 提交」）；（3）commit 末行改 `Closes #8610`（并压到 72 列内）；（4）rebase 到当前 `main` 触发上游 CI；（5）在 MR 里点名 `gtk/deprecated` 的 CODEOWNERS 评审人。**不改代码语义。**

### 3.2 `ATL!368`（无风险）

URL：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/368

- diff：`src/libandroid/input.c` 新行 109-118（`AInputEvent_getDeviceId`，返回 0/−1 桩）+ 283-290（`AKeyEvent_getAction`，返回 0）；无格式噪声。
- commits：`e443f40c`、`a8abcf5d`（12-19 rebase 到 master `2db81583` 后各 6 行 / 1 段 / ≤72 列）；fork CI `3221266881` success；`mergeable`；`blocking_discussions_resolved=true`，无 resolvable 未 resolve。
- 维护者互动：Mis012 `4418760836`（建议用 `LINKER_DIE_AT_RUNTIME=`）；我方 `4421398970`（12-08）已按事实回复并给出 `!318` 先例；之后无新评论。
- 建议：等复查，无需动作。

### 3.3 `ATL!369`（无风险）

- diff：`src/libandroid/native_window.c` 新行 409-410（Wayland 空指针守卫）、419-422（X11 空守卫），+6/−0；无格式噪声。
- commit `e1de0b74`（8 行/1 段/≤70 列）；fork CI `3221267313` success；`mergeable`；0 评论（12-19 rebase 解 `need_rebase` 后无人回）。
- 建议：等复查。

### 3.4 `ATL!373`（R3）

URL：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/373

- diff：`src/api-impl/android/media/MediaCodec.java` hunk `@@ -150,8 +150,11 @@`（新行 153-157：`buffer.clear()` 先于 `freeInputBuffers.add(index)`）与 `@@ -172,6 +175,12 @@`（新行 176-183：`buffer.limit(offset + size); buffer.position(offset);`）；+10/−1。无格式噪声（`if (index != -1)` 加花括号是承载新增语句所需）。
- **R3 证据（resolvable 未 resolve，3 条 note）**：
  - `4522377895` julianwi 在 `MediaCodec.java:181` 提 suggestion（「I would simplify this by setting the correct limit directly」）—— `resolvable=true, resolved=false`；
  - `4521411055` Mis012「@julianwi opinions?」—— `resolvable=true, resolved=false`；
  - `4522386684` julianwi「Looks technically correct. I added one comment for a possible simplification」—— `resolvable=true, resolved=false`。
  - 我方 `4526598676`（12-19）回「Applied your simplification; re-ran the AOSP-idiom probe: PASS/decode-ok (3030 colors).」，代码已按建议改（`c123b762`），但线程没人点 resolve。
- 次要（R3/R5）：MR 描述「Evidence: raw logs and pixel captures in the sender's `out/atl-offset-size-20261214/`」是上游不可见的本机路径，无法核；「Any 1-frame H.264 payload」的探针脚本未附。
- 建议：把 3 条线程 resolve（点按钮，不刷长回帖）；描述里的本机路径删掉或改成可复现命令摘要。

### 3.5 `ATL!374`（R3）

URL：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/374

- diff：`ViewGroup.java` 新行 633 `public void setTransitionGroup(boolean transitionGroup) {}`；`WindowInsets.java` 新行 28-31 `inset(int,int,int,int)` 返回 `this`；+6/−0，无格式噪声。
- **R3**：Mis012 `4521406221`（12-18）「overly verbose commit message just for adding two stubs」；我方 `4526598856`（12-19）「Reworded the commit message; force-pushed.」；重写后 `df703178` 仍是 **9 行 / 2 段**（「Closes #130.」在内），针对 +6 行的两个空桩仍显冗长；维护者该条是普通 note（非 resolvable），因此没有被标记为未 resolve，但**没有回执确认接受**。同批 `!375` 上 Mis012 把口径升级为「commit messages must be fully human-written」，本条同样受此约束。
- R2 观察：一个 MR 同时加两个不同类/不同 API 的桩（`ViewGroup` 与 `WindowInsets`），因同属「Compose 应用 `NoSuchMethodError` 卡点」可接受，但若维护者要求「one thing only」可按 API 拆两个 MR（成本极低）。
- 建议：人工逐字复核/压缩这条 commit message（目标：subject + 1 短段 ≤4 行）并在 thread 里请维护者确认；其余等复查。

### 3.6 `ATL!375`（R3）

URL：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375

- diff：`src/libandroid/native_window.c` 新行 504-510（`dlopen` 失败 → `XR_ERROR_RUNTIME_UNAVAILABLE`）、512-517（`dlsym` 失败 → `XR_ERROR_FUNCTION_UNSUPPORTED`）、559-561（`bionic_xrGetInstanceProperties` 失败直接 return，跳过 `strncat`）；+14/−0；无格式噪声。
- **R3**：Mis012 `4521436271`（12-18）「again, overly verbose commit message, also **commit messages must be fully human-written**」—— `resolvable=true, resolved=false`；我方 `4521535982` 口头 ack（「noted，I will keep it in mind」）+ `4526599062` reworded；重写后 `e3c7efba` 仍 **9 行 / 2 段**；线程至今**未 resolve**，维护者无回执。
- 关联口径：本仓 `atl/reports/route-plan-20261220-atl.md` §4/§167 已把「commit message 须人工逐字撰写」记为硬人工门 —— 本次审计确认：`!374`/`!375` 的现文案仍是 agent 起草版本（仅重排，非人工逐字重写），`!379`/`!383`（12-22）同样如此（见 §3.8/§3.9）。
- 建议：人工逐字重写并 push（或先在 thread 里确认现文案可接受），随后 resolve 该线程；`XR_ERROR_FUNCTION_UNSUPPORTED` 返回值是否合上游口味亦可在同一条回复里问。

### 3.7 `ATL!376`（无风险）

- diff：`Activity.java` 新增行 163-167（`onPostCreate` 里遍历 `fragments` 调 `fragment.onActivityCreated(savedInstanceState)`）；`FragmentTransaction.java` 删 1 行（`fragment.onActivityCreated(null);`）。+5/−1；无格式噪声。
- commit `184d2a7a`（9 行/2 段，12-19 主动重写）；fork CI `3221266269` success；`mergeable`；0 评论。
- 继承自 `!375` 口徑的弱 R3 观察：message 仍带 2 段（含「as AOSP does」理由），若按「必须人工逐字」同样需人工确认；本报告不单列命中（无维护者针对本 MR 提意见）。
- 建议：等复查；与 `!375` 一并做人工文案确认。

### 3.8 `ATL!379`（Draft，R3 + R5）

URL：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/379

- 规模：6 文件 **+306/−1**；`src/api-impl/android/webkit/JsResult.java`（新 1-64）、`JsPromptResult.java`（新 1-17）、`WebChromeClient.java`（新 4-14）、`WebView.java`（+80/−1，hunk 62 起：`internalScriptDialog` 69-99、`SCRIPT_DIALOG_TIMEOUT_MS` 101、`awaitScriptDialogResult` 106-131、`onScriptDialogResultHandled` 133）、`src/api-impl-jni/widgets/android_webkit_WebView.c`（+132，hunk 29 起：`script_dialog_wait_timeout` 32、`script_dialog_check_handled` 47、`Java_android_webkit_WebView_native_1waitScriptDialog` 68、`..._1quitScriptDialogWait` 107、`web_view_script_dialog` 129、g_signal_connect 207）、`src/api-impl/meson.build`（+2 行 730-731）。
- commits：`07439a33`（12 行 / 2 段 / 75 列）、`6f34527d`（14 行 / 2 段 / 75 列）；fork CI `3233083422` success；`draft=true`；`mergeable=draft_status`；**0 条人类评论**（只有我方 system note）。
- **R3**：两条 commit message 均超本仓 `msg-style-check` 口径（≤20 行虽过，但「≤2 短段」的短段精神 + Mis012 12-18 的「overly verbose / must be fully human-written」被触碰：`6f34527d` 的第 2 段有 10 行，讲 wait-id/嵌套 loop 的完整状态机）。MR 提交时间 2026-12-22 **晚于**该口径 4 天。描述里的 `Assisted-by: pi coding agent (LLM)` 与 `Signed-off-by:` 只出现在 MR 描述（commit 里无 trailer，符合本仓 r133 规则，也不触 GTK 的禁 trailer 规则）。
- **R5**：
  - 设计面：为等异步 `JsResult` 在**主线程跑一个嵌套 `GMainLoop`（30 s 超时）**（`WebView.java` 新行 101-131 的 `SCRIPT_DIALOG_TIMEOUT_MS`/`awaitScriptDialogResult`；`android_webkit_WebView.c` 新行 68-127 的 `native_waitScriptDialog`/`native_quitScriptDialogWait`）。这是与 `!377`（被 Mis012 以「危险」否决、我方自关）同类的「主线程嵌套 loop」模式，且 `!379` 的 30 s 阻塞语义**未获维护者任何口径确认**；同项目 `!377` 的注释（note `4521471512`）说的虽是剪贴板权限，但同一 reviewer 对主线程嵌套 loop 的容忍度在本地报告里被列为「已判危险」。
  - 验证面：描述自陈 arm64（headless）「shows the dialog without abort and **times out unclicked**」——即真机上**未完成一次点击闭环**；x86 的「clicking OK confirms and reloads」靠本地临时补丁（`setOnDismissListener`，即 `!383`）拼出来；「old x86 prefix no fix」表述不清。上游看不到探针（无脚本/命令）。
- 未证实：维护者是否会接受「webview script-dialog 由 Java 侧同步等结果」这一整体模型；`ATL_UGLY_ENABLE_WEBVIEW` 关闭时行为（代码里 `if (!getenv("ATL_UGLY_ENABLE_WEBVIEW")) return FALSE;`，即默认走 WebKit 自带 dialog）是否与维护者预期一致。
- 建议：（1）先开一条**讨论/issue**问维护者「script-dialog 的同步等待是否可接受、是否要求不用嵌套 loop」，再推；或至少在 MR 描述里显式标注这个设计与 `!377` 教训；（2）人工重写两条 commit message（`6f34527d` 压到 ≤5 行）；（3）补 arm64 真机点击闭环读数；（4）与 `!383` 建立互链（描述里那句「With a local setOnDismissListener fix」应指向 `!383`）。

### 3.9 `ATL!383`（Draft，R3 + R4 + R5 + R2 观察）

URL：https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/383

- diff：`src/api-impl/android/app/AlertDialog.java` 新行 154-159（+6/−0）：
  - **155 行 `System.out.println("AlertDialog.Builder setOnDismissListener called");`** ← 库代码里的调试打印（既不是 Android 语义，也不是任何既有 `AlertDialog.Builder` 方法的风格），属应当删掉的无关行（**R2 观察 / 风格噪声**），且 MR 描述把它的输出当验证证据（见下）。
  - 156 行 `dialog.setOnDismissListener(onDismissListener);` 158 行 `return this;` —— 真正的功能改动只有 2 行。
- **R3**：commit `2bde3cc0` **14 行 / 3 段 / 75 列**，为一个 +6 行（真正 2 行）的改动写了三段（含「Real-APK check: …」的测试汇报），正撞 Mis012 12-18「overly verbose commit message just for adding two stubs」+「commit messages must be fully human-written」两条；提交日 2026-12-22（晚于口径）。MR 描述也不像描述：首行是「api-impl: AlertDialog.Builder.setOnDismissListener in src/api-impl/android/app/AlertDialog.java」裸句，缺「问题/修法/验证」分段，无 `Closes #`（也确实无对应 issue），且未提它与 `!379` 的依赖关系。
- **R4**：`draft=true` 而实际上已完成 pristine `2db81583` 的 `meson setup + ninja` 构建、`javap` 验证、真机 APK 前后读数、fork CI `3232906153` success —— 对 +2 行功能改动而言 Draft 与就绪度不符（若是为了等 `!379`，描述里没写，读者看不出）。分支基于 master `2db81583`，master 未漂移（12-12 后无新提交）⇒ 无过时/冲突。
- **R5**：描述的验证读数「Patched run: "setOnDismissListener called", dialog shown」——「setOnDismissListener called」来自**本补丁自身新增的 println**（自证）；真正有意义的判据只有「dialog shown / no NoSuchMethodError / no abort」。
- 建议：删掉 155 行 println（功能只需 156/158 两行）；人工重写 commit message 到 ≤4 行；描述改成「现象/修法/验证」三段并写明与 `!379` 的关系；若 `!379` 未合，考虑把它保留为独立 non-Draft 候选（它不依赖 `!379` 的代码）。

### 3.10 `mobian1/droid-juicer!46`（R5 + R4 弱）

URL：https://gitlab.com/mobian1/droid-juicer/-/merge_requests/46

- diff：新文件 `configs/lenovo,elden.toml` **+95**（1-95 行，TOML 配置 + 注释）；无格式噪声。commits：`ea9fe3d5`（12 行/3 段，配置主体，含「Not verified on hardware yet」）、`b8795b9c`（4 行/1 段，VPU 固件追加）。
- 状态：opened 自 **2026-11-21**（35 天）；`mergeable`、`has_conflicts=false`；fork pipeline `3148829954` success（上游 `mobian1/droid-juicer` 未给该 MR 建 pipeline）；**0 条评论、0 reviewer、0 assignee**（全部 note 是我方 system/自述 `4300281158`、`4387230326`、`4387231095`）。
- **R5（明确自陈未证实）**：MR 描述与 commit 都写「Not verified on hardware yet - board support (DT + drivers) is still being upstreamed」；本报告确认至 2026-12-26 仍无上机验证记录可引用（本地 `distro/mobian/droid-juicer-elden-20261203` 属备料/配置，不等同于在设备上跑过 droid-juicer 抽取并核产出）。
- **R4（弱）**：35 天零维护者回应；master 仍 `a160267`（2026-10-12）⇒ 基线未漂移、无冲突，但长期挂起。
- 建议：不重开新 MR；在 !46 里补一条简短进展（若已有硬件/抽取验证读数就附上，否则明确说明还在等 board support），并 @ 维护者请一次口径（配置文件名/字段是否符合 droid-juicer 约定）。

---

## 4 「无 open MR（未投/未证实）」与 issue 帖子

| 项目 | 状态 | 证据 / note id | 未建 MR 的原因 / 建议 |
|---|---|---|---|
| `wayland/wayland-protocols` issue **#343**（我方 issue，open） | 仅 issue；**无 open MR**；12-20 把协议补丁作为 **issue 附件**上传（`0001-experimental-add-xx-navigation-intent-v1-protocol.patch`，upload `d3daba53…`），之后 6 天无人回 | 我方最后 note `3869271`（12-20）；**agx 12-04 的两个问题（前缀 `xdg_` vs `wp_`、availability 放 per-surface 还是 per-toplevel）我方 12-04 与 12-09 重问，至今无答复**（缺口 ~2 周）；另 agx `3828425` 指出描述里 phoc/phosh 链接 404（已在 12-04 note `3830979` 修） | **R3（issue 级未闭环）**：先等/再 ping agx 回答两个设计问题，再开 Draft MR（不要再用 issue 附件替代 MR——w-p 与 GTK 同属「patch 走 MR/CI」文化）。注意 issue 里已有 AI 披露（我方每帖都带），做法正确。 |
| `pipewire/pipewire` issue **#5659**（open，2026-12-15 创建，label `bluetooth`） | 仅 issue；**无 open MR**；`user_notes_count=0`（11 天零维护者回应） | 本地补丁备料 `kernel/audio/patches/pipewire-sbc-channel-mode-20261209/`（含 issue-draft/evidence；投递曾被 409 captcha 拦，后已发） | R3（issue 级待回应）。不建议现在再推 MR（维护者未表态，且本地报告已列「维护者可能反对：又一个旋钮」退路 b/c）。 |
| `hadess/iio-sensor-proxy` issue **#441**（open） | 无我方 MR；我方 12-21 回帖 note `3870789`（只给数据点，未投补丁）；本地 12-21 已裁定「重复、不投、不开 MR」 | `kernel/sensors/patches/iio-sensor-proxy-20261128/SENT-441.md`；已有 `!415`（维护者偏好）与 h4rm00n/Duskward 的等價补丁在开 | 保持「不投」，无需动作。 |
| `libssc` | 上游在 **codeberg**（`codeberg.org/DylanVanAssche/libssc`），**不是 GitLab**；无 MR | `kernel/sensors/patches/libssc-20261221/README.md` | 不在本 Lane 的 GitLab 范围；未投/未证实。 |
| `mesa/mesa` | **无我方 open MR**；watch 项 `mesa-turnip-lazy-memory-report` 引用的 `!42828` 已 **merged**（作者 `Sid127`，非我方）；`mesa-a830-chipid` 已 retired | `GET /projects/mesa%2Fmesa/merge_requests/42828` → `state=merged` | 无需动作。 |
| `GNOME/gtk!9851`、`!10010` | **不是我的 MR**：!9851 作者 `matthiasc`（Draft，open，updated 2026-09-18）、!10010 作者 `guidog`（Draft，open，updated 2026-12-18）；`!10387`（guidog）已 merged | `/projects/665/merge_requests/9851,10010,10387` | 仅上游跟踪项（watch `gtk-gtk4-shell-api`），不计入我方审计数。 |
| GNOME 非 Phosh 其他 13 个项目（gnome-control-center、mutter、libadwaita、librsvg、gnome-shell、gcr、gnome-desktop、gnome-settings-daemon、evince、gtk.git 等）与 fd 20 个项目/4 个 group | 逐项目/逐 group `author_username` 查询均返回 0 | 见 §1 枚举命令 | 候选集合内「我方 open MR = 0」；fd 实例级按作者过滤不可用 ⇒ 候选集外为**未证实**。 |

---

## 5 与 phoc `!838` guidog 批评的「类似风险」对照（Lane B 视角）

| guidog 批评点（phoc !838 口径） | Lane B 中是否有同类 | 证据 |
|---|---|---|
| R1 无关缩进/空白/格式夹带（gint64→int64_t、列对齐、花括号增删、注释重排） | **无** | 10 个 diff 逐 hunk 核过；无纯格式行。最接近的是 `ATL!383` 的调试 println（非格式，但属应删的无关行）与 `gtk!10837` commit body 76 列 |
| R2 「make the MR really about one thing only」 | **基本无**；观察项 1 | `ATL!374` 两 API 桩同 MR；`ATL!383` 夹带 println |
| R3 维护者意见未闭环 / 披露与 trailer | **有，6 件** | `gtk!10837`（无 AI 披露 + issue 附 patch + 非 Closing 语法）；`ATL!373`（3 条 resolvable 未 resolve）；`ATL!374`/`!375`（12-18 口径未闭环）；`ATL!379`/`!383`（12-22 仍用冗长 LLM 文案，撞「must be fully human-written」） |
| R4 CI/allow_failure/Draft/过时 | **有，3 件** | `gtk!10837`（上游 0 pipeline、`unchecked`、落后 61 提交、17 天零 review）；`ATL!383`（Draft 与就绪度不符）；`droid-juicer!46`（35 天零 review，仅 fork CI） |
| R5 行为改动缺上游口径 / 未上机证实 | **有，4 件** | `ATL!379`（主线程嵌套 main loop 30 s + arm64 未点击闭环）；`ATL!383`（自证式 println 证据）；`droid-juicer!46`（自陈未上机）；`gtk!10837`（弱：行高行为变更未获维护者确认） |

---

## 6 未证实 / 局限（显式列出，不猜）

1. `gitlab.freedesktop.org` 实例级 `merge_requests?author_username=` 返回恒空（对 `emersion` 亦空）⇒ 无法实例级枚举；已按本地记录的项目/组逐一核对，集外**未证实**。
2. `gitlab.gnome.org` / `gitlab.com` 的实例级按作者枚举可用，视为权威（GNOME 6 = 5 个 Phosh 系 + 本 Lane 的 `gtk!10837`；gitlab.com 9）。
3. gtk `!10837`：`merge_status=unchecked` ⇒ GitLab 尚未算真实 mergeability（`has_conflicts=false` 由 API 给出，非对比确认；我们另核 `gtkentrycompletion.c` 自 12-09 起无上游改动）。
4. gtk：GTK 维护者是否会因 AI 政策拒收 — 无任何回复，**未证实**。
5. ATL `!379` 的 arm64 真机「弹窗 → 点击 → JS 回值」闭环**未证实**（描述自陈只到超时未点）。
6. droid-juicer `!46`：设备上 droid-juicer 抽取产出**未证实**（作者自陈未上机）。
7. ATL 6 个非 Draft MR（`!368 !369 !373 !374 !375 !376`）是否会被维护者接受、以及 `!374`/`!375` 重写后的 commit message 是否满足「fully human-written」— **未证实**（无回执）。
8. 各 MR 的 pipeline 均只在 **fork 项目**运行（ATL `89936235`、gtk `xuqianhui1001/gtk`、droid-juicer `xiaquwan1001/droid-juicer`）；上游项目本身未建 pipeline（gtk 已用 `pipelines?sha=640a0634` 确认为空）。ATL CI 唯一 job 是 `lint`（clang-format dry-run），不编译 Java/C —— 已 local `meson+ninja` 复核（本地记录 `atl-webview-dialogs-20261221/upstream/SENT.md`、`atl-alertdialog-dismiss-20261222/SENT.md`），但**上游 CI 绿灯 ≠ 可编译**，此处属结构性 CI 覆盖缺口（R4 观察，均为人工复核补足）。

---

## 7 建议动作优先级（不做任何代码/远端改动）

1. **立刻（口径合规）**：`GNOME/gtk!10837` 加 AI 披露、删 issue 的 `patch-proposal.diff` 附件、`See:` → `Closes #8610`、rebase main。（这一条是「政策硬文本」违反，比其余都严重。）
2. **本周（不要让维护者重复说）**：`ATL!373` resolve 3 条线程；`ATL!375` 线程 resolve + 人工逐字重写 commit message；`ATL!374` 人工复核 commit message 并请维护者确认；`ATL!379`/`!383` 人工重写 message（≤4-5 行）。
3. **技术面先问后推**：`ATL!379` 在推之前先问维护者「script-dialog 用主线程嵌套 loop 等结果」这条设计与 `!383` 的依赖；`ATL!383` 删调试 println、改描述、`!379` 互链。
4. **长期挂起项**：`droid-juicer!46` 补进展/ping 维护者；`wayland-protocols#343` ping agx 两个设计问题后再开 Draft MR；`pipewire#5659` 等维护者回应（不再追加）。
5. **建议下一轮**：对唯一的 gtk 非 Draft MR 设 7 天回访（review 仍 0 时应考虑换评审人/补 issue 关联），并复核 `wayland-protocols#343` 附件是否被要求改走 MR。
