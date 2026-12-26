# phosh 沉浸模式（应用请求隐藏顶/底栏）上游化草案（2026-12-22）

> 性质：**只读调研 + 本地备料**；2026-12-22 已按用户放行在 `phosh#966` 追加 1 条评论（note `2973966`，见 `SENT.md`）；随后维护者 guidog 回复 note `2973971` 明确落在应用层 `.set_fullscreen()`，**本件已收口（phosh/phoc 无代码改动、未发 MR、未开新 issue、未碰设备）**。
> 主落点：**World/Phosh/phosh#966**（已开同题 issue，我们 2026-12-02 已在该件留言；本草案是在该件下的增量评论，不新开 issue）。
> 外发前仍需：独立复核 + 用户批准 + `upstream-gate check` receipt。

## 0. 结论（先结论）

1. **上游已有同题开件，不能新开**：`phosh#966`（opened 2023-07-06，updated 2026-12-02，`Setting to automatically hide/show top and bottom bars when apps are loaded`）。guidog 2023-09-21 回「We could remember app fullscreen state.」；2026-12-02 我们已在其下留言（note 2953709 / 2953736，讨论底部 home bar 的 `exclusive-zone` 与 Android 手势 inset），guidog note 2953727 / 2953836 指出上游方向 = **允许应用内容延伸到栏下 + insets/cutout 信息 + 栏后 blur**（`phoc!788`、`wlroots!5347`、`GTK!10314`）并**可记住 app fullscreen state**。
2. **“请求隐藏栏”的骨架已经存在**：应用调用 `xdg_toplevel.set_fullscreen` 时，phoc 在 `src/render.c:690-703` 只渲染全屏 view、跳过 TOP 层；`src/cursor.c:787-856` 边缘滑动可短暂 reveal 顶/底栏；`src/output.c:2365-2404` 另外在 layer 聚焦 / OSK / draggable 展开时 reveal；`phoc!752`（merged 2026-01-24）后切换焦点不再 un-fullscreen（`src/seat.c:1337-1341,1386-1389`）。phosh 侧 `top-panel`/`home` 用 `exclusive` 占位（`src/top-panel.c:1136`、`src/home.c:910-914`），`PMS`/pms 的 per-app 设置页已有挂点但**无 fullscreen/immersive 键**（`data/mobi.phosh.shell.gschema.xml` 现查无 fullscreen 键）。
3. **真正缺的不是“隐藏动作”，而是四件语义**：
   - app 页面生命周期内的显式意图（进入媒体/图片/游戏页请求占满，离开退出）——现成答案 = `xdg_toplevel.set_fullscreen`，droidloom 已把 Android `hide(statusBars/navigationBars)` 映射成它；
   - **跨启动 per-app 记忆**（#966 的「remember app fullscreen state」）——未有实现，属于 UX/策略决定，不一定要新协议；
   - **部分隐藏**（只收顶栏或只收底栏、或保持窗口态只隐藏栏）与 **transient reveal 时的 client-visible inset**——`xdg-shell` 当前答不了；上游已有 `xx-cutouts-v1`（experimental）与 `wp#313/#315` 的 `content_focus`/`content_under_shell` 讨论，但未收敛；
   - **OSK**：全屏下已有 reveal shell/OSK 的条件（`output.c:2365-2404`，`phoc!404`），但全屏 view 是否随 OSK 缩是 `phoc#321` 讨论的独立问题，不阻塞“隐藏栏”。
4. **推荐上游化路线**：先复用 `xdg_toplevel.set_fullscreen` 作为显式“沉浸/占满”意图，**不在 phosh 层私有新造协议**；「自动收起」= app 自己在内容页触发，shell 不根据媒体播放/滚动猜。若要 per-app 记忆，用 phosh/pms 现有设置通道（待维护者确认）；若下一步要部分隐藏/insets，先到 wayland-protocols 对齐 `xx-cutouts` / `wp#313` 概念。**本轮只发一条 ≤12 行评论把 3 个决定问清**（`comment-draft.md`）。
5. **维护者裁定（2026-12-22）**：guidog note `2973971` 原话「This can all be done via `.set_fullscreen()`. It's an app thing, not a shell / compositor thing.」⇒ 本件按应用层 `set_fullscreen` 收口；phosh/phoc 与 freedesktop/GTK 依赖线均不因此新增仓库或代码（栏下延伸/insets 仍按既有上游 `GTK!10314` / `wlroots!5347` / `phoc!788` 跟踪）。

## 1. 查重：上游已有 issue/MR

方式：GitLab API v4 匿名直连（`curl --noproxy '*'`，`state=all`、**不限时间**、`in=title,description`，issue + MR 两侧，邻仓 phoc/gmobile/pms + `wayland-protocols` 另扫）。
原始命中：phosh/phoc/gmobile/pms 两轮共 **688 + 211** 条去重命中；wayland-protocols **159** 条去重命中；分支扫描 phosh **15** / phoc **8** 条，关键词命中 **0**。机器证据见 `dedup-evidence.json`。

| 仓 / 件 | 状态 / 最近日期 | 与本题关系 |
|---|---|---|
| **phosh#966** `Setting to automatically hide/show top and bottom bars when apps are loaded` | opened 2023-07-06 / upd 2026-12-02 | **主落点（同题开件）**：按 app 隐藏顶/底栏；guidog 说可记住 app fullscreen state；我们的 12-02 留言与 guidog 的 insets/blur 回复均在此 |
| phosh#965 `Manually toggle top & bottom bars` | closed 2023-09-21 | 手动开关诉求；已关（历史上「默认隐藏」路线未采纳） |
| phosh#747 `Feature Request: Hide Bar when an App is opened.` | closed | 同族历史件；不开新件 |
| phosh#704 `Top and bottom bars don't hide when app enables full screen` | closed → 移到 phoc#250 | 历史沿革 |
| phosh#380 `UI design: In horizontal (landscape) mode the top and bottom bar takes 20% of the screen height` | closed | 损失屏幕空间的用户诉求 |
| phosh#861 `Exit fullscreen mode` | closed | 退出全屏的发现性（对应 `phosh!1584` overview unfullscreen 按钮） |
| phosh#1157 / #1226 `Keep fullscreen state...` / `Fullscreen goes off...` | closed 2024-12 / 2025-04 | 切换 app 掉全屏；由 `phoc!752` 修复（merge 2026-01-24） |
| phosh#1312 / phoc#428 `Full screen image view flickers in nheko` | closed 2026-03 | 全屏图片查看器闪烁；已关 |
| phosh#644 / #767 / #866 | opened | app 检测 mobile 模式 / 栏手势可发现性 / 阈值可调（非协议核心，仅相邻诉求） |
| phoc#321 `Default to fullscreen mode (efficient screen usage)` | closed 2023-07-05 | 默认全屏/OSK 不缩全屏的诉求；未采纳默认全屏 |
| phoc#250 `Top and bottom bars don't hide when X11 app enables full screen` | closed 2024-12-29 | XWayland fullscreen；已由 `wlr_xwayland_surface_set_fullscreen` 修好 |
| phoc#237 `Enable app-drawer widget at the bottom to autohide` | opened 2021-11-15 | 底部栏自动收起的早期诉求（含 Waydroid 底部按键被挡） |
| phoc#385 `Bottom bar gesture to bring the whole screen down...` | opened 2024-12-16 | 底部栏手势（相邻，非沉浸） |
| phoc#341 `Allow to avoid notch for fullscreen surfaces` | opened 2023-10-08 | 全屏挖孔避让（`xx-cutouts` 同族） |
| phoc!58 / !114 / !380 / !404 / !594 | merged 2019–2024 | fullscreen 下 reveal/hide shell、聚焦/拖拽 reveal、OSK 请求键盘 reveal、scanout 前检查 shell reveal |
| **phoc!752** `seat: Don't unfullscreen view when they lose focus` | merged 2026-01-24 | 焦点切换保持 fullscreen（`seat.c:1337-1341,1386-1389` 现查） |
| **phoc!788** `Draft: Allow to blur textures` | opened（upd 2026-08-04） | 栏后 blur（guidog 在 #966 引用的 readability 前提）；配套 `wlroots!5347` |
| phoc!819 `desktop: Also check whether TOP layer covers output for view visibility` | opened 2026-10-17 | TOP 层覆盖与 view 可见性（相邻） |
| phosh!1073 / !1584 / !1597 / !1206 | merged 2022–2025 | 顶栏让全屏/模态、overview 退全屏按钮、顶栏背景、home bar 40→15 px |
| phosh!931 `Draft: home: Anchor to all four edges and explicitly set exclusive zone anchor` | opened Draft 2021-11-01 | home bar exclusive-zone 重构，长期 Draft；动 exclusive-zone 前必读 |
| wayland-protocols #87 / !372 / **!487** / !494 | #87 open；!487 merged 2026-01-16；!494 open | `xx-cutouts-v1`（experimental，硬件 cutout/notch/corner；phoc 已有 `protocols/xx-cutouts-v1.xml`）；!494 扩到 layer surface。**语义是硬件 cutout，不是系统栏** |
| wayland-protocols **#313 / #315 / #340** | #313 open（upd 2026-11-17）；#315 closed | 社区大提案 `App-Shell Integration`：`content_focus`（`set_shell_hiding` 1=全隐藏/2=只留状态栏）、`content_under_shell`（`shell_covers` 上报覆盖尺寸）、`interface_sync`；**未收敛、部分件关闭**，只能作为既有设计讨论引用 |
| **GTK!10314** `Draft: Insets, take 1` | opened Draft | 通用 widget inset API + 只接 `xx-cutouts-v1`；guidog 在 #966 点名「apps can extend into the bottom bar area once GTK implements insets」 |
| `wlroots!5347` | 见 guidog note 2953727 | blur 所需 texture-from-attribs 缺口；`phoc!788` 依赖 |

## 2. 我们之前的相关内容（防重/接续）

- `phosh/external/projects/armlinux-phosh/archive/20261219-reports-old/phosh-gesture-bar-issue-20261202.md`：底部 home bar 的 `exclusive-zone`/`.p-solid` 实测与上游查重（#719/#1008/#966/#965/phoc#321/#250/!931）；已在 #966 发过 12-02 评论。
- `phosh/ux/nav-343/drafts/wayland-nav-343-20261204/README.md`、`phosh/ux/nav-343/drafts/wayland-navigation-intent-20261129/README.md`：`#343` 返回意图协议；**与本题不同轴**（导航 back/forward 意图不是系统栏显隐，不要混进 #343）。
- `phosh/external/projects/armlinux-phosh/archive/20261219-reports-old/phosh-touch-ux-gap-vs-ios-android-harmony-20261201.md`：Android 触屏交互缺口矩阵（旋转建议/手势/全屏等参照）；未展开沉浸栏协议。
- `droidloom/.../docs/contracts/navigation-insets.md`：Android app 的 `WindowInsetsController` 无法隐藏宿主栏；宿主栏与手势由 host 负责，Android `hide(statusBars())` 请求上送后由 presenter 转成宿主 `xdg_toplevel.set_fullscreen`；宿主 `DenialMessage::Insets` 是另一层未来事项。
- `droidloom/.../docs/native-app-integration.md`：`SetFullscreen`（协议 1.13 `TASK_FULLSCREEN`）在手机布局/`mobile` 会话调 `xdg_toplevel.set_fullscreen`/`unset_fullscreen`；桌面模式不转发（上游 droidloom#76 是桌面 opt-out 的另一诉求，与本草案不冲突）。
- 源码现查（main 与本仓 0.59 同步树核对）：phosh `src/home.c:910-914`、`src/top-panel.c:1136`、`src/toplevel.c:123,464-471`、`src/shell.c:2443-2454`；phoc `src/render.c:690-703`、`src/output.c:2365-2404`、`src/cursor.c:787-856`、`src/view.c:298-305,1043-1097`、`src/seat.c:1337-1341,1386-1389`。

## 3. 设计意图（建议）

**一句话**：沉浸 = **应用对当前内容页占满显示器的显式意图**；shell 负责把顶/底栏收起并以边缘手势提供短暂 reveal，用户始终保留退出路径；不把“猜内容”写进 shell。

### 3.1 Android 对照与本机映射

- Android：`WindowInsetsController.hide(systemBars())`（可分别 `statusBars()` / `navigationBars()`）+ `BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE`（边缘滑动暂时显示，不重排内容）；`setDecorFitsSystemWindows(false)`/insets 做 edge-to-edge；视频/图库/游戏在进入页面时主动调用。
- 我们的映射：droidloom 已把 `hide(statusBars())`/`FLAG_FULLSCREEN` → `SetFullscreen` → 宿主 `xdg_toplevel.set_fullscreen`；离开页面 `unset_fullscreen`。因此 phosh/phoc 这侧**先接住 xdg-shell fullscreen 语义**即可覆盖容器 app 的主流沉浸场景。

### 3.2 状态模型（per toplevel）

| 态 | 栏/几何 | 输入与恢复 | 现有实现 |
|---|---|---|---|
| `normal` | 顶/底栏可见，各占 exclusive zone（32/15 逻辑 px） | 栏可拖拽/点按；最大化窗口吃 usable area | `home.c:910-914`、`top-panel.c:1136`、`shell.c:2443-2454` |
| `immersive/fullscreen` | 栏存在但不合成；view 占满输出；app 收到 xdg `fullscreen` configure | 边缘滑入 → transient reveal；用户可退出（手势/按钮/快捷键） | `render.c:690-703`；`view.c:1043-1097`；`phoc!752` 保持状态 |
| `transient reveal` | TOP 层叠画在全屏 view 之上，**不 resize/reconfigure 客户端** | 手指/指针贴边、OSK 聚焦文本、draggable 展开、聚焦 layer 都会 reveal；离开边缘/交互后收回 | `cursor.c:787-856`；`output.c:2365-2404`；`phoc!58/!114/!404/!594` |
| `edge-to-edge under visible bars`（另一轴，未来） | 栏仍显示但透明/blur，内容画到栏下 | 客户端按 compositor 给的 cover/inset 避让 | 上游未收敛：`xx-cutouts` + GTK!10314 + `phoc!788` |

### 3.3 触发/退出/特征边界

- **进入（主路径）**：app 在视频/图片/游戏/阅读等需要占满的页面调用 `set_fullscreen`；离开页面 `unset_fullscreen`。**应用自己知道页面语义**，不让 shell 根据 MPRIS/视频/滚动自动猜（误判高、不可预测、也不可测试）。
- **进入（可选策略）**：用户显式设置「此 app 默认隐藏栏/全屏」或「记住上次状态」——对应 #966 的 per-app 记忆；建议挂 pms 的 per-app 面板（已有 `MsApplicationSettingsSection` 挂点）而非新增协议，**是否跨启动记忆待维护者表态**。
- **退出/兜底**：app `unset_fullscreen`；用户边缘滑出顶栏/底栏进入 panel/overview；overview 里的 unfullscreen 按钮（`phosh!1584`）；键盘 `toggle-fullscreen`；切换到别的 app 时全屏 view 保留状态、重新聚焦时恢复（`phoc!752`）。
- **仅收顶栏或仅收底栏**：`xdg_toplevel.fullscreen` 无此表达；Android 可分别 hide。若上游确认需要，走 wayland-protocols（现有 `wp#313/#315` 的 `set_shell_hiding` 只有「全隐藏 / 除状态栏外全隐藏」且是社区大提案；不要先落成 phoc 私有协议——`phoc!829` 的教训）。
- **transient reveal 的 inset**：纯沉浸（栏全隐）时客户端用全屏即可，只需避开硬件 cutout（`xx-cutouts-v1`）；栏短暂 reveal 时采用「overlay 不重排」与 Android 一致。若要做“栏可见时可延伸到栏下”，需要 compositor→client 的 cover/inset（GTK!10314 的 insets 目前只接 `xx-cutouts`；`pms`/phosh 自己不存在这条通道），**不阻塞本轮隐藏栏**。
- **OSK/挖孔**：全屏下文本焦点弹 OSK 会 reveal shell/OSK（`output.c:2365-2404`）；是否缩小全屏 view 见 `phoc#321` 的旧诉求，单列 follow-up；挖孔由 `xx-cutouts` 方向处理，`phoc#341` 仍开。

## 4. 上游化路线与落点（推荐顺序）

1. **现在（本轮草案）**：在 `phosh#966` 追加一条 ≤12 行评论（`comment-draft.md`），问清 3 个决定：
   - 内容页要占满时是直接用 `xdg_toplevel.set_fullscreen`（离开页 unset），还是要单独的 per-toplevel「hide bars」态？
   - 若用 set_fullscreen，剩余缺口是**跨启动 per-app 记忆**（#966）还是还包括**只收顶/底单边**？
   - transient reveal 是否要给客户端 covered-edge inset（接 GTK insets/`xx-cutouts`），还是先接受 overlay 不重排？
   - 同时说明无需等新协议即可覆盖 droidloom/Android 的 `hide(systemBars)` 映射。
2. **维护者答“全屏即可”**：落在 phosh/phoc——只考虑 per-app 记忆/设置（若有共识）+ 测试（全屏切焦点、边缘 reveal、OSK、退出）；不新增协议。
3. **维护者答“需要单独 hide-bars/单边隐藏”**：先在 `wayland-protocols` 开/并入既有讨论（对齐 `#313`/`#315`、`#340` 与 insets 工作），再动 phoc/phosh；不在 phosh 仓造私有协议。
4. **维护者答“要做栏下延伸/inset”**：跟随上游 insets（`GTK!10314`、`xx-cutouts` extension）+ `phoc!788`/`wlroots!5347` blur；`#966` 里已有这条线，不重复开题。

## 5. 未决问题（维护者 2026-12-22 已答第 1–2 题：均为应用层 set_fullscreen；其余仍按各自上游线跟踪）

1. **状态归属**：用现有 `xdg_toplevel.fullscreen` 还是另立 per-toplevel hide-bars 状态？是否允许只隐藏单边？
2. **持久化**：`remember app fullscreen state` 是跨启动 per-app 偏好（phosh/pms 设置），还是仅运行期窗口状态（`phoc!752` 已解决）？
3. **insets 时机**：transient reveal 时是否需要给客户端 covered-edge 尺寸；由 `xx-cutouts` 扩展还是新协议？是否等 GTK insets 落地。
4. **OSK/挖孔**：全屏 + OSK 是否要缩内容（`phoc#321`）；全屏挖孔避让是否并入 `phoc#341`（不是隐藏栏的前置）。

## 6. 草案与机器证据

- `comment-draft.md`：拟发到 `phosh#966` 的英文短评论（**NOT SENT**；≤12 行，含 `Assisted-by:`）。
- `dedup-evidence.json`：GitLab API 实查命中（phosh 主仓 + phoc 邻仓），`state=all/all_time=true/branches_scanned=true`，含本次 `attach` 决策所需的命中列表。
- `channel-evidence.json`：`upstream-gate probe --forge gitlab --repo World/Phosh/phosh` 原始输出。
- `flood-evidence.json`：我方近 24h/7d 投递/评论计数（均 0；作者 `xuqianhui1001` 现有 3 个 MR：2 open / 1 closed，无 merged）。
- 本地检查：新文件按 `upstream-pr-etiquette` 红线词表 grep = 0 命中（产品/机型标识不落盘；旧根 `redline-check.py` 门已拆除，本轮按同规则自行 grep）；`upstream-gate check --kind reply --offline` = **rc=0, FAIL=0, WARN=2**（U1 正文只写 `phosh/phoc` 未写全仓路径；U10 评论未加 Signed-off-by），SKIP=1（U13 缺 `scripts/mail-style-audit.py` 后端）。草案经独立复核 + 用户批准后才可外发；发前补 `upstream-gate` receipt。

## 7. 证据来源（可复跑）

```bash
# 上游全量查重（匿名直连，绕过本机代理）
curl --noproxy '*' --get 'https://gitlab.gnome.org/api/v4/projects/16747/issues' \
  -d 'search=fullscreen' -d 'state=all' -d 'per_page=100' -d 'in=title,description'
# 同法扫 World/Phosh/phoc(16763)、gmobile(22559)、phosh-mobile-settings(21486) 的 issues 与 merge_requests
# wayland-protocols 扫 projects/wayland%2Fwayland-protocols/{issues,merge_requests}（freedesktop API）
# 关键件现查（2026-12-22）：phosh#966 work_items/966 页面（comments 可见）；phoc#250/#321/#386/#428；wp#313/#315/#340；wp!372/!487/!494；GTK!10314 diff；phoc!788 diff
```

关键行号（上游 `main` 2026-12-22 现查；0.59 同步树一致）：
- phosh `src/home.c:910-914`（home bar `exclusive-zone`/`exclusive`）；`src/top-panel.c:1136`（top panel `exclusive`）；`src/shell.c:2443-2454`（usable area 扣 32+15）；`src/toplevel.c:123,464-471`（fullscreen 状态/请求）。
- phoc `src/render.c:690-703`（全屏时 TOP 层仅在 shell reveal 时渲染）；`src/output.c:2365-2404`（`should_reveal_shell`）；`src/cursor.c:787-856`（边缘 reveal 阈值/force）；`src/view.c:298-305,1043-1097`（request_fullscreen / set_fullscreen）；`src/seat.c:1337-1341,1386-1389`（焦点切换保持 fullscreen，`phoc!752`）。
- 上游协议：`protocols/xx-cutouts-v1.xml`（phoc 已带，实验性硬件 cutout）；`droidloom/.../docs/contracts/navigation-insets.md` 与 `native-app-integration.md`（Android `hide` → 宿主 `set_fullscreen` 映射）。
