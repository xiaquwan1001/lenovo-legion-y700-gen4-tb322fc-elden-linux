# Research: foot 终端到底用不用 text-input 协议（zwp_text_input_v3 / zwp_text_input_manager_v3）

日期：2026-12-02 · 取证者：research subagent · 取证面：foot 上游 HEAD（codeberg `dnkl/foot` @ `7b91cd9`，2026-11-28）、本机 vscreen headless sway、公开 issue 跟踪器

## Summary

**foot 完整实现并默认启用 `text-input-v3`**：注册表里绑定 `zwp_text_input_manager_v3` → 每个 `wl_seat` `get_text_input()` 建 `zwp_text_input_v3` → 焦点进入 `enable()`、`set_content_type(purpose=TERMINAL)`、`set_cursor_rectangle()` + `commit()`、离开 `disable()`；这条链路自 2020-10（首个 wip commit）就有，随 **foot 1.6.0（2020-12-18）** 发布，文档与 `-Dime` 构建选项均为默认开启（README 直接写 “IME (via `text-input-v3`)”）。本机 headless sway 下的 `WAYLAND_DEBUG=1` 实测把上述请求逐行打了出来（阳性对照 GTK4 同样打通），三源一致、无矛盾。

因此 guidog 那句 “If apps in 2026 don't use the text-input protocol that's a bug in itself” **作为通用标尺大体成立（2026 年主流终端几乎都有），但套到 foot 上是事实错误的**：foot 不但用，还是 wezterm 维护者当年用来对照的参考实现。对 foot 提“你不用 text-input”的 issue 会被 `already implemented` 直接关掉；真正可疑的环节在合成器侧（phoc 的 `wlr_text_input_manager_v3` + input-method relay，或 squeekboard 的显隐逻辑），本报告未做 phoc 运行时取证。

## Findings

### A. 源码层（foot 上游）

1. **注册表绑定 global** · `wayland.c:1638-1646`（`git clone --depth 2000 https://codeberg.org/dnkl/foot.git`）· 直接证据（源码行）· 置信 high
   ```c
   1638:    else if (streq(interface, zwp_text_input_manager_v3_interface.name)) {
   1639:        const uint32_t required = 1;
   1643:        wayl->text_input_manager = wl_registry_bind(
   1644:            wayl->registry, name, &zwp_text_input_manager_v3_interface, required);
   1646:        tll_foreach(wayl->seats, it)
   1647:            seat_add_text_input(&it->item);
   ```
   即：只要合成器广播该 global，foot **无条件绑定**（唯一前置是编译期 `FOOT_IME_ENABLED`），并对**已存在的 seat** 补建对象。

2. **对 seat 创建 text_input 对象** · `wayland.c:143-162`（`seat_add_text_input()`）· 直接证据（源码行）· 置信 high
   ```c
   143: static void
   144: seat_add_text_input(struct seat *seat)
   145: {
   146: #if defined(FOOT_IME_ENABLED) && FOOT_IME_ENABLED
   147:     if (seat->wayl->text_input_manager == NULL)
   148:         return;
   152:     struct zwp_text_input_v3 *text_input
   153:         = zwp_text_input_manager_v3_get_text_input(
   154:             seat->wayl->text_input_manager, seat->wl_seat);
   160:     zwp_text_input_v3_add_listener(text_input, &text_input_listener, seat);
   ```
   注意：对象是**每 seat 一个**、绑定到 `wl_seat`，不是 per-surface；surface 只在事件（enter/leave）里出现。协议本身就是这样设计的，所以“foot 有没有为 surface 建对象”这个提法本身不成立。

3. **完整请求/事件实现**（listener + enable/disable/cursor rect/content type）· `ime.c` 全文、`ime.h:5,7`、`wayland.h:17` · 直接证据（源码行）· 置信 high
   - listener：`ime.c:520` `const struct zwp_text_input_v3_listener text_input_listener = {`，含 `enter/leave/preedit_string/commit_string/delete_surrounding_text/done`（`ime.c:56,92,103,120,134,145`）
   ```c
   446:    zwp_text_input_v3_enable(seat->wl_text_input);
   447:    zwp_text_input_v3_set_content_type(
   448:        seat->wl_text_input,
   449:        ZWP_TEXT_INPUT_V3_CONTENT_HINT_NONE,
   450:        ZWP_TEXT_INPUT_V3_CONTENT_PURPOSE_TERMINAL);
   452:    zwp_text_input_v3_set_cursor_rectangle(
   453:        seat->wl_text_input,
   454:        seat->ime.cursor_rect.pending.x / term->scale, ...
   461:    zwp_text_input_v3_commit(seat->wl_text_input);
   ```
   - 光标矩形由渲染侧持续喂入：`terminal.c:4707-4720 term_ime_set_cursor_rect()`，`ime.c:414-421 zwp_text_input_v3_set_cursor_rectangle(...)+commit()`（去重后才发，见 `ime.c:403-412`）
   - 离开：`ime.c:477-478 disable()+commit()`；preedit 渲染在 `render.c:1730,1893`（终端格子里画 preedit，不是靠合成器弹窗）
   - **不发** `set_surrounding_text` / `delete_surrounding_text`（终端没有可回述的文本缓冲）——这是设计取舍，不是缺陷。

4. **默认开启、可运行期关闭** · `terminal.c:1413 .ime_enabled = true`；DECSET 737769 控制（`csi.c:589-594`，CHANGELOG 1.6.0 条目）· 直接证据 · 置信 high
   → 用户**不需要**任何 `foot.ini` 配置；只有程序主动 `CSI ? 737769 l` 才关。

5. **文档/FAQ/man** · `README.md:62`、`INSTALL.md:150` · 直接证据 · 置信 high
   - `README.md:62: * IME (via \`text-input-v3\`)`（特性列表第 13 条）
   - `INSTALL.md:150: | \`-Dime\` | bool | \`true\` | Enables IME support | None |`
   - man page 侧：`doc/foot.1.scd`、`doc/foot.ini.5.scd` **没有** IME 专章（grep `ime|text-input` 仅命中无关词），IME 只在 README/INSTALL/CHANGELOG 与 `foot-ctlseqs.7` 的 737769 处出现 —— 这是“文档缺口”而非“功能缺口”。

6. **引入时间与维护活性** · git 历史 + CHANGELOG 1.6.0 段（`CHANGELOG.md:3188-3205`）· 直接证据 · 置信 high
   - 首个实现 commit：`148bb1ff 2020-10-10 ime: wip: add text-input object to seat`；`b85e2f40 2020-11-28 ime: feed committed string to client application`
   - 发布：`1.6.0` tag = **2020-12-18**，CHANGELOG Added 段原文：“`IME support. This is compile-time optional ... (#134)`” + “`DECSET escape to enable/disable IME: CSI ? 737769 h/l`”
   - 2026 年仍在维护 IME：`8768826 2026-10-27 ime: reset view & cancel selection on text commit`（PR #2491）、`5c8d520 2026-10-05`、`f3226bc 2026-09-18 ime: ignore enter events with a NULL surface`；CHANGELOG Unreleased 里 “Crash when a buggy compositor sends an `ime_enter()` event…”（`CHANGELOG.md:91`）

### B. 上游对照（其他 Wayland 终端）

7. **横向表**（“有/无/部分”，均给证据）· 置信见列

| 终端 | text-input-v3 | 证据 | 置信 |
|---|---|---|---|
| **foot** | **有（原生，默认开）** | 本报告 §A + §C 实测 | high |
| kitty | 有（GLFW 自实现，可 `wayland_enable_ime no` 关） | `glfw/wl_text_input.c:16,137,151,177,207`（`raw.githubusercontent.com/kovidgoyal/kitty/master/glfw/wl_text_input.c`）；changelog `0.34.0 [2024-04-15]` “A new option `wayland_enable_ime` to turn off Input Method Extensions”；旧 issue #2814（2020-06-29，kovid 当时说“patches are welcome / let it mature”）已 closed | high（源码）；实现时间线 medium |
| wezterm | 有（自研 wayland inputhandler） | issue #1772 “wayland: support text-input-v3 for IME” **closed 2022-07-25**，wez 2022-07-09 “This should be fixed now in `main`”，label `fixed-in-nightly`；同帖 wez 让用户“use `WAYLAND_DEBUG=1` on both **foot** and wezterm and compare” | high |
| alacritty | 有（经 winit 0.30.9，`winit/wayland` feature） | `alacritty/Cargo.toml:46` winit 0.30.9；issue #6644（2023-01-25）说明 IME 走 `ZwpTextInputV3`（在 winit 里），只是没设 `ContentPurpose::Terminal` | high |
| gnome-console / kgx（VTE） | 有（GTK4 IM 层） | fcitx 官方 wiki “modern Gtk 3/4 application should be able to use text-input-v3 which is supported almost by every compositor, except weston”（fcitx-im.org/wiki/Using_Fcitx_5_on_Wayland）；VTE 具体代码行**未逐行取证** | medium |
| ghostty（GTK4 前端） | 有（GTK IM context；但已知定位 bug） | Devlog 005（2023-12-06）“IMEs work on Linux”；issue #12679（2026-05-14）“fcitx5 preedit/candidate window at top-left (0,0) instead of cursor position”（**能收到事件、坐标错**）；fcitx5 #1218（2024-12-28）贴了 ghostty 的 `WAYLAND_DEBUG` 里 `zwp_text_input_manager_v3` global | medium-high |
| rio | 部分/未验证（winit 栈，是否 `set_ime_allowed(true)` 未确认） | GitHub API 取源码树被限流（403 rate limit），**取不到**逐文件证据 | low（明确标未验证） |

8. **标尺结论** · 直接证据 + 解释 · 置信 high
   2026 年“主流 Wayland 终端”里，原生实现（foot/kitty/wezterm）、经 winit（alacritty/rio）、经 GTK（kgx/ghostty）三条路都通向 text-input-v3；**没找到任何一个 2026 年在维护、且完全不碰 text-input-v3 的主流终端**。所以 guidog 那句作为“行业期望”站得住；唯一没取证到的是 rio。

### C. 本机实测（无可见窗口，未动用户 `:0`）

方法：`vscreen exec lob-render --transient -- …`（headless sway 1.11 + wlroots，独立 `XDG_RUNTIME_DIR`）；foot 用 `apt-get download foot` 取的 **Ubuntu foot 1.25.0**，`dpkg-deb -x` 解到 `/tmp/ti/root` 后 `LD_LIBRARY_PATH` 直跑（**未安装进系统、未改任何配置**）。

9. **合成器确实广播该 global**（否则本测无意义）· 直接证据 · 置信 high
   ```
   $ vscreen exec lob-render --transient -- wayland-info | grep -i text_input
   interface: 'zwp_text_input_manager_v3',                  version:  1, name: 28
   ```
   → wlroots 的 sway 侧有 text-input-v3（这也说明 sway 能当阳性/阴性测试床）。

10. **foot 实测原文**（`WAYLAND_DEBUG=1 foot --app-id=ti-test -- sh -c "sleep 3"`，6 s 后 `timeout -s KILL` 收掉；`foot --version` = `1.25.0 +pgo +ime +graphemes -assertions`）· 直接证据（原始 stderr，时间戳保留）· 置信 high
    ```
    [2356972.677] {Default Queue} wl_registry#2.global(28, "zwp_text_input_manager_v3", 1)
    [2356972.679] {Default Queue}  -> wl_registry#2.bind(28, "zwp_text_input_manager_v3", 1, new id [unknown]#19)
    [2356972.688] {Default Queue}  -> zwp_text_input_manager_v3#19.get_text_input(new id zwp_text_input_v3#20, wl_seat#15)
    ...
    [2356998.240] {Default Queue} zwp_text_input_v3#20.enter(wl_surface#3)
    [2356998.242] {Default Queue}  -> zwp_text_input_v3#20.enable()
    [2356998.243] {Default Queue}  -> zwp_text_input_v3#20.set_content_type(0, 13)
    [2356998.244] {Default Queue}  -> zwp_text_input_v3#20.set_cursor_rectangle(0, 0, 6, 13)
    [2356998.246] {Default Queue}  -> zwp_text_input_v3#20.commit()
    ...
    [2357000.839] {Default Queue} zwp_text_input_v3#20.done(1)
    ...
    [2357552.006] {Default Queue} wl_keyboard#25.leave(21825, wl_surface#3)
    [2357552.053] {Default Queue} zwp_text_input_v3#20.leave(wl_surface#3)
    [2357552.056] {Default Queue}  -> zwp_text_input_v3#20.disable()
    [2357552.057] {Default Queue}  -> zwp_text_input_v3#20.commit()
    ...
    [2359992.167] {Default Queue}  -> zwp_text_input_v3#20.destroy()
    [2359992.170] {Default Queue}  -> zwp_text_input_manager_v3#19.destroy()
    ```
    `set_content_type(0, 13)` = `hint=NONE, purpose=13=TERMINAL`（与 `ime.c:447-450` 一致）。全程**无** `set_surrounding_text`。日志总 1045 行，`grep -c text_input` 命中 18 行。

11. **阳性对照（GTK4，已知支持）** · 直接证据 · 置信 high
    `python3` + `gi` Gtk4（4.22.4）建一个 `Gtk.Entry` 窗口，同样 `WAYLAND_DEBUG=1`：
    ```
    [2391276.737] {Default Queue}  -> wl_registry#84.bind(28, "zwp_text_input_manager_v3", 1, new id [unknown]#77)
    [2391276.742] {Default Queue}  -> zwp_text_input_manager_v3#77.get_text_input(new id zwp_text_input_v3#74, wl_seat#3)
    [2391295.467] {Default Queue} zwp_text_input_v3#74.enter(wl_surface#45)
    [2391295.468] {Default Queue}  -> zwp_text_input_v3#74.enable()
    [2391295.474] {Default Queue}  -> zwp_text_input_v3#74.set_surrounding_text("", 0, 0)
    [2391295.482] {Default Queue}  -> zwp_text_input_v3#74.set_cursor_rectangle(23, 50, 0, 161)
    [2391295.483] {Default Queue}  -> zwp_text_input_v3#74.commit()
    [2391295.881] {Default Queue} zwp_text_input_v3#74.done(1)
    ```
    → 测试床有效性成立（同一合成器上，GTK4 与 foot 都打出了绑定 + enable + cursor_rectangle）。

12. **合成器侧旁证：phoc 也广播**（回应“我们场景里到底有没有这个 global”）· 源码行 · 置信 medium（**读源码，未在 phoc 上跑**）
    `gitlab.gnome.org/World/Phosh/phoc -/raw/main/src/desktop.c`：
    ```c
    59: #define PHOC_TEXT_INPUT_VERSION 2
    681:   self->input_method = wlr_input_method_manager_v2_create (wl_display);
    682:   self->text_input = wlr_text_input_manager_v3_create (wl_display, PHOC_TEXT_INPUT_VERSION);
    ```
    即 phoc 同时提供 `zwp_input_method_v2`（给 squeekboard）与 `zwp_text_input_v3`（给客户端），中间由 `src/seat.c:1792 phoc_input_method_relay_init()` 桥接。**故 foot 在 phosh 上理应能建对象**——这与“键盘不收/底栏遮挡”并存，指向 relay 或显隐策略，而不是“foot 不发 text-input”。

### D. 判定

13. **① foot 是否真的不创建 text-input 对象？——不成立，它创建。** 结论强度：**源码级 + 实测级 双证据**（三源：源码行、文档、`WAYLAND_DEBUG` 原始行），另加“同源构建选项默认开”“发行版二进制 `+ime`”两个旁证。置信 high。

14. **② 若成立是 bug 还是取舍？——前提不成立，问题无意义；但可换成“foot 的 text-input 够不够用”这个真问题。** foot 的取舍点是：只发 content type + cursor rectangle，不发 surrounding text；preedit 自己画在格子里（`render.c:1730,1893`）。对终端这是合理设计（终端没有可回述 text buffer），但代价是**依赖 IME 自己定位候选窗**。维护者一贯态度：IME 是“一等特性”（README 第 13 条）、持续修（2026-09/10 三个 ime commit），且对“buggy compositor”明确打日志而不是删功能（`ime.c:56-70` Hyprland NULL-surface 处理）。置信 medium-high。

15. **③ 提 issue 的落点判定**：**不应提到 foot**。理由按强度排序：
    - foot 已实现（源码+实测），issue 会被 `README.md:62` / `INSTALL.md:150` 一行打回；
    - `phoc` 已有 text-input 与 input-method 两条链（`desktop.c:681-682`），所以“客户端不发”这一归因对 phosh 也不成立；
    - 剩下唯一站得住的落点是 **phoc 的 `phoc_input_method_relay`（text-input 的 cursor rectangle / enable/disable → OSK 显隐与避让）**，或 **squeekboard 的显隐策略**；这类 issue 需要 phoc/squeekboard 的 `WAYLAND_DEBUG` 与 phoc 侧日志，本报告没做（见 §缺失证据）。
    - 另有一条**真实存在**的同类缺陷类别：实现了 text-input 但坐标错（ghostty #12679、wezterm 2022 年 200% 缩放候选窗位置错、foot #1994 “initial cursor position was 0,0,0,0”）——这才是“底栏遮挡/键盘位置”该被提的形态；foot 侧该形态在 1.20.2 已修（`CHANGELOG.md:817`）。

## 结论强度表

| 命题 | 证据类型 | 具体凭据 | 强度 |
|---|---|---|---|
| foot 绑定 `zwp_text_input_manager_v3` | 源码级 | `wayland.c:1638-1647` | 强（不可辩） |
| foot 每 seat 建 `zwp_text_input_v3` | 源码级 | `wayland.c:143-160` | 强 |
| foot 焦点进入即 enable + cursor_rectangle + commit | 源码级 + 实测级 | `ime.c:446-461` + `WAYLAND_DEBUG` 2356998.242–.246 | 强 |
| 发行版构建默认带 IME | 实测级 | `foot --version` → `+ime` | 强 |
| 默认运行期开启（无需配置） | 源码级 | `terminal.c:1413`, `csi.c:589` | 强 |
| 2020-12 起即有该能力 | 历史（git tag/CHANGELOG） | tag `1.6.0`=2020-12-18 | 强 |
| 2026 年仍在维护 IME | 历史（commit/PR） | `8768826`(2026-10-27)、PR #2491 | 中强 |
| 主流终端 2026 普遍实现 | 交叉对照 | §B 表（kitty/wezterm/alacritty/GTK 系） | 中强（rio 缺口） |
| phoc 也广播 text-input + input-method | 源码级（他人项目，未跑） | `phoc/src/desktop.c:681-682` | 中 |
| “键盘不收/底栏遮挡”根因在 phoc/squeekboard | **无证据** | —— | 低（未取证，不得当结论） |

## 未发送的 issue 草稿

**落点**：`gitlab.gnome.org/World/Phosh/phoc/-/issues`（**不是** codeberg `dnkl/foot`）。
**标题（一句话）**：`text-input-v3: OSK does not follow foot's enable/set_cursor_rectangle (bar overlaps terminal, keyboard never retracts)`

**中文要点（给人看的提纲）**
1. 先摆事实：foot 1.25.0 在 phoc 上会 `bind zwp_text_input_manager_v3` → `get_text_input` → `enable()` → `set_content_type(0,13)` → `set_cursor_rectangle(x,y,w,h)` → `commit()`，并附 `WAYLAND_DEBUG` 原文（本报告 §C.10）。
2. 期望 vs 实际：期望 OSK 依 text-input 会话显隐、依 cursor rectangle 避让；实际 `[待填：底栏遮住最后一行 / 焦点离开后键盘仍在]`。
3. 明确排除客户端：foot 侧已实现（README `text-input-v3`、`-Dime` 默认 true），故问题在 phoc 的 text-input→input-method relay 或 squeekboard 显隐策略。
4. 复现步骤：phoc + squeekboard + `WAYLAND_DEBUG=1 foot`，聚焦窗口输入若干字符，把客户端日志与 OSK 行为并排贴出；同时给 phoc 侧日志（`G_MESSAGES_DEBUG=all`）。
5. 先搜重（phoc 里 text_input / OSK / squeekboard 相关 issue），避免重复。

**英文正文（≤120 words，未发送）**
> Summary: with foot (1.25.0, `+ime`) under phoc, the client side of text-input-v3 is complete: foot binds `zwp_text_input_manager_v3`, creates a `zwp_text_input_v3` per seat, and on focus sends `enable()`, `set_content_type(NONE, TERMINAL)`, `set_cursor_rectangle(x,y,w,h)` and `commit()` (WAYLAND_DEBUG excerpt attached).
> Expected: the OSK follows that session and cursor rectangle, and hides when foot sends `disable()` on leave.
> Actual: `[FILL: bottom bar covers the last terminal row / keyboard stays after focus leaves]`.
> Since the client side is implemented, I suspect phoc's text-input→input-method relay (or squeekboard's show/hide policy).
> Reproduce: phoc + squeekboard, `WAYLAND_DEBUG=1 foot`, focus the window, type a few characters; compare `zwp_text_input_v3.enable/set_cursor_rectangle` against OSK behaviour. Logs both sides attached.

字数：正文约 110 词（未含 `[FILL]` 占位说明）。

**不应该提的理由（会让这个 issue 被关的证据）**
- `README.md:62` + `INSTALL.md:150` + 实测 `WAYLAND_DEBUG` → 维护者一句 “foot already implements IME via text-input-v3” 即可关闭；若提到 foot 仓库，这是**必关**理由。
- `phoc/src/desktop.c:681-682` 已同时建 `wlr_text_input_manager_v3` 与 `wlr_input_method_manager_v2` → “没人实现这个协议”的框架会被立刻否掉，必须换成“relay/显隐行为不对”的具体现象 + 日志。
- 只要缺 `WAYLAND_DEBUG` 与 phoc 侧日志的并排对照，issue 会被当“配置/输入法环境问题”（ArchWiki 明确记着 text-input-v3 在部分客户端/IME 组合下有已知问题，维护者很容易这么归因）。

## Contradictions / Missing evidence

- **无源码/文档矛盾**：README、INSTALL、`ime.c`、实测四条互证一致。
- **未取证（重要）**：没有在真 phoc 会话上跑过 foot（本机 `:0` 是用户图形会话，按约束不开可见窗口；vscreen 只有 sway 与 xvfb 两种后端）。所以“phoc 的 relay 不跟随 cursor rectangle / 不收键盘”目前是**推测**，不是结论。可复用 `journalctl --user -b | grep -i text_input`、`busctl --user` 或 phoc 的 `G_MESSAGES_DEBUG=all` 在用户会话里**被动**取日志（不需要开窗），但本次未做。
- **rio 未验证**：GitHub API 对源码树查询返回 403 rate limit（`get 取不到`），故表中标 low。
- **kgx/VTE 未逐行取证**：VTE 的 IM 路径没在源码里定位到具体文件行（`src/vte/vteterminal.cc` 404，`src/vtegtk.cc` grep 无 `im_context`），只以 fcitx wiki 的 GTK 通用陈述支撑，标 medium。
- **对照口径差异**：foot 不发 `set_surrounding_text`（终端合理取舍），GTK4 会发；比较两者日志时不要把这一条当缺陷。
- **旧口径**：fcitx FAQ 说 “sway 没有完整 `zwp_input_method_v2`”（2022 年）——本机 sway 1.11 确实广播了 `zwp_text_input_manager_v3`，但**没有**验证 sway 侧 input-method 是否完整（与 foot 客户端侧无关，仅提示别用 sway 当 phosh 的等价替身）。

## Sources

Kept:
- codeberg `dnkl/foot`（`git clone`，HEAD `7b91cd9` 2026-11-28）— 源码行号、CHANGELOG、README/INSTALL 的**唯一**权威来源。
- https://github.com/wezterm/wezterm/issues/1772 — wezterm 实现 text-input-v3 的时间线（closed 2022-07-25），并含 wez 让用户“拿 foot 对照”的原话。
- https://github.com/kovidgoyal/kitty/issues/2814 — kitty 0.x 时代对 text-input-v3 的立场（后由他人补实现）；配合 `glfw/wl_text_input.c` 判定“有”。
- `raw.githubusercontent.com/kovidgoyal/kitty/master/glfw/wl_text_input.c` + `docs/changelog.rst`（`0.34.0 [2024-04-15]` `wayland_enable_ime`）— kitty 证据链。
- https://github.com/alacritty/alacritty/issues/6644 — alacritty 经 winit 用 `ZwpTextInputV3` 的直述；`alacritty/Cargo.toml:46` winit 0.30.9。
- https://fcitx-im.org/wiki/Using_Fcitx_5_on_Wayland — GTK3/4 原生走 text-input-v3（kgx/ghostty 的间接依据）。
- https://github.com/ghostty-org/ghostty/issues/12679 + https://mitchellh.com/writing/ghostty-devlog-005 — ghostty 有实现但坐标/定位有 bug（正是“遮挡”类缺陷的真实形态）。
- https://gitlab.gnome.org/World/Phosh/phoc/-/raw/main/src/desktop.c（`:59,681,682`）+ `src/seat.c:1792` — phoc 提供两条协议、有 relay。
- 本机实测两段 `WAYLAND_DEBUG` 日志（`/tmp/ti/foot-wd.log` 1045 行；`/tmp/ti/gtk-wd.log` 5365 行）— 一手证据（临时文件，随 /tmp 清理消失；关键行已全文抄进本报告）。

Rejected:
- https://gitlab.gnome.org/World/Phosh/phosh/-/issues/1329 — 内容是 overview 搜索栏失焦，**不是** foot/底栏场景；只作 guidog 那句话的出处，不作为技术证据。
- https://grep.app/api/search?q=zwp_text_input_v3 — Vercel 安全检查页，取不到。
- `api.github.com` 源码树/提交接口 — 403 rate limit（rio、kitty 提交日期改由 changelog 与 raw 文件替代）。
- ArchWiki Fcitx5 — 只有“可能有 text-input-v3 问题”的泛化陈述，不足以判单个终端，降级为“归因风险”提示。

## Next steps

1. 在**用户 phoc 会话**里做被动取证（不开窗）：`journalctl --user -b | grep -iE 'text_input|input_method|squeekboard'`，并在已开的 foot 里敲几个字后 `WAYLAND_DEBUG=1 foot` 重跑一次（会开窗，需用户同意）→ 拿到 phoc 侧是否收到 `set_cursor_rectangle`、是否驱动 OSK 的直接证据。
2. 读 `phoc_input_method_relay`（`src/input-method-relay.c`）里 cursor rectangle → OSK 避让的实现，确认“底栏遮挡”是否在 phoc 侧可修；这决定 issue 落点是 phoc 还是 squeekboard。
3. 若最终要提，先查 phoc/squeekboard 现有 issue 是否已覆盖（关键词：OSK、text-input、cursor rectangle、bar overlap），避免重复。
