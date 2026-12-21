# Research: phoc text-input → OSK 链路源码审计（set_cursor_rectangle / enable-disable）

日期：2026-12-02 · 取证者：research subagent · 范围：只读源码 + 上游 GitLab API + 网页；未改项目代码、未碰设备、未 commit、未开窗。
本文件即 `archive/20261219-reports-old/phoc-text-input-relay-source-audit-20261202.md` 的正文（本轮按运行约束写入 artifacts 路径）。

## Summary

**`set_cursor_rectangle` 在整条链上没有任何"转发"可断——它在协议层就没有"合成器→IM"的事件**：wlroots 只把它存进 `text_input->pending/current.cursor_rectangle`（`types/wlr_text_input_v3.c:148-160`，无信号），唯一合法的下游通道是 **IM 自己创建 `zwp_input_popup_surface_v2` 后由合成器回 `text_input_rectangle`**（`types/wlr_input_method_v2.c:143-147`）。而 **stevia（含上游 main 2026-12-01）全树从不调用 `get_input_popup_surface`**（唯一命中是协议 XML 本身），且它把键盘做成 **anchor=BOTTOM 的 layer-shell、按高度设 exclusive-zone**（`pos-app.c:277-282`、`pos-input-surface.c:1224-1244`）——即"跟光标走"从来不是它的设计目标。phoc 侧上游至今未实现 popup（**issue #77 open 自 2019-09-20、0 评论**），我们本机跑的 0.59+三补丁已实现发送端，但**消费端（stevia）仍然不存在**，所以缺陷落点 = **③ stevia 消费逻辑缺失（主）+ ④ 贴底 layer-shell 布局（设计使然）**；`enable/disable` 显隐那半条在源码上是通的（phoc 对 foot 这种 v1 客户端会发 `activate`），观察到"不显隐"要另找运行时闸门。

## Findings

### A. 四段链路 × 现状 × file:line

| 段 | 现状 | 关键 file:line + 原文 |
|---|---|---|
| **① 客户端（foot 1.25.0）** | 完整：绑 manager **version 1** → 每 seat get_text_input → 焦点 enable/set_content_type(TERMINAL)/set_cursor_rectangle/commit → 离开 disable | codeberg `dnkl/foot` tag `1.25.0`（本次直取 raw 复核）：`wayland.c:1553` `const uint32_t required = 1;` · `wayland.c:1558` `wayland->registry, name, &zwp_text_input_manager_v3_interface, required);` · `ime.c:452` `zwp_text_input_v3_set_cursor_rectangle(` · `ime.c:461` `zwp_text_input_v3_commit(seat->wl_text_input);`<br>（注：`archive/20261219-reports-old/foot-text-input-evidence-20261202.md` 引的是 HEAD 的 `wayland.c:1638-1647`，tag 1.25.0 行号漂到 1552-1561，内容一致） |
| **② wlroots（0.18.2 在库；0.59 静态链 0.20.x）** | **只存不发**：`set_cursor_rectangle` 写 `pending.cursor_rectangle` 并置 feature 位，**不 emit 任何信号**；转发责任在合成器 | `/tmp/wlroots-0.18.2`（shallow clone @ `0.18.2` = `cda69b6`）：`types/wlr_text_input_v3.c:156` `text_input->pending.cursor_rectangle.x = x;`…`:159` `height`；`:148` 函数体内**无** `wl_signal_emit`；事件表只有 4 个：`include/wlr/types/wlr_text_input_v3.h:62-67` `enable / commit / disable / destroy` |
| **② 续：IM 侧无 cursor 事件** | `zwp_input_method_v2` 的**事件**里没有 cursor rect（只有 activate/deactivate/surrounding_text/text_change_cause/content_type/done/unavailable，`protocol/input-method-unstable-v2.xml:73,97,111,148,169,184,340`）；唯一通道 = popup | `include/wlr/types/wlr_input_method_v2.h:104-129` `wlr_input_method_v2_send_activate/deactivate/surrounding_text/content_type/text_change_cause/done/unavailable` + `:129` `wlr_input_popup_surface_v2_send_text_input_rectangle(`；`types/wlr_input_method_v2.c:143-147` 实现；协议原文 `input-method-unstable-v2.xml:378` `<event name="text_input_rectangle">`，`:372-374` "expressed as a rectangle in **surface local coordinates**"（是 popup 表面局部坐标，非屏幕坐标） |
| **③ phoc 0.46（Debian 包基线）** | **完全不提 cursor rect / 不实现 popup**：`grep -rn cursor_rectangle src/` = **0 命中**，`grep -rn new_popup_surface src/` = **0 命中** | `build/phoc-baseline-20261129`（`version: '0.46.0'`, git `bee85fd`）：`src/desktop.c:613` `self->input_method = wlr_input_method_manager_v2_create (wl_display);` · `:614` `self->text_input = wlr_text_input_manager_v3_create (wl_display);`（无 version 参数 = 取 wlroots 硬编码 1）· `src/input-method-relay.c:218` `wlr_input_method_v2_send_done (input_method);` · `:219` `/* TODO: pass intent, display popup size */` |
| **③ phoc 0.59 上游（pristine `caebbe4` = rel-0.59.0）** | 同上：popup 与 cursor rect **仍缺**（我方 0.59 树里的 `input-popup.c` 是本地补丁，不是上游） | `git show caebbe4:src/input-method-relay.c`：无 `new_popup_surface`、无 `cursor_rectangle`；`grep -c` = 0 |
| **③ phoc 本机在役件（0.59.0 + 我方 IME-popup 三补丁）** | **发送端已实现**：读 `current.cursor_rectangle` → 算布局坐标 → 回 `text_input_rectangle` | `build/sync-phoc-20261129`（`50968fa` + `a097410/1cd6c73/5cc9041`）：`src/input-popup.c:119` `cursor = text_input->current.cursor_rectangle;` · `:161` `wlr_input_popup_surface_v2_send_text_input_rectangle (self->popup, &rect);` · relay 接线 `src/input-method-relay.c:528` `wl_signal_add (&relay->input_method->events.new_popup_surface, &relay->input_method_new_popup);` · 坐标口径（推断，见 §C 缺证）`input-popup.c:130-133` `ax = view->box.x + cursor.x; ay = view->box.y + cursor.y;` —— **只加 view 原点，没做 surface-local→layout 的 `surface->current` 偏移与 scale 换算** |
| **④ stevia（0.59.0 本机树 & 上游 main `6118ce1` 2026-12-01）** | **零消费点**：从不创建 popup ⇒ 结构上收不到 cursor rect；键盘可见性只由 `im.active` 驱动；布局只按高度贴底 | 无消费点：`grep -rn "get_input_popup_surface" --include=*.c --include=*.xml` 全树仅 `protocol/input-method-unstable-v2.xml:308`（协议定义本身）；listener 表 `src/pos-input-method.c:228-236` 只有 `.activate/.deactivate/.surrounding_text/.text_change_cause/.content_type/.done/.unavailable`<br>可见性：`src/pos-app.c:298-304` `g_object_bind_property_full (im, "active", self->input_surface, "surface-visible", …)` + 闸门 `src/pos-app.c:173-198`（`screen-keyboard-enabled` / activation-filter / hw-tracker 三者相与）<br>贴底布局：`src/pos-app.c:277-282` `"anchor", ZWLR_LAYER_SURFACE_V1_ANCHOR_BOTTOM \| …_LEFT \| …_RIGHT, "layer", ZWLR_LAYER_SHELL_V1_LAYER_TOP, …, "exclusive-zone", POS_INPUT_SURFACE_DEFAULT_HEIGHT`<br>避让只按高度：`src/pos-input-surface.c:1224` `pos_input_surface_move (PosInputSurface *self)`，`:1233` `margin = -height * progress;`，`:1239` `phosh_layer_surface_set_exclusive_zone (…, height);`；`:1955-1958` `phosh_layer_surface_set_size (…, -1, min.height)` + `set_exclusive_zone (…, min.height)` |

**一句话**：`set_cursor_rectangle` 在 phoc 里最远只能走到 popup 的 `text_input_rectangle`，而**没有任何 IM 客户端（stevia）建过 popup 对象**，所以这段数据在本机链路上**终点不存在**。

### B. enable/disable 显隐那半条（源码上是通的）

1. **phoc 0.46**：`handle_text_input_enable` 无条件发 activate · `src/input-method-relay.c:239` `wlr_input_method_v2_send_activate (relay->input_method);`（:224 函数头，闸门 `:235 if (!text_input_is_focused (...)) return;`）· disable 侧 `:277` `wlr_input_method_v2_send_deactivate (relay->input_method);` · 直接证据 · 置信 high
2. **phoc 0.59 上游**：**对 text-input-v3 ≥ v2 的资源不发 activate**（只等 `show_input_panel`）：`git show caebbe4:src/input-method-relay.c:258-263` `/* TODO: only for osk input-methods */` `if (wl_resource_get_version (text_input->input->resource) >= ZWP_TEXT_INPUT_V3_SHOW_INPUT_PANEL_SINCE_VERSION) return;` `activate_osk (text_input);` · 直接证据 · 置信 high
3. **但 foot 不受这条影响**：foot 绑 manager **version 1**（上表 ① 的 `required = 1`），其 `zwp_text_input_v3` 资源版本 = 1 < 2 ⇒ 走 `activate_osk()`。**推论（置信 medium-high）：phoc 0.59 上 foot 聚焦 → OSK 应自动弹出/失焦收起。** 若现场不是这样，闸门在 stevia 侧 `pos-app.c:173-198`（gsettings/activation-filter/hw-tracker）或 phosh 的 `osk-manager.c`，而不是 relay。
4. **wlroots 0.18.2 根本没有 v2**：manager 全局版本硬编码 1 —— `types/wlr_text_input_v3.c` `wl_global_create(display, &zwp_text_input_manager_v3_interface, 1, manager, …)` ⇒ phoc 0.46 不可能出现"v2 客户端被吞 activate"的现象。（旁证：我方补丁注释 `input-method-relay.c:283-287` 写 "phoc advertises zwp_text_input_v3 version 2, so **every** client binds v2" —— 对 foot 不成立，见 §Contradictions。）

### C. 上游检索（搜过的词 + 结果）

检索面：`gitlab.gnome.org` GitLab API（phoc / phosh / stevia / squeekboard 的 issues 与 merge_requests 的 `search=`）、`gitlab.freedesktop.org` API（wlroots issues）、Brave/Exa 网页检索。**未用 `--noproxy` 时 gitlab.gnome.org API 会 406**，本轮直连成功（`curl` 默认代理被绕过）。

| # | 对象 | 关键词 | 结果 |
|---|---|---|---|
| 1 | phoc issues | `cursor_rectangle` / `text_input_rectangle` / `input-popup` / `keyboard-overlap` | **`#77 "Support input-popup"` open，建于 2019-09-20T11:45Z，最后更新同一天，`user_notes_count = 0`**；正文原文："…input-method-unstable-v2.xml#L366 / This would be useful for displaying CJK alternatives, or for some prediction scheme."（<https://gitlab.gnome.org/World/Phosh/phoc/-/issues/77>）· 直接证据 |
| 2 | phoc issues | 同上 | `#113 "Sends set_surrounding_text to input_method even when text input doesn't support it"` open，2020-02-12；正文贴了 WAYLAND_DEBUG：客户端 `-> zwp_text_input_v3@34.set_cursor_rectangle(208, 84, 9, 18)` + `commit()` 之后，IM 侧只收到 `surrounding_text("",0,0)` / `text_change_cause(0)` / `content_type(0,0)` / `done()` —— **没有、也不可能有 cursor rect**。这是"上游早就记录过该数据到 IM 为止"的直接证据（2020 年）· 置信 high（<https://gitlab.gnome.org/World/Phosh/phoc/-/issues/113>） |
| 3 | phoc MRs | `popup_surface` / `input-popup` / `popup` / `text-input` / `input-method` / `osk` | **0 条实现 popup 的 MR**；open 列表 14 条（最新 `!829` Draft edge-swipe 2026-11-28）无 popup。历史相关只有：`#78 "Osk position"` **closed 2019-09-19 未合并**、`#488 "text-input: Elevate OSK when text input gets enabled"` merged 2023-10-04、`#379 "Only elevate OSK if focused layer also has IM relay focus"` merged 2022-06-23、`#813 "text-input: Add basic text-input-v3 version 2 support"` merged 2026-09-19（**这正是引入上面 v2 门禁的那枚**） |
| 4 | stevia issues | `cursor_rectangle` / `text_input_rectangle` / `popup` / `cursor` / `osk-overlap` | `cursor_rectangle` = **0 命中**、`text_input_rectangle` = **0 命中**；`popup` 只有字符气泡类（`#125/#64/#18`）。**无任何"键盘应跟随光标"诉求** |
| 5 | phosh issues | `keyboard overlap` / `cursor` / `input popup` | 只有 `#131 "Keyboard overlaps applications at the bottom"`（**closed 2019-07-15**，靠 exclusive-zone 解决）；无"候选窗/键盘跟光标"条目 |
| 6 | squeekboard issues | `popup` / `cursor_rectangle` | `#99 "Use popups for prediction"` **open 2019-09-20**（与 phoc #77 同日同诉求）；`cursor_rectangle` = 0 命中 |
| 7 | wlroots issues (fd.o) | `cursor_rectangle` / `text_input_rectangle` | `#4117 "Pass through both cursor and preedit rectangles from apps, allow IME to choose anchor"` open 2026-08-25 → **closed 同日**；正文自述现状："Currently the compositor just passes the cursor rectangle to the IME, so the candidate window follows the cursor while typing Pinyin."；指向 wayland-protocols `!517`（open，2026-05-28，`set_frozen` 冻结候选窗位置）与 `!521`（open，2026-06-21，text-input-v3.2 合并）· 直接证据；**结论：wlroots 认为"合成器自己转发"是既有分工，不打算在 libwlroots 里代转** |
| 8 | 旁证（非 phosh 系，说明这是合成器侧通病/通行做法） | 网页 | Smithay `#2299`（cursor rect 宽高为 0 被丢 ⇒ popup 跑到左上角，2026-11 前后）、linuxdeepin `treeland#1608`（popup 摆放"完全由合成器决定"）、`mangowm/mango#1444`（Electron 报 0x0 rect） |

**"设计如此"的原文（可直接引）**：phoc `input-method-relay.c:219` `/* TODO: pass intent, display popup size */`（0.46 与我方 0.59 树都有，说明是已知未做项而非 bug）；phoc #77 正文只把它当"feature request"；stevia manpage（Debian testing/unstable 同一份）："phosh-osk-stevia has two modes of operation… The application doesn't support text-input so phosh-osk-stevia is falling back virtual-keyboard mode."

### D. 归因（一句话）

**③ stevia 消费逻辑缺失为主（≈70%），④ phosh/stevia 的贴底 layer-shell 布局为设计前提（≈30%）**：cursor rect 的合法下游只有 `zwp_input_popup_surface_v2`，而全栈唯一的 IM 客户端（stevia）从不创建 popup，所以"OSK 不跟 set_cursor_rectangle"不是 relay 丢包，而是**终点对象不存在**；② 的缺口只在上游 phoc（#77，open 7 年）与上游 0.59，本机在役件已补发送端，属"准备好了一半、另一半在 stevia"。

**定案还需的运行时观测（按性价比排序，全部只读）**

1. `WAYLAND_DEBUG=1 phosh-osk-stevia` 抓一帧：搜 `zwp_input_method_manager_v2.get_input_method` 之后**是否出现 `get_input_popup_surface`**（预期：永不出现 ⇒ 直接坐实"无消费点"）。
2. 同帧抓 `-> zwp_input_method_v2` 的 `activate/deactivate/surrounding_text/content_type/done`，确认显隐链在设备上真的到达 stevia（若到而屏不动 ⇒ 闸门在 `pos-app.c:173-198`，判据 = 同时抓 `active:`/`enabled:` 的 g_debug 行）。
3. `strings /usr/local/lib/phoc-ime-20261129/phoc | grep -c new_popup` 与 `G_MESSAGES_DEBUG=all` 下搜 `DIAG relay new_popup`（本机树 `input-method-relay.c:131` 有该 fprintf）→ **该行是否出现过**：若从未出现，即"phoc 发送端就绪但无 IM 建 popup"的铁证。
4. 若未来给 stevia 加了 popup：抓 `zwp_input_popup_surface_v2.text_input_rectangle(x,y,w,h)` 的**原始四元组**与 foot 的 `set_cursor_rectangle` 四元组对比（判 phoc `input-popup.c:130-133` 少了 surface 偏移/scale 换算这条独立缺陷）。
5. 反证臂（可判 ④ 是否"设计如此"）：同一会话里把 stevia 换成一个会建 popup 的探针 IM（本仓 `patches-userland/phoc-ime-popup-20261129/probe`），若能收到 `text_input_rectangle` ⇒ 协议与 phoc 侧全通，归因只剩 stevia。

## Contradictions / Missing evidence

1. **phoc 版本口径与任务前提冲突（重要）**：任务前提写"phoc 0.46.0-1（自编）"，但设备**在跑**的是 `/usr/local/lib/phoc-ime-20261129/phoc`（`-v` 报 **0.59.0**，含我方 IME-popup 三补丁），`dpkg` 的 `phoc 0.46.0-1` 已被 divert —— 证据：`archive/20261219-reports-old/phosh-gesture-bar-issue-20261202.md:39`、`archive/20261219-reports-old/osk-stevia-blank-row-20261202.md:3-4`、`archive/20261219-reports-old/stevia-127-trace-20261201.md:24`、`archive/20261219-reports-old/osk-hide-eval-20261202.md:7`（均设备只读实测）。本报告两版都给了行号。
2. **`archive/20261219-reports-old/osk-hide-eval-20261202.md` 说"foot 不建 text-input-v3 对象"**，与 `archive/20261219-reports-old/foot-text-input-evidence-20261202.md`（+ 本轮直取 foot 1.25.0 `wayland.c:1552-1561` 复核）**相反**：foot 必建。按时间序 + 源码证据，后者胜；前者那句应视为该报告的失实前提，其"foot 永远不自动收起"推论需重判。
3. **我方补丁注释的事实错误**：`build/sync-phoc-20261129/src/input-method-relay.c:283-287` 称"phoc advertises v2，所以每个客户端都绑 v2"，但 foot 显式 `required = 1`（`wayland.c:1553`）⇒ 注释的因果链对 foot 不成立（对 GTK4 等另说，本轮未验 GTK 的绑定版本）。此项会影响未来 upstream 投稿的可复现性叙述。
4. **坐标口径未证**：phoc 0.59 上游无 `cursor_rectangle` 消费先例（`#77` 只有需求、`#113` 只有 trace），故"该传 surface-local 还是 layout 坐标""是否乘 scale"**没有权威答案**；我方 `input-popup.c:130-133` 的做法（`view->box.xy + cursor.xy`，不做 `surface->current` 偏移、不乘 scale）是**推断性实现**，foot 又恰好自己除了 scale（`ime.c:454` `…pending.x / term->scale`），两层换算口径对不齐的风险未消。
5. **缺"设备上 stevia 从未收到 text_input_rectangle"的直接抓包**：这是负命题，只能靠观测 #1/#3 从"对象从未创建"间接成立。
6. 未找到任何上游条目把"OSK 不跟 cursor rect"当**缺陷**报过（只有 #77/#99 两条 2019 年的**功能需求**）⇒ 若提 issue，应定位为 feature/缺实现，而非 regression。

## Sources

Kept:
- foot `tag 1.25.0` `wayland.c`（https://codeberg.org/dnkl/foot/raw/tag/1.25.0/wayland.c）—— 客户端绑定版本 1 的一手行号（:1552-1561）。
- wlroots `0.18.2` 源码（https://gitlab.freedesktop.org/wlroots/wlroots，`cda69b6`）—— `types/wlr_text_input_v3.c:148-160`、`include/wlr/types/wlr_input_method_v2.h:104-129`、global 版本 1；证明"libwlroots 不代转"。
- phoc 0.46 基线树（`build/phoc-baseline-20261129`，`bee85fd`）—— `desktop.c:613-614`、`input-method-relay.c:218-219/239/277`。
- phoc 0.59 上游 `caebbe4`（`git show`）—— v2 门禁 `:258-263`，证明上游仍无 popup。
- 本机在役 phoc 树（`build/sync-phoc-20261129`）—— `input-popup.c:119/161`、`input-method-relay.c:528`（发送端已就绪）。
- stevia 0.59 树 + 上游 main `6118ce1`（https://gitlab.gnome.org/World/Phosh/stevia）—— 无 `get_input_popup_surface`；`pos-app.c:277-282/298-304`、`pos-input-surface.c:1224-1244/1955-1963`、`pos-input-method.c:228-236`。
- phoc issue #77（https://gitlab.gnome.org/World/Phosh/phoc/-/issues/77）—— open 2019-09-20、0 notes、需求原文。
- phoc issue #113（https://gitlab.gnome.org/World/Phosh/phoc/-/issues/113）—— 2020 年的 WAYLAND_DEBUG 直证 cursor rect 到 IM 为止。
- wlroots issue #4117（https://gitlab.freedesktop.org/wlroots/wlroots/-/issues/4117）—— 分工声明 + wayland-protocols `!517`/`!521` 现状。
- squeekboard #99、phoc MR #78/#379/#488/#813 —— 历史脉络（同日需求、未合并的 OSK 定位、v2 门禁来源）。
- `archive/20261219-reports-old/foot-text-input-evidence-20261202.md`、`archive/20261219-reports-old/phoc-ime-popup-visible-20261129.md`（§1.2 popup map 门）、`patches-userland/phoc-ime-popup-20261129/README.md` —— 前序取证，本轮做了交叉复核。

Rejected:
- 各搜索引擎的 SEO/聚合页与 2025-06 的 stevia 换默认键盘新闻 —— 与缺陷落点无关。
- Smithay `#2299` / treeland `#1608` / mango `#1444` —— 只作"跨桌面同类问题"旁证，不当作 phoc 事实。
- smithay/phosh 之外的 GitHub 镜像（`Phoshmobi/stevia`）—— 只读镜像，行号可能滞后，未采用。

## Next steps

1. 跑 §D 观测 #1/#3（一条 stevia `WAYLAND_DEBUG` + 一条 phoc `DIAG relay new_popup` 命中计数），把"无消费点"从"源码缺席"升级为"运行时不发生"。
2. 若要真闭环：给 stevia 加 `get_input_popup_surface`（候选/预编辑浮窗）是唯一正路；"OSK 跟随光标"要另立设计（改 anchor/margin，或整键盘上移），不属于本 issue 范围。
3. 提 issue 前复核 GTK4 等客户端的绑定版本，避免把我方补丁注释里那条失实因果带进上游文本。

---

## 附：未发送的 phoc issue 草稿（English, ≤120 words, 占位 `[FILL: …]`）

> **Title:** input-popup: nothing ever receives the text-input cursor rectangle
>
> phoc advertises `zwp_text_input_manager_v3`, relays activation, surrounding text and content type, but the cursor rectangle from `zwp_text_input_v3.set_cursor_rectangle` never reaches the input method: `zwp_input_method_v2` has no such event, and the only defined channel — `zwp_input_popup_surface_v2.text_input_rectangle` — is not implemented (issue #77, open since 2019).
>
> With `[FILL: OSK, e.g. phosh-osk-stevia 0.59]` and `[FILL: client, e.g. foot 1.25.0]`, `WAYLAND_DEBUG` shows `set_cursor_rectangle([FILL: x,y,w,h])` on the client side and no corresponding event anywhere.
>
> Could phoc forward it via input-popup surfaces, so IMs can place candidate windows? `[FILL: I can test patches on aarch64 / offer a MR.]`

（草稿按 `upstream-kernel-style` 精神写"只写直接相关、不加无用内容"；未投递、未经 `scripts/send-approval.sh` 闸门。）
