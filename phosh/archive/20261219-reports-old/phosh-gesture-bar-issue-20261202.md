# Research: phosh 底部手势条（home bar）占用/遮挡 app 底部像素 — 上游 issue 备料

调查窗口：2026-12-02。设备只读取样（ssh root@192.168.7.1，未改任何状态；截图落设备 `/tmp/shot-1796193548.png`、本机 `/tmp/shot-device.png` 与裁片 `/tmp/shot-bottom.png`）。

## Summary

phosh 0.59 的底部「手势条」不是 phoc 画的，而是 **phosh 的 `PhoshHome` layer-shell surface**：anchor 底/左/右、layer=TOP、高 `PHOSH_HOME_BAR_HEIGHT = 15` 逻辑 px，并显式把 `exclusive-zone` 设成 15（`src/home.c:896`），因此 phoc 的 workarea 被真正扣除 15 px，最大化窗口**结束在条的上沿**；条本身用 `.p-solid`（`@phosh_bg_color`，暗色主题=纯黑）整幅填色，所以视觉上是一条压在画面下的黑带。设备实测（1904x3040 @ scale 3）：顶栏 96 px、app 窗口 96…2995、黑带 2996…3041 共 **46 px**、白色胶囊 438×10 px。也就是说：**对最大化窗口并不存在「像素被覆盖」，存在的是「15 px 被布局保留 + 不透明填充」**——这一点必须先纠正，否则按「occlusion」写 issue 会被维护者驳回。上游没有同题 issue（最接近的是已关的 phosh#719「底部空间太宽」——结论是把条从 40 缩到 15，以及仍开着的 phosh#966「按 app 隐藏顶/底栏」）。

## Findings

### A) 事实层：这个条是什么、怎么实现的

1. **它是 phosh 的 layer-shell surface，不是 phoc 绘制的。**
   `phosh_home_new()` 以 `layer=ZWLR_LAYER_SHELL_V1_LAYER_TOP`、`anchor=BOTTOM|LEFT|RIGHT`、`kbd-interactivity=FALSE`、`namespace="phosh home"`、`exclusive-zone=PHOSH_HOME_BAR_HEIGHT`、`exclusive=PHOSH_HOME_BAR_HEIGHT` 创建。
   证据：`build/sync-phosh-20261129/src/home.c:881-902`（属性块 894–901）。支撑：直接证据。置信：高。
   phoc 侧只有 `src/layer-shell.c` / `src/layer-shell-effects.c` 的**通用** layer-shell 与 draggable-layer 实现，没有任何 "gesture bar / home indicator" 代码（`grep -rn "gesture\|home_indicator" build/sync-phoc-20261129/src` 只命中 `gesture-*.c`（滑动/捏合识器）与 back-gesture 的左右边缘，没有底部条）。置信：高。

2. **高度 = 15 逻辑 px，写死在头文件，UI 里也硬编码 15。**
   `src/home.h:16` `#define PHOSH_HOME_BAR_HEIGHT 15`；`src/ui/home.ui:19,37` `<property name="height-request">15</property>`；顶栏对照 `src/top-panel.h:16` `PHOSH_TOP_BAR_HEIGHT 32`。支撑：直接证据。置信：高。

3. **背景/alpha 从哪来：CSS，不是 phoc。** 折叠且未拖动时给 `evbox_home_bar` 加 `p-solid` 类，`.p-solid { background-color: @phosh_bg_color; }`，暗色主题 `@define-color phosh_bg_color black;` → 整条纯黑、完全不透明。
   证据：`src/home.c:98-111`（`phosh_home_update_home_bar`，`solid = use_background && FOLDED && !moving`）、`src/stylesheet/common.css:1152`、`src/stylesheet/adwaita-dark.css:4`。支撑：直接证据（代码）+ 设备实测（见 5）。置信：高。
   高对比主题走另一支：`src/home.c:724-727` `use_background = !high_contrast`，且 `adwaita-hc-light.css:24` 给 `#home-bar` 加 inset 描边。

4. **条上的「胶囊」是一张 150×15 的图标。** `#powerbar { background: -gtk-recolor(url('…/input-powerbar-symbolic.svg')); background-size: 150px 15px; }`（`src/stylesheet/common.css:264-268`），screenshot 实测 438×10 物理 px（438/3≈146 逻辑，与 150 吻合）。支撑：直接证据。置信：高。

5. **设备实测数字（scale 3，DSI-1，mode 1904x3040，grim 出图 1904x3042）：**
   - 顶栏黑区 y=0…95（96 px = 32 逻辑 ×3）；
   - app 窗口 y=96…2995，高 2900 px ≈ 967 逻辑 = 1014 − 32 − 15（1014 为 buffer 逻辑高，见注）；
   - home bar 黑带 y=2996…3041，**46 px**，全宽同一颜色 `(0,0,0)`（整行只有一个颜色值），白胶囊 438×10 居中；
   - app 窗口底沿正好停在黑带上沿 ⇒ **最大化窗口没有一像素被盖住，是被 workarea 扣掉了**。
   支撑：直接证据（`/tmp/shot-device.png` 逐行取色）。置信：高。
   注：mode 3040 vs buffer 3042 = phoc 在 scale 3 下的取整（`wlr-randr` 报 `Scale: 3.000000`，`Mode 1904x3040`），因此黑带 46 px 而非精确 45。属于旁支观察（与 phoc#388「rounding artifacts」同类），不影响结论。

6. **exclusive zone 如何在 phoc 侧变成 15 px：** 折叠时 phosh 给 draggable surface 设 `margin.bottom = -height + 15`（`src/home.c:196-199` `get_margin()`），phoc 把 `exclusive_zone` 反算成 `-margin + drag_surface->current.exclusive`（`build/sync-phoc-20261129/src/layer-shell-effects.c:1055`，另一处 1329），而排布时 `apply_exclusive()` 用的是 `exclusive + margin`（`src/layer-shell.c:75-80`），两项相加正好余 15；usable_area 每次 arrange 从整屏重算并落到 `output->usable_area`（`src/layer-shell.c:295-303`）。最大化窗口的盒子直接取 `output->usable_area`（`src/view.c:824-831`）。支撑：直接证据（代码）+ 5 的实测数字吻合。置信：高。

7. **这一条同时也是输入目标：占 15 px 的触摸/点击。** home surface 是普通 wl_surface，phosh 只对 `self->background` 设过输入区域（`src/home.c` 内 `gtk_widget_input_shape_combine_region` 仅用于 background），条上点击触发 `on_home_released`（`src/ui/home.ui` 的 `GtkGestureMultiPress`）。因此 app 即使画到那里也拿不到该区域的点击，且 phoc 的 back-gesture 边缘识别只管左右（`src/gesture-edge-swipe.c:60-63` 枚举只有 LEFT/RIGHT），底部完全由这条 draggable surface 承担上划。（输入区域没有显式收窄 = 由代码结构推断，未做 hit-test 实验）：interpretation。置信：中高。

8. **本条不是我们的本地补丁造成的。** `build/sync-phosh-20261129` 相对 tag v0.59.0 的改动只有 `src/monitor-manager.c`、`src/rotation-manager.c`（`git diff --stat`），`home.c`/`stylesheet` 全新；`build/sync-phoc-20261129` 的改动只有 IME 相关（`input-method-relay.c`、`input-popup.c`、`main.c` 与 `output.c` 里的 `fprintf` 诊断），渲染顺序与 layer 逻辑未动（`git diff src/output.c` 仅 3 行 stderr 打印）。设备在跑的 phoc 是 `/usr/local/lib/phoc-ime-20261129/phoc -v` 报 0.59.0，而 dpkg 包 `phoc 0.46.0-1` 已被 divert（`ps`/`dpkg -l` 现查）。支撑：直接证据。置信：高。**结论：所观察行为 = 上游 0.59 原样。**

9. **全屏 app 的情形（回答「会不会真被盖」的另一半）：** 有 fullscreen view 时渲染只画 fullscreen view，TOP 层只在 `phoc_output_has_shell_revealed()` 为真时才叠上去（`build/sync-phoc-20261129/src/render.c:689-718`）。所以全屏 app 不会看到手势条；被压住的情况只可能发生在我们没有观察到的「非最大化、非全屏、几何被摆放到底部」的窗口上。支撑：直接证据（代码）+ 未实测（无 PiliPlus 在跑，未启动以保持只读）。置信：中高。

### B) 上游现状（GitLab `World/Phosh/phosh` = project 16747，`phoc` = 16763）

检索方式（可复现，匿名 API，`state=all`、**不限时间**、`in=title,description`）：
```
curl --get "https://gitlab.gnome.org/api/v4/projects/16747/issues" \
  -d "search=<kw>" -d "state=all" -d "per_page=20"
```
关键词（同义词 ≥3 组，issue 与 MR 两侧）：`home bar` / `gesture bar` / `home indicator` / `bottom bar` / `exclusive zone` / `exclusive` / `workarea` / `usable area` / `transparent` / `translucent` / `inset` / `safe area` / `screen space` / `hide the bars` / `cut off bottom` / `overlap` / `fullscreen` / `behind the bar`。

命中与状态（按相关度）：

1. **phosh#719**（closed 2022-02-03）"The space at the bottom of the phosh shell is unnecessarily too wide…" — 同题历史件，期望是「减少底部占用」。原始描述："The bottom bar … is unnecessarily too wide, cutting of screen-estate." 结果走向 = 把条缩小（见下条），不是改成浮层。URL https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/719 。支撑：直接证据（description）。
2. **phosh#1008**（closed 2023-11-27）"Prevent bottom-bar to become too small on different scalings or devices" — 记录 `!1206` 把底部条从 40px 改成 15px（"the bottom-bar is resized from 40px to 15px with 200% screen scale in mind"）。URL …/work_items/1008 。直接证据。
3. **phosh#966**（**opened** 2023-07-06）"Setting to automatically hide/show top and bottom bars when apps are loaded" — 现存最接近的诉求（按 app 隐藏，从而让出空间），仍开着、无里程碑。URL …/work_items/966 。直接证据。
4. **phosh#965**（closed 2023-07-06）"Manually toggle top & bottom bars"；**phoc#321**（closed 2023-07-05）"Default to fullscreen mode (efficient screen usage)"（原话抱怨 "you lose >10% of the screen to said bars"）— 均关闭，说明「默认全屏/默认隐藏」路线历史上未被采纳。URLs …/work_items/965 、 https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/321 。直接证据。
5. **phosh!931**（**opened**, Draft, 2021-11-01）"home: Anchor to all four edges and explicitly set exclusive zone anchor"（依赖 phoc!294，`Fixes #422`）— 说明 exclusive-zone/anchor 这块 2021 年就动过、仍是 draft。URL …/merge_requests/931 。直接证据（MR 元数据经列表 API 取得）。
6. **phoc#41**（closed 2019）"Don't place windows beneath exclusive panels"、**phoc#250**（closed）"Top and bottom bars don't hide when X11 app enables full screen" — 语义沿革。直接证据。
7. **phosh!1611**（merged 2025-01-15）"panels: Restyle only the home bar on state changes"、**phosh!1262**（merged 2023-05-19）"Use background in overview" — 条的样式最近一次被动过（与现 `.p-solid` 行为直接相关）。直接证据（MR 列表 API）。

**没有找到**任何 issue/MR 报告「最大化窗口底部像素被手势条遮盖」或「手势条应该透明悬浮、不占布局」。也就是说请求本身是新话题，但**同族历史件齐全**（#719/#1008 定性为"宽度问题"、#966 定性为"隐藏开关问题"）——按 `.pi/skills/upstream-pr-etiquette/SKILL.md` §1.6，正确做法是**先在 #966 或 #719 里增量发言**并引用它们，而不是假装空白。

### C) 方案评估（Wayland 下的可行路径）

前提事实：客户端能拿到的唯一「inset」信号就是 workarea = 输出减去 exclusive zone（phoc `src/layer-shell.c:295-303` + `src/view.c:824-831`）；xdg-shell 里客户端**没有**「我要画到 exclusive zone 下面、但请告诉我 inset 多少」的表达方式。（无标准 API = 直接事实；「所以没有任何纯客户端做法」= 由该事实得出的推论。）置信：高。

- **路径 1（推荐问上游）：条改为非独占 —— `exclusive-zone = 0` + 只画胶囊。**
  代价：一行属性 + 去掉 `.p-solid` 填充（`src/home.c:896`、`src/home.c:98-111`）；phosh 自己的 usable-area 数学是**另写死**的一份（`src/shell.c:2443` 用 `PHOSH_TOP_BAR_HEIGHT`/`PHOSH_HOME_BAR_HEIGHT` 算 overview/background 用到的区域），改独占后这两处必须同步，否则 overview/缩略图会错位（`src/home.c:302`、`src/overview.c:128` 都吃这个值）。风险：①条仍是 TOP 层且**吞掉**那 15 px 的点击（见 A-7），app 的底部按钮照样点不到——只是「看得见点不到」，可能比现在更糟；②胶囊是白色符号，浅色 app 上对比度不足；③底部上划这块"鼓起"区域是唯一 discoverable 的 home 手势区，缩小/透明化触及设计取舍。属于**上游合理请求**（用户可见收益明确：多 15 px 内容 + 与 Android 预期一致），但必须同时回答输入问题。
- **路径 2（真正的 Android 语义）：新增客户端可见的 gesture inset。**
  Android 的做法是「布局延伸到边缘 + WindowInsets 告知 gesture 区 + app 自行 padding / `setSystemGestureExclusionRects`」。Wayland 无对应概念，要在协议层立（wayland-protocols，或退一步用 phoc 的私有协议——但 `zphoc_layer_shell_effects_v1` 是 compositor↔shell 通道，不是给 app 的）。按 `SKILL.md` §1-1 与 phoc!829 的教训（"back 在 Linux 没有概念"类必须先到协议层立概念），这是**独立立项**，不能塞进 phosh issue。代价最高、周期最长，但如果只在 phosh 里做路径 1，app 永远不知道该避让多少。
- **路径 3（phoc 侧配置）：让最大化窗口忽略底部 exclusive zone。** 可以做（`src/view.c:824` 改），但会把顶栏一起拖下水，且破坏了 layer-shell 的语义（客户端声明的 exclusive zone 应当被尊重）。**不建议**，且按 §1-1 归属属 phoc——只在被明确要求时再谈。
- **路径 4（最小、最可能被接受）：把条做成"可见但不占位"的开关**，即回到 phosh#966/#965 的诉求（按 app 或手动隐藏顶/底栏），或加一个「紧凑 home bar」gsetting。收益小于 1，但风险最低、复用现有 `phosh_home_set_state`/settings 通道。
- 另一条现实提醒：**PiliPlus 的 `MediaQuery padding = 0` 是 Flutter GTK embedder 的既有行为，不是 phosh 缺陷**；对最大化窗口 app 本身已经整体上移了 15 px，所以"底部导航被盖"在证据上站不住（A-5）。如果最终只是想让它好看/更大，问题描述应写成"reserved strip + opaque paint"，而不是"occlusion"。

### D) 产出：issue 草稿（英文，≤200 词）

标题候选（择一）：`home bar: let app content extend below it instead of reserving layout space`

正文（197 词，含 AI 披露一行）：

> With a maximized window the bottom 15 logical px are unusable for the app: the window ends above the home bar and the bar is filled with `@phosh_bg_color` (`phosh_home_new()` sets `exclusive-zone` to `PHOSH_HOME_BAR_HEIGHT`, src/home.c:896). On a 1904x3040 panel at scale 3 that is a 46 px black band under the app; the app cannot draw there, and taps there go to the bar.
>
> Android keeps that area usable: only a gesture handle is drawn on top and apps shift their own UI up by a gesture inset.
>
> Would you accept the bar becoming non-exclusive (exclusive-zone 0, only the handle painted) so app content reaches the bottom edge? Two things I could not settle: (a) that strip currently swallows the tap-to-home gesture — is dropping it acceptable, or does the bar have to stay the gesture target; (b) is a client-visible gesture inset a phosh concern at all, or one for phoc/wayland-protocols, since xdg-shell gives a client no way to draw under an exclusive zone while still learning the inset.
>
> phosh 0.59.0, phoc 0.59.0, Debian trixie, DSI-1 1904x3040 @ scale 3. Screenshot: maximized window, bar area marked.
>
> (Written with AI assistance; I verified the measurements and the code references.)

（若投递时被要求先例引用，第一段末尾补一句 "phosh#719/#1008 fixed this by shrinking the bar; #966 asks to hide it per app — this is the remaining option." 但这会把长度推到 200 词外，需替换别的句子。）

**建议落点**：World/Phosh/phosh（组件判定：这是 shell UI + 它自己声明的 exclusive zone，`home.c` 里一行属性；不是 phoc 的合成器逻辑）。按 §2「先问后写」——**这是 issue、不是 MR**，不要附带 patch。

### 提交前自查清单

1. **查重已做（硬门 §1.6）**：`state=all`、不限时间、18 个同义词、issue+MR 两侧、phosh+phoc 两侧 → 结果见 B；**开新件前先到 #966（或 #719）里贴一次增量发言**，首句写明 "I've read #719, #1008 and #966"。
2. **落点先问**：D 的正文就是三句式模板的展开，只问两个决定（是否接受 non-exclusive / inset 归谁），不夹带实现细节。
3. **长度**：197 词 / 无四级标题模板、无 "## Problem / ## Root cause" 结构；一段一个事实。
4. **不吹、不综述**：删掉了「Wayland 上没有 Android 那套 WindowInsets」的背景科普（只保留能影响决定的那半句）。
5. **证据**：截图（最大化窗口 + 黑带）+ 一行源码引用（home.c:896）；数字可复现（`wlr-randr` scale 3、1904x3040）。
6. **术语用上游的话**：不写 "gesture bar"（上游叫 home bar / bottom bar），不写 "occlusion"（实测没有 occlusion）、不写 "safe area"（上游无此词）。
7. **AI 披露**：正文末尾一行；若后续转 MR，则 commit 与 MR 描述都要加 `Assisted-by:`（政策见 `phosh#1353` → codeberg `Phosh/phosh-dev-site#15`）。
8. **不复用检查已做**：`phosh_home_set_state()`、`phosh_shell_get_usable_area()`、`exclusive-zone` 属性、`phosh_mobile_settings` 设置通道——正文一句 "exclusive-zone 0" 即指向已有 API，不新造概念。
9. **提交前人工逐字读一遍**，删任何"我们设备"式营销句；不附 patch、不提 distro/机型定制。

## Contradictions / Missing evidence

- **任务前提与实测冲突**：任务描述说"手势条占用/**遮挡**了 app 窗口底部一部分像素"。设备实测：最大化窗口的下沿精确停在条上沿，**无像素重叠**；被"占用"的是 workarea 里的 15 逻辑 px，视觉上是 46 px 的不透明黑带。若按 occlusion 写 issue，会被一句 "the window isn't underneath the bar" 驳回。
- **未能复现 PiliPlus 的具体现象**：设备上没有 PiliPlus 在跑，为保持只读未启动它来截图。项目记忆（`/home/xuqianhui/.pi/agent/projects-memory/PiliPlus-apk-PiliPlus/MEMORY.md:28`）里的"手势条仍覆盖窗口内容"无法在本次取样中验证；从 A-5/A-9 看，只有"非最大化 + 被摆放到底部"或"app 自绘超出 workarea"才可能出现真正的重叠，二者都未观察。
- **读不到上游评论**：GitLab 匿名 API 对 `issues/:iid/notes` 与 `merge_requests/:iid` 返回 401/406，Web 页走 headless Firefox 撞 CAPTCHA、firecrawl 配额为 0（402）。因此 B 的"状态/标题/开闭时间/描述首段"是直接证据，但**维护者在评论里给过的设计理由没读到**（尤其 #719、#966、!931 的关闭/停滞原因）。这是本次最大的证据缺口。
- **未验证输入命中**：A-7 的"15 px 内点击被 home surface 吃掉"来自代码结构（未对 home surface 设输入区域），没做 hit-test 实验；建议投稿前用一次触摸实验确认，免得正文第 (a) 点说错。
- **phoc#294 未读**（phosh!931 依赖它，是 exclusive-zone/anchor 的历史 rationale）。

## Sources

Kept（本地源码，逐行可查）：
- `build/sync-phosh-20261129/src/home.c:98-111,196-199,724-727,881-902` — 条的高度/独占/样式开关的全部实现。
- `build/sync-phosh-20261129/src/home.h:16`、`src/top-panel.h:16`、`src/ui/home.ui:19,37` — 15 / 32 两个常量与 UI 硬编码。
- `build/sync-phosh-20261129/src/stylesheet/common.css:264-268,1152`、`src/stylesheet/adwaita-dark.css:4` — 胶囊图标与 `.p-solid` 黑底来源。
- `build/sync-phosh-20261129/src/shell.c:2414-2452` — phosh 自己那份"写死 32+15"的 usable area（改独占时必须同步的地方）。
- `build/sync-phoc-20261129/src/layer-shell.c:26-90,212,295-303`、`src/layer-shell-effects.c:1055`、`src/view.c:824-831` — exclusive zone 如何变成 usable_area、最大化盒子如何取值。
- `build/sync-phoc-20261129/src/render.c:689-718` — 全屏时不叠 TOP 层。
- `/tmp/shot-device.png`（设备 `/tmp/shot-1796193548.png`，grim，1904x3042）与 `/tmp/shot-bottom.png` — 实测数字来源。

Kept（上游，URL + 状态已核）：
- https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/719 — 同题历史件（closed，结论=缩小条）。为什么重要：预判维护者会说"这是宽度问题，已解决"。
- https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/1008 — 40px→15px 的改动记录。
- https://gitlab.gnome.org/World/Phosh/phosh/-/work_items/966 — 仍开着的"按 app 隐藏条"，是本次增量发言的首选落点。
- https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/321 — "默认全屏以省屏幕"被关闭，说明上游口味。
- https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/931 — 仍 draft 的 exclusive-zone/anchor 重构，改动前必读。
- https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1611 — 最近一次动 home bar 样式。
- `build/sync-phoc-20261129/src/gesture-edge-swipe.c:60-63` — 证明 phoc 的边缘手势只有左右，底部归 draggable surface。

Rejected：
- 各种 Android "transparent navigation bar" 指南类页面（搜索命中多）— 与本 issue 无关，只作常识背景。
- `phosh#1230` / `phoc#402`（Flutter Interstellar 溢出）— 同属 Flutter/inset 类，但根因是键盘与 scale-to-fit，非本条，仅记录不引用。
- 未读到的 GitLab 评论页 — 见 Missing evidence。

## Next steps

1. **投稿前补两件事**：①在 #966 里贴一次 ≤6 行增量发言试探落点（比直接开新 issue 更符合 §1.6）；②做一次 15 px 触摸 hit-test（`tools/uinput-touch` 从 y≈3030 点一下，看 app 是否收到）确认 D 正文第 (a) 点。
2. 若要写 "occlusion" 而非 "reserved strip"，必须先拿到**非最大化窗口贴底**的复现截图；否则不要写。
3. 若上游回答"该在 phoc/协议层"，再按 phoc!829 的教训立 wayland-protocols 概念（gesture inset），不要回头改 phosh 的 patch。
