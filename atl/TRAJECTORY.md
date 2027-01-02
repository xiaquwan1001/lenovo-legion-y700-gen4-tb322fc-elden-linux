# armlinux-atl — TRAJECTORY（方向 / 判据 / 未决）

> 本文只保留方向决策、判据与未决；提交/文件/报告计数与阶段流水不入本文，统一用 `git log` / `git ls-files` 现场生成。
> 旧版流水可从 git 历史复核：`git log -p -- TRAJECTORY.md`。

## 1. 方向与边界

- ATL（Android Translation Layer）通用上游跟进仓：上游补丁系列、功能探针/复现/构建脚本、历史报告。
- 收 ATL 通用主题目录（`atl/` 下按功能面分 `webview/` `clipboard/` `opensles-audio/` `openxr/` `api-impl/` `runtime/`，另有任务目录 `open-mrs-rework-20261226/`、主题根 `reports/` `scripts/` 与 `archive/`）；droidloom/Waydroid 运行时、设备镜像、设备 profile 留源仓/别处（溯源与边界用 `git log -3 -- atl/MIGRATION.md atl/README.md` 复核）。

## 2. 关键决策与路线

1. **通用仓边界与报告纪律**：报告头部均声明“零设备动作/零外发/不改系统路径”的纪律。
2. **判据纪律 = 单变量 A/B + 阴性对照**：同一 APK、同 profile、只差 ATL 前一/两个产物或只差一个环境变量；基线前缀先前只读，新前缀一次性 `cp -a` 后替换单件。
3. **诚实标注与证伪优先**：OpenXR fail-fast 未达端到端判据如实标注；“伪造 OpenXR 返回值”得到假绿后判死；上一轮 MediaCodec FAIL 判为“判据自伤”；T108 输入 ABI 假说被推翻；补丁不冒充功能修复。
4. **P0 自编链脚本化**：`atl-p0-build.sh` 五步（wolfssl → bionic_translation → art_standalone → ATL → libopensles-standalone），前缀只落用户目录不落系统路径；step4 加严第二条判据（`atl-wrap-repro.sh --check` 缺项=0），堵住“源树打了补丁但没重编”。
5. **上游化流程**：投前 `state=all` 全量落盘查重、核贡献要求（无 CONTRIBUTING、CI 仅 clang-format dry-run、无 DCO/Signed-off-by 硬线——SOB 仅内核路线要求，ATL 不要求）、同版本 clang-format 门；上游目前未对我方 MR/issue 施加频率约束，不再自限「每仓每轮 ≤1 条」，按候选证据成熟度逐件投 Draft（2026-12-22 用户口径）；MR/issue 台账见 `reports/atl-*`；路线裁决例 `!369` 走“拒绝”，不默认建 X11 子窗。
6. **明确不自研的路线**：`sample_unity_app` 的 Vulkan WSI 不自研；limbus 用 ATL 替代 droidloom 被三重否决。
7. **迁移后红线治理**：通用代码不写产品/机型特例；清理限于可证明安全处，不动设备侧已安装的二进制/服务/包名、不改历史 `reports/` 证据、不改 patch 的 `From:`/`Origin:` 元数据。
8. **不绕开能推进的项（2026-12-22 用户决策，kb id=669）**：只要还有能推进的项就全部走通；上游 MR 在闭环前保持 Draft（`!379` 已转 Draft），闭环 = arm64 运行时上机 + 已知缺口修复 + 独立 reviewer 复核规范。

## 3. 判据与红线

- 判据必须可机判且带阴性对照；名义通过不等于严格通过（剔除伪造 OpenXR 假绿后的严格口径为准）。
- 通用代码/文档不写产品/机型特例。

## 4. 未决与后续

- **WebView JS 对话框 MR**：**`!379`（Draft，r136 commit `6f34527d`）**，2026-12-22 首投、r135 增第二 commit、r136 修首轮三条 nit（`JsResult` volatile、嵌套取消注释、50 ms 分片改单嵌套 loop + deadline + wait-id 匹配 quit）；6 文件 **+306/−1**（0002 为 +192/−10），CI 3233083422 success，门禁 r136 receipt rc=0（PASS 21 / FAIL 0 / WARN 0 / SKIP 0）；基于真实 APK 卡点（Accelerrace，宿主 vscreen + arm64 平板 headless weston 实测弹窗/无 abort/30s 超时；x86 点击 OK 实测 confirm→reload）。
- **相邻缺口新 MR**：**`!383`（Draft，`2bde3cc0`）`AlertDialog.Builder.setOnDismissListener`**（1 文件 +6；CI 3232906153 success；门禁 rc=0 PASS 20/WARN 1（U4 仅命中自有 !379））2026-12-22 投出；`WebViewClient` API 对齐（`atl/webview/patches/atl-webview-client-r135-20261222/`）仍缺独立 after 证据且 `!359` 未合并，待后续。
- **2026-12-26 8 个 open MR 本地整改（未外发）**：`atl/open-mrs-rework-20261226/`（审计 8 件，整改 6 件：`!383` 删调试 `System.out.println` → **+5/−0**、`!373` resolve/描述改稿、`!374`/`!375`/`!376`/`!379` message 短文化 + 干净分支，6 分支 `git am`/`ninja` 144/144/clang-format 全 rc=0）；`!383` rework jar 在 arm64 设备 headless weston **dialog-path PASS**（`device/reports/device-tests-atl-gtk-misc-20261226.md` §2），当时不能区分按钮和关闭回调。[1 月 2 日 arm64 同件独立计数](reports/atl-dialog-dismiss-device-20270102.md)：OK、Cancel 各一次 `performClick`，同实例 `onClick` 各 1、`onDismiss` 各 2，重复未解，非手指测试；外发动作（push/描述 PUT/resolve/回帖/转 ready）全部待放行，commit message 须人工逐字重写（人工门）。
- **!383 来源观测**：[arm64 单窗三臂](reports/atl-dialog-dismiss-device-20270102.md#arm64-三臂实录) 3/3 可对账。OK、Cancel 各点一次，在请求 1 的 `nativeClose` 内同实例重入请求 2，两请求各派发一次；无按钮 `hide()` 从 0 回入 1，只派发一次。恰好一次 **1/3**，检查器 10，撤场 0。[宿主](reports/atl-dialog-dismiss-device-20270102.md#三臂来源观测)前 54 行一致，分母另计。重复未解，不能归因为 !383 引入。**[离线候选不放行](reports/atl-dialog-dismiss-device-20270102.md#宿主候选与后继关闭反例)**：宿主候选首次关闭 3/3，但原实例再显示后独立 `dismiss()` 虽通知一次，1.5 s 后仍可见（原版也仍可见）。后继关闭 0/1，不以回调替代可见性；`c48902` 候选 arm64 0/3，未转 ready。[独立 GTK4](reports/atl-dialog-dismiss-device-20270102.md#独立-gtk4-首关与再显示中止)首关后原对象仍在但已退出顶层列表，再显示前快照后进程中止；第二次关闭和仅隐藏对照均无样本，原因未证实，原卡不派。[异常诊断与清场](reports/atl-dialog-dismiss-device-20270102.md#离线异常诊断和清场)合成回归普通、优化各 14/14（含回执缺行叠加服务退场诊断）；未重跑，原件仍在第 12 行拒收。
- **探针/工具**：五臂含 `dialog-falseclient`（`--self-test` 81/81，证据 `git log -3 -- atl/runtime/reports/atl-falseclient-20261222.md atl/webview/reports/atl-nits-20261222.md`）；`--build-prefix` 现按 `PATCHES` 打 0001+0002 且遇软链前缀 rc=2 防写穿历史证据。
- **OpenXR**：墙在“没有真 OpenXR runtime”而非 ATL 桩本身；`!375`（fail-fast）与 `#129` 等维护者响应；“伪造返回值”不可取。
- **上游 rebase/查重**：2026-12-26 只读复核 `!368`/`!369` 已在 `master@2db81583` 上、无冲突/无未 resolve 线程/无需整改（`atl/open-mrs-rework-20261226/mr368/README.md`、`mr369/README.md`）；第三方 `!359`（WebView JS 接口/console）与本仓 r110/r116/r121 面重叠，按 `#802` 不新开，待其合并后本仓三件优先转退役/回帖（证据 `git log -3 -- atl/webview/reports/atl-feature-upstream-r127-20261217.md`）。
- **能力矩阵余项**：MediaCodec 完整面、多进程、32 位等未覆盖行；WebView 仍有能力矩阵余项待逐轮清理。
- **桌面集成**：默认前缀恢复属本机状态、未入库；`atl-desktop.sh --install/--run` 已能按 `.desktop` 实跑。
- **红线清理**：历史 `reports/`、`LICENSE`、patch `From:` 元数据与 `README/MIGRATION` 的迁移来源叙述保持原样。

## 5. 时间线入口与证据指针

- 完整提交史：`git log --reverse --date=short --pretty=format:'%h %ad %s'`；文件级改动：`git log --reverse --stat`。
- 迁移来源/源仓（未改）：`git log -3 -- atl/MIGRATION.md atl/README.md`。
- 仓内按功能面分节：`atl/webview/`（补丁/脚本/报告/artifacts）、`atl/clipboard/`、`atl/opensles-audio/`、`atl/openxr/`、`atl/api-impl/`（补丁/草稿/脚本/探针）、`atl/runtime/`（补丁/草稿/脚本/报告）；上游整备任务 `atl/open-mrs-rework-20261226/`；主题根跨面板 `atl/reports/`（轮次报告+sends+artifacts）；脚本全部随功能面入各节；归档：`atl/archive/`。
