# 路线 1：ATL 功能拓展面 + 上游化 · 可执行路线（2026-12-20）

> 性质：**主机侧只读 + 文档**；零设备动作、零外发、零 push、未改既有报告、未改系统路径。
> 本文件只给「路线 + 可验证判据 + 门」，不是执行记录；本轮唯一写面 = 本文件。
> 依据（本仓只读）：`README.md`、`TRAJECTORY.md`、`reports/atl-capability-r22-20261205.md`、
> `reports/atl-capability-coverage-r49-20261208.md`、`reports/atl-coverage-rebaseline-r51-20261208.md`、
> `reports/atl-mediacodec-gap-r26-20261205.md`、`reports/atl-gap-r69-20261209.md`、`reports/atl-gap-r74-20261210.md`、
> `reports/atl-gap-r86-20261212.md`、`reports/atl-forge-r96-20261213.md`、`reports/atl-openxr-failfast-r87-20261212.md`、
> `reports/atl-func-20261214.md`、`reports/atl-func-r104-20261215.md`、`reports/atl-func-r106-20261215.md`、
> `reports/atl-func-r109-20261215.md`、`reports/atl-func-r110-20261215.md`、`reports/atl-func-r116-20261216.md`、
> `reports/atl-func-r121-20261217.md`、`reports/atl-desktop-r126-20261217.md`、`reports/atl-feature-upstream-r127-20261217.md`、
> `reports/atl-upstream-send-r128-20261217.md`、`reports/atl-maintainer-reply-r133-20261219.md`、
> `reports/atl-upstream-draft-20261215.md`、`reports/atl-upstream-r104-20261215.md`。
> 外部只读参考（未写、未拷贝内容）：上游 12-20 维护者巡检报告、T105 / T109 / T110 台账。
> 上游现查：GitLab API 只读（`projects/23475119`），**现查时间 2026-12-20T06:06–06:09Z**，凭据只从
> `~/.config/pi-auto/tokens.env` 现读、未打印/未落盘。

## §0 一页结论

1. **覆盖面**：语料分母 **16 枚**（`atl_test_apks` 在盘 14 + `spic-v1.4.0` + `Moonlight.V+`；PiliNara 两枚探针不计入分母）。
   盘上**最后一次全语料实测**仍是 r51 的 **`ran_ok 11/16`**；之后逐枚收口（r69 spic、r96 严格口径、r104 multitouch）只做单枚 A/B，
   **r104 之后没有全语料重基线** ⇒ 现行口径只能写成「**推断 名义 15/16、严格 13/16**（未重跑，勿当基线引用）」。
   严格口径下余 3 枚非 `ran_ok`：`sample_unity_app`（vulkan，既定不自研）+ `oculus_vr_gl2{hittest,tri3d}OXR`（无真 OpenXR runtime）。
2. **能力面定论**：已收口 = 音频/OpenSLES、输入、GLES/SurfaceView、沙箱/桌面；
   WebView = 双档判据（r106）与 r110/r116/r121/r127 四口本地补丁已落地（**未上游化**，余项见 §1.2）；
   Clipboard = 读路径本地有、上游 `!377` 已被维护者以安全理由否掉并自关；MediaCodec = **只落「解码可见性」判据**，整块 NDK 面仍是桩。
   已定论不做 = 多进程（T105 决策⑥）、32 位（决策② arm64-only）、Vulkan 真 WSI（决策③不自研）、OpenXR 伪造返回值（r96 判死，只能等真 runtime）。
3. **上游在飞**：我方 **6 个 opened MR**（`!368` `!369` `!373` `!374` `!375` `!376`）+ **2 个 opened issue**（`#129` `#130`），
   全部 `has_conflicts=false` 且 head pipeline `success`；`!373`/`!374`/`!375`/`!376`/`!369` = mergeable，`!368` 现查 `merge_status=unchecked`；
   `!377` = **closed（我方自关）**；上游 `master` 仍 `2db81583`（2026-12-12 未漂移）。
4. **最关键风险/门**：`!374`/`!375` 被 Mis012 明确要求 **commit message 必须人工逐字撰写**（当前文案须人工复核/重写后才可再推）；
   任何回帖/force-push/resolve/新开 issue 均属**外发门**；`reports/atl-maintainer-reply-r133-20261219.md` 现有 1 处红线命中（见 §5，红线当前 **rc=1**）。
5. **路线（§3）**：S1 上游复审/人工文案门 → S2 补全语料重基线 → S3 `resources-sdk` 以 issue 问口径 → S4 WebView 面按 `!359` 收敛（不新开 MR） → S5 OpenXR 真 runtime 评估。

## §1 当前 ATL 能力覆盖面（分母、读数、已定论项）

### 1.1 覆盖面分母与最新读数（全部带分母）

| 读数 | 值 | 证据 / 口径 |
|---|---|---|
| 语料分母 | **16** | `atl_test_apks` 在盘 14 枚 + `spic-v1.4.0` + `Moonlight.V+`（r49 §6）；PiliNara 两枚探针另计不入分母（r96 §4） |
| 最后一次全语料实测 | **`ran_ok 11/16`**（68.8%） | r51（16 枚逐枚、7 列 matrix）；r49 与 r51 逐枚一致 |
| 逐枚收口 | spic `java_class → ran_ok`（r69）；flower_finder 质量收口（r74，**不增分母**）；multitouch `system_service → ran_ok`（r104） | r69 §0、r74 §6、r104 §0 |
| 严格 `ran_ok` 现行口径 | **推断 13/16**（未重跑） | r96 给「名义 14/16、严格 12/16」；r104 §6 明写修后「名义 15/16、严格 13/16」是**推算，不是轮次重跑读数** |
| 非 `ran_ok`（严格）余 3 枚 | `sample_unity_app`（`3-native/vulkan`，`atl_rc=10`）；`oculus_vr_gl2hittestOXR`、`oculus_vr_gl2tri3dOXR`（r96 前 `4-framework/unclear` `atl_rc=139`；伪造补丁下 `124` 自旋，判死） | r96 §4/§3、r22 §1 行 1 |
| libandroid 导出三分 | implemented **198** / stub **3** / missing **55 枚去重**（分母 201 个函数） | r49 §0/§3；missing 真缺口 ≈ 32 枚（jsoncpp 20 + ITM/gmon 5 + zlib 5 + il2cpp 2），其中 jsoncpp 已由 r50 `cfg.d` 清零 |
| 六类归因（现行推算口径） | 严格：ran_ok 13 · vulkan 1 · 其余归因 0（oculus×2 严格不计 ran_ok）；名义含 oculus×2 假绿 = ran_ok 15 · vulkan 1 | 推算，待 S2 重基线 |

> 结论：**分母稳固为 16；数字「严格 13/16」在 S2 之前只能标注为推断**。S2 的价值正是把这一格从推算变实测。

### 1.2 能力面分项（分清「已收口 / 部分 / 已定论不做」）

| 能力面 | 当前状态 | 关键证据 | 定论 |
|---|---|---|---|
| WebView | 🟡 **本地已实现多口，未上游化**：双档判据（r106，`ATL_UGLY_ENABLE_WEBVIEW` 开/关 + blank 阴性对照，30/30）；JS 求值（r110，36/36）；JS→Java 桥（r116，37/37）；`WebChromeClient` 三回调（r121，44/44）；状态访问器（r127，43/43） | r106/r110/r116/r121/r127 各 §0；`reports/atl-feature-upstream-r127-20261217.md` §6 | **双档判据口径已兑现**；余项 = `loadUrl` http(s) 网络路径（夹具面非 ATL 桩）、`onJsAlert/onJsConfirm/onJsPrompt/onCreateWindow/onShowFileChooser/onPermissionRequest`、`evaluateJavascript` 并发多回调、`removeJavascriptInterface`。上游：第三方 `!359` 在飞占 JS/console 面，**不新开** |
| Clipboard | 🟡 写半边早已在位；读路径本地已实现（r109，三臂 31/31），**上游 `!377` 已 closed**（Mis012：安全风险「what app needs this?」，我方自关） | r109 §0；r133 §4 | **文本读路径不再提上游**（无真实 App 需求 + 绕过 Android 10+/12+ 门控）；非文本 MIME/URI/变更监听需摸宿主剪贴板，**不做**；通知半边 ATL 早已实现（`GNotification`，非桩） |
| MediaCodec | 🟡 **只做「解码可见性」**：探针两臂判据 PASS（decode 3030 色 vs 阴性 67 色，阈值 500，13/13 自检）；`queueInputBuffer (offset,size)` 修复投 `!373` | `reports/atl-func-20261214.md` §1；`reports/atl-mediacodec-gap-r26-20261205.md` §0 | **整块 NDK 面仍是「未构造」**（23 `AMediaCodec_*` + 14 `AMediaFormat_*` + 1 `AMediaExtractor_new` 全恒返回桩，另 ~19 枚未导出；语料零需求）；解码可见性判据已收口；更完整面**不列下一步**（大件 + 无样本） |
| OpenXR | ❌ **墙不在 ATL**：jsoncpp/OpenXR loader soname 已由 r50 清零；r87 fail-fast；r96「伪造返回值」判死（`atl_rc 139→124` 但 60 s 837 MB `xrPollEvent` 自旋，假绿） | r86 §0、r87、r96 §0/§3 | **唯一解 = 真 OpenXR runtime**（monado 等）；`!375`/`#129` 在飞做 fail-fast；`oculus×2` 严格口径不计 `ran_ok` |
| 多进程 | ❌ **不支持（已定论）** | T105 §2 决策⑥（`Instrumentation.java:139` 单进程模型） | **不进路线**；归因记 `system_service` |
| 32 位 | ❌ **不做（已定论）** | T105 §2 决策②（先 arm64-only；设备侧 `CONFIG_COMPAT=y` / `CONFIG_COMPAT_32BIT_TIME=y` 已取证）；实例 = Moonlight `libmoonlight-core.so` 仅 arm64 | **不进路线**；上游 `!370`（非我方，Mis012）有 julianwi 的 32-bit 构建问询，**不是我方待办**，仅关注 JNIHeaderGenerator 是否影响本仓补丁 |
| 音频 / OpenSLES | ✅ 已收口 | r24/r25 shim 机判 audible `RMS=4632.4`；r36 真库 `libopensles-standalone` 整库缺失→装库即解；r126 真库 `RMS=4875.9` | 已收口 |
| 输入 | ✅ 已收口 | r25 `--tap` 真实点击后 tunnel audible（推翻 T108 ABI 假说） | 已收口 |
| GLES / SurfaceView | ✅ 已收口（判据假阳性修掉） | r28；PITFALLS #839 | 已收口 |
| 沙箱 / 桌面 | ✅ 已收口 | r104 `--setenv TMPDIR /tmp` 修 multitouch；r126 `.desktop → atl-sandbox.sh --run` 实跑 `ran_ok`；`atl-sandbox.sh --self-test` 17/0 | 已收口 |
| Vulkan WSI | ❌ 不自研（已定论）；`sample_unity_app` `3-native/vulkan`（`atl_rc=10`） | T105 §2 决策③；r19 `ATL_DIRECT_EGL=1` 可出窗但非默认；r22 定因 swappy 空记录 | **不进路线**；reopen 条件 = 上游接 `VK_KHR_wayland_surface` 或出现真实必须 Vulkan 的目标 App |

## §2 在飞上游 MR / issue 现状与待办（只读现查）

> 现查时间 **2026-12-20T06:06–06:09Z**；对象 = `gitlab.com/android_translation_layer/android_translation_layer`（project 23475119）。
> 上游 `master` 头 = `2db81583224fa23503ef38ada9dcc25340a5652a`（2026-12-12T14:56:45Z，未漂移）。
> 本仓历史上游快照 = `patches-userland/*/SENT.md`、`MR-DESCRIPTION.md` 与 `reports/atl-upstream-*/`。

| 对象 | 标题（简） | state / 合并态 | head sha（短） | pipeline（最新） | notes（现查） | 待办 / 判 |
|---|---|---|---|---|---|---|
| `!368` | libandroid: `AKeyEvent_getAction` / `AInputEvent_getDeviceId` | opened / `merge_status=unchecked`（`has_conflicts=false`） | `a8abcf5d` | `3221266881` success | **2**（最后 = 我方 12-08 回帖 `4421398970`；无新维护者 comment） | 只读观察；`unchecked` 待下次现查复核（非冲突，可能是元数据/流水线排队态） |
| `!369` | libandroid: 无 native handle 的 Vulkan surface 拒绝 | opened / `mergeable` | `e1de0b74` | `3221267313` success | **0** | 等待；push 前不得新动作 |
| `!373` | media: `queueInputBuffer` 遵守 `(offset, size)` | opened / `mergeable` | `c123b762` | `3221264655` success | **4**（julianwi 建议 → 我方 12-19 已采纳并回 `4526598676` + 重测 PASS 3030 色） | 等 julianwi 复核 / resolve 线程；若需 resolve = 外发门 |
| `!374` | api-impl: `ViewGroup.setTransitionGroup` + `WindowInsets.inset` stubs | opened / `mergeable` | `df703178` | `3221265018` success | **2**（Mis012 12-18：`overly verbose commit message`；我方 12-19 已回 reworded） | **人工文案门**：commit message 需人工逐字确认（见 §4）；等复查 |
| `!375` | libandroid: 无 OpenXR runtime 时干净失败 | opened / `mergeable` | `e3c7efba` | `3221265735` success | **3**（Mis012 12-18：`overly verbose … commit messages must be fully human-written`；我方已回 ack + reworded） | **人工文案门（硬）**：若现文案仍非人工逐字，须人工重写后再推；等复查 |
| `!376` | FragmentTransaction: `onActivityCreated` 延后到 `Activity.onPostCreate` | opened / `mergeable` | `184d2a7a` | `3221266269` success | **0** | 等待；不 ping |
| `!377` | ClipboardManager 读路径 | **closed**（我方 12-19 自关） | `622c951c` | — | 2（Mis012 安全质疑 + 我方认账） | **已结，不再提** |
| `#129` | libandroid: `xr_lazy_call()` 无 loader 时跳 NULL | opened | — | — | **0** | 与 `!375` 绑定；等 `!375` 合入后自然关闭 |
| `#130` | api-impl: 缺 `setTransitionGroup` / `WindowInsets.inset` | opened | — | — | **0** | 与 `!374` 绑定；等合入 |
| `!370`（**非我方**，Mis012） | JNIHeaderGenerator + `jlong`→指针 | opened / `need_rebase` / `has_conflicts=true` | `4e13c1cf` | — | 3（julianwi 12-09 问 32-bit 构建） | **非我方待办**；仅观察该头文件生成器若合入是否影响本仓 JNI 补丁 |
| `!359`（第三方，yourilima） | WebView: JS interfaces / evaluateJavascript / console logging | opened / `need_rebase` | — | — | 6（更新 12-14） | 与 r110/r116/r121 **面重叠** ⇒ 按 #802 不新开；其合并后三件优先转退役/回帖（外发门） |

**上游待办清单（按依赖排序）**：
1. `!373` julianwi 复核（线程 resolve 属外发动作）；`!374`/`!375` 人工重写/确认 commit message 后等复查。
2. `!376` 0 评论等待；`!368`/`!369` 等待（下次只读现查复核 `!368` 的 `unchecked`）。
3. `!359` 状态跟踪（是否 rebase/合并）→ 决定 WebView 三件退役口径。
4. 新候选仅剩「有真实 APK 卡点」的件：`r74/0002 resources-sdk-from-targetSdk`（建议 issue 先问口径，见 S3）；WebView 状态访问器/剪贴板读路径按 r133 §5 新规**不提**（前者无真实 APK 卡点、后者已被否）。

### 2.1 只读复现命令（不打印 token）

```bash
set -a; . ~/.config/pi-auto/tokens.env; set +a
for i in 368 369 373 374 375 376 377; do
  timeout -k 5 30 curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" \
    "https://gitlab.com/api/v4/projects/23475119/merge_requests/$i" \
    | jq -c '{iid,state,merge_status,detailed_merge_status,sha,updated_at,user_notes_count}'
done
for i in 129 130; do
  timeout -k 5 30 curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" \
    "https://gitlab.com/api/v4/projects/23475119/issues/$i" \
    | jq -c '{iid,state,updated_at,user_notes_count}'
done
timeout -k 5 30 curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" \
  "https://gitlab.com/api/v4/projects/23475119/repository/branches/master" | jq -c '{sha:.commit.id,date:.commit.committed_date}'
```

## §3 下一步路线（按优先级，每条带可验证判据与上游化对象）

### S1（P0）在飞 MR 复审跟进 + `!374`/`!375` 人工 commit-message 门

- **动作**：每轮只读现查 `!373`/`!374`/`!375`/`!376`/`!368`/`!369` 与 `#129`/`#130` 的 notes/pipelines；有维护者意见时先回帖对齐再改分支；`!374`/`!375` 的 commit message 由**人工逐字撰写/确认**（不以 LLM 代笔），推前过格式门；`!373` 的 julianwi 线程按需 resolve。
- **可验证判据**：
  - 命令：§2.1 只读查询（`curl` + `jq`，期望每对象 `state`/`merge_status`/`sha`/`user_notes_count` 有记录）。
  - 读数：每对象最新 note 的 `author` 与 `created_at` 变化被记录；`!374`/`!375` 新 commit 的 message 经人工确认（记录在 `SENT.md` 追加节）；`clang-format -Werror --dry-run` 对改动文件 rc=0；head pipeline 仍 `success`。
  - 产物路径：`patches-userland/atl-upstream-20261215-compose-stubs/SENT.md`（追加）、`patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SENT.md`（追加）、下一份 `reports/atl-maintainer-reply-*.md`。
- **上游化对象**：`!368` `!369` `!373` `!374` `!375` `!376`、`#129` `#130`。
- **门**：只读查询无门；任何回帖 / force-push / resolve / 改分支 = **外发门**；`!374`/`!375` 文案 = **人工门（硬）**。

### S2（P0/P1）补 r104 之后的全语料 16 枚重基线（主机侧，零外发）

- **动作**：用当前最新前缀 + 修后夹具逐枚跑 16 枚语料，产出 16 行 matrix（含 `counters` 与「`ran_ok && signal=0`」质量列），把 §1.1 的「推断 名义 15/16、严格 13/16」落成实测基线；逐枚对账非 `ran_ok` 归因。
- **可验证判据**：
  - 命令：每枚 `timeout -k 10 240 bash scripts/atl-sandbox.sh --run <apk> -t 120`（`ATL_PREFIX` 指当前前缀；窗口只在 vscreen headless profile；外部命令套 `timeout -k`）；收工 `ps -eo comm | grep -cx android-translation-layer` = 0。
  - 读数：`matrix.tsv` **16 数据行**、含 `apk/stage/attribution/counters/window_hit`；严格 `ran_ok` 期望 **13/16**（若不符，逐枚给归因与证据）；非 `ran_ok` 期望 3 枚（`sample_unity_app` + `oculus×2`）；判据自检期望 `bash scripts/atl-sandbox.sh --self-test` **17/0**、`bash scripts/atl-run.sh --self-test` **5/5**。
  - 产物路径：`out/atl-coverage-r134-20261220/{matrix.tsv,runlog.txt,runs/}` + `reports/atl-coverage-rebaseline-r134-20261220.md`（编号按实际轮次）。
- **上游化对象**：无（本地判据/基线）。
- **门**：无（主机侧；不得碰设备、不得在 `:0` 建窗、`ATL_HOST_DISPLAY` 不得落 `:0`——r96 SKIP③ 已记该坑）。

### S3（P1）`resources-sdk-from-targetSdk` 以 issue 形态问上游口径（真实 APK 卡点）

- **动作**：`patches-userland/atl-r74-20261210/0002-resources-sdk-from-targetSdk.patch` 是真上游 bug（`-vNN` 资源限定符按 minSdk 匹配 ⇒ `Resources$NotFoundException`），但上游 `Build.java:144` 有维护者反对口径注释（T109 §14 判「暂缓，建议 issue 先问」）。先按 `state=all` 查重，准备最小 issue 草案（只问口径 + 给真实 APK before/after 读数），经外发门批准后投一条。
- **可验证判据**：
  - 命令/读数：`state=all` 全量落盘后本地 grep 记录分母与命中（`RESOURCES_SDK_INT` / `targetSdk` / `Resources\$NotFound` / `Build.java`）；草案 `grep -nE` 本机路径与机型词 = 0；外发后回读 `#iid` / URL / 创建时间 / 回读逐字节一致并写入 `SENT.md`。
  - 证据读数（来自 r74 §3）：同前缀只差一个 dex jar，`flower_finder` before `colors=1` / `Resources$NotFound` 8 条 / `service=3 signal=1` / `atl_rc=134` → after `colors=619` / 异常 0 条 / `service=0 signal=0` / `atl_rc=124`。
  - 产物路径：`patches-userland/atl-upstream-issue-2026122x/{DRAFT.md,SENT.md}`（或命名随轮次）+ 报告；若维护者接受再落下一轮 MR 备料。
- **上游化对象**：`android_translation_layer` issues（`Build.java` 资源 SDK 口径）。
- **门**：**外发门**（用户批准 + T109 三件前提：逐字读贡献要求 / 查重到 closed / AI 披露与可复现证据；同仓每轮 ≤1 条）。

### S4（P1/P2）WebView 面收敛：只读跟踪 `!359`，按 r133 新规不新开 MR

- **动作**：`r133 §5` 新规 = **不再以「填能力矩阵」为理由提 MR，候选须有真实 APK 卡点 + 前后判据**；`!359`（第三方）在飞且与 r110（JS 求值）/r116（JS 桥）/r121（console）面重叠（#802 不新开）。因此：只读跟踪 `!359`（现查 opened / `need_rebase` / changes_count 8）；若其合并/被拒，比对差异并决定本地三件转退役或保留差异；r127 state getters（探针驱动、无真实 APK 卡点）**留本地**，除非出现真实 APK 卡点再立项。
- **可验证判据**：
  - 命令/读数：`!359` 现查（state / merge_status / updated_at / changes_count / notes）；本地 `patches-userland/atl-webview-js-r110-20261215/0001-*.patch`、`atl-webview-bridge-r116-20261216/0001-*.patch`、`atl-webchrome-client-r121-20261217/0001-*.patch` 的改动文件列表与 `!359` changes 列表逐项对照，输出交集/差集表。
  - 产物路径：`reports/atl-upstream-follow-*.md`（记录对照表）；若退役，在对应 `patches-userland/atl-webview-*/README.md` 写退役条件（不删历史证据）。
- **上游化对象**：`!359`（第三方；本仓不新开）。
- **门**：只读无门；若回帖或声明退役 = **外发门**。

### S5（P1/P2）OpenXR 唯一解评估：真 runtime（monado / `libopenxr_loader.so.1`）

- **动作**：r96 已判「伪造返回值此路不通」，唯一解 = 宿主侧真 OpenXR runtime。评估能否以独立前缀安装 headless runtime（不动设备、不写系统路径）；若用户批准新容积，则**先撤掉 fork-local forge 补丁**，原样重跑 `oculus_vr_gl2{hittest,tri3d}OXR`。
- **可验证判据**：
  - 命令：`ldconfig -p | grep -i openxr` 或在独立前缀下 `find <prefix> -name 'libopenxr_loader.so*'` 命中；`timeout -k 10 240 bash scripts/atl-run.sh <apk> -t 60`（同一对 APK、同一 profile）。
  - 读数：`stage=5-window` + `attribution=ran_ok`；日志无 `No active XrInstance handle` 自旋（`grep -ac` = 0）、体积不再 GB 级、`atl_rc=0`（不再是 139 或 124 收尸）；若仍失败，记录新的首错作为下一墙。
  - 产物路径：`out/atl-openxr-runtime-2026122x/{oculus_vr_gl2hittestOXR,oculus_vr_gl2tri3dOXR}/{verdict.txt,stages.tsv,raw/atl.log}` + 报告。
- **上游化对象**：`!375` / `#129`（fail-fast 已在飞；真 runtime 本身不是我方补丁）。
- **门**：**人工/新容积门**（下载安装或构建 runtime 改变宿主环境，需用户批准；本轮零设备动作）。

## §4 门清单（外发门 / 人工门 / 环境门 / 本地卫生门）

| 类别 | 事项 | 判据或说明 |
|---|---|---|
| **外发门** | 任何 GitLab `note` / 评论 / resolve 线程 / `push` / force-push / 新 MR / 新 issue / 邮件 | 只读现查不需要门；外发一律先经用户放行，并守 T109 三件前提 + 同仓每轮 ≤1 条 |
| **人工门（硬）** | `!374` / `!375` commit message | Mis012 12-18 原话：`commit messages must be fully human-written`；须人工逐字撰写/确认，不可由 LLM 代笔后再推 |
| **人工门** | `!373` julianwi 线程 resolve/回复；S3 新 issue；任何新 MR | 需用户批准；每轮 ≤1 条 |
| **人工/新容积门** | S5 真 OpenXR runtime 安装/构建 | 改变宿主环境、需下载/构建；需用户批准 |
| **环境门** | 任何重跑（S2/S5） | 只用 vscreen headless profile；不碰 `:0`（r96 SKIP③：无头 Xwayland 可能抢 `:0`，`ATL_HOST_DISPLAY` 兜底须显式避开 `:0`）；不碰设备；外部命令套 `timeout -k` |
| **本地卫生门** | `python3 tools/redline-check.py` 现 rc=1（1 文件 1 命中，见 §5） | 修复二选一：改写 `reports/atl-maintainer-reply-r133-20261219.md:5` 的本机绝对路径为通用措辞，或在 `tools/redline-allowlist.tsv` 登记该文件 1 行；因本任务「不改已有其它报告」，本轮未动，交 owner 裁定。修后判据：`python3 tools/redline-check.py` rc=0 且输出 `REDLINE OK: ...` |

## §5 红线检查记录（本轮必跑）

**命令**：`python3 tools/redline-check.py`

**现查输出（逐字）**：

```
REDLINE FAIL: 1 file(s) exceed frozen baseline
  reports/atl-maintainer-reply-r133-20261219.md: hits=1 > allowed=0
```

**读数**：`rc=1`；违例文件 **1** / 命中 **1** 行；命中行 = 该报告第 5 行（本机绝对路径含设备名，命中 `tools/redline-check.py` 内定义的产品/机型词模式；模式文本见脚本，本文件不复写）；该路径未在 `tools/redline-allowlist.tsv` 登记（allowed=0）。

**本文件自查**（写完本文件后执行，模式从 `tools/redline-check.py` 现读、不在本文件复写）：见 §6 的 `python3` 自查片段 ⇒ 期望 **hits=0**。

**本文件状态**：未本地 commit（工作区未暂存，`git status --short` 仅显示该未跟踪文件）；如后续要 commit，建议中文 conventional 题名 `docs(atl): 新增路线 1 可执行路线报告（上游在飞现查 + 下一步）`，且不 push。

## §6 复现命令总表

```bash
cd /home/xuqianhui/projects/armlinux-atl
# 红线检查（记录 rc + 数字）
python3 tools/redline-check.py; echo rc=$?
# 本文件红线自查（模式从 tools/redline-check.py 现读；期望 hits=0）
python3 - <<'PY'
import re
src = open('tools/redline-check.py').read()
pat = eval(re.search(r'PAT = (re\.compile\(.*?\))', src).group(1))
hits = [i for i, l in enumerate(open('reports/route-plan-20261220-atl.md'), 1) if pat.search(l)]
print('hits=%d' % len(hits), hits)
PY
# 上游只读现查（不打印 token）
set -a; . ~/.config/pi-auto/tokens.env; set +a
timeout -k 5 30 curl -sS -H "PRIVATE-TOKEN: $GITLAB_TOKEN_COM" \
  "https://gitlab.com/api/v4/projects/23475119/repository/branches/master" | jq -c '{sha:.commit.id,date:.commit.committed_date}'
# 工作区状态
git status --short
```

## §7 本轮边界 / 未做

- 只做主机侧只读 + 文档：**未碰设备、未 ssh/adb、未外发/未评论/未 push、未改上游任何 ref、未改系统路径**。
- **未改任何既有报告/补丁/脚本**；本轮唯一写面 = `reports/route-plan-20261220-atl.md`。
- **未重跑任何 APK**（S2/S5 是路线项，不是本轮执行项）；**未投任何新 issue/MR**（S3 是路线项，需外发门）。
- 红线现 rc=1 属既有文件（`reports/atl-maintainer-reply-r133-20261219.md`）的历史遗留，本轮按「不改已有其它报告」纪律只记录不修。
