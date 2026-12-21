# OSK「拖拽滚动反复弹起」代码逻辑对照 —— 回应 guidog 的质疑（r73 lane g2，2026-12-10）

> 只读对照。上游快照 `out/gitlab-r73-phoc/phoc-main`（`main`=`5180895`，tag `v0.59.0`；HEAD `e83264b` 是**我们自己的**投递件提交，读上游一律用 `git show <ref>:`）。
> 被质疑对象：phoc issue **#436** / MR **!830**；正文 `patches/upstream/phoc-osk-activate-intent-20261210/{issue-body,mr-body}.md`。

## 0 结论（三行）

1. **上游没有「touch-down ⇒ OSK 弹起」这条路径**：`v0.59.0` 与 `main` 全树 `grep im_activate` **零命中**；`cursor.c` 触摸/按下路径只调 `im_submit`（`v0.59.0:src/cursor.c:1389`、`:1594`），而 `im_submit` 只提交 preedit（`:615-635`）。
2. **#436 描述的现象来自我们自己的本地补丁**（T98 `patches-userland/phoc-t98-20261203/0001-input-method-activate-on-press.patch`，在 `handle_touch_down` 里 `im_activate`）→ MR !830 是在给上游不存在的 bug 提修复。**guidog 方向正确，我方需撤回。**
3. issue 正文逐句核：**5 句 [错误] + 2 句 [过度概括]**（共 9 句判定，其余为已证/部分已证）。`reply-guidog-draft.md` 已按「撤回」改写。

## 1 阴性对照（先证「上游无此路径」）

```console
$ cd out/gitlab-r73-phoc/phoc-main
$ git grep -n "im_activate" v0.59.0 -- src     → 无输出（rc=1）
$ git grep -n "im_activate" 5180895 -- src     → 无输出（rc=1）
$ git show v0.59.0:src/cursor.c | grep -n "im_submit\|im_activate"
1389:    phoc_input_method_relay_im_submit (&seat->im_relay, surface);   # phoc_cursor_press_button() 尾
1594:    phoc_input_method_relay_im_submit (&seat->im_relay, surface);   # phoc_cursor_handle_touch_down() 尾
$ git show v0.59.0:src/input-method-relay.c | grep -n "activate_osk\|^relay_disable\|is_enabled"
231: activate_osk (PhocTextInput *text_input)
263:   activate_osk (text_input);   # ← handle_text_input_enable()
284:   activate_osk (text_input);   # ← handle_text_input_show_input_panel()
308: relay_disable_text_input (...)
588: phoc_input_method_relay_is_enabled (...)  # 上游只有 output.c:2384 / layer-shell.c:480 两处调用（layer 堆叠判定）
```
⇒ 上游 `activate_osk()` **唯二入口 = 客户端 `enable` / 客户端 `show_input_panel`**；`is_enabled()` 在上游**与弹键盘无关**（只用于 OSK 的 layer 提升）。

## 2 上游触发链（编号 · 每步给门与行号，`v0.59.0` == `5180895` 的 relay.c 逐字节相同）

1. 触摸按下 → `phoc_cursor_handle_touch_down()` `src/cursor.c:1552`。
2. 门①：`shell_revealed == false && surface && phoc_seat_is_input_allowed()` `:1576-1578`（边缘手势/无 surface/无输入权限 ⇒ 直接不走后续）。
3. `send_touch_down()` `:1581` → 若命中 view：`phoc_seat_set_focus_view()` `:1583-1584`；若是 keyboard-interactive layer：`phoc_seat_set_focus_layer()` `:1586-1592`。
4. 焦点落到 `phoc_input_method_relay_set_focus()` `src/input-method-relay.c:547`。门②：**同 root surface 不重发 `enter`**（`:563-573`，仅 `surface != focused_surface` 才 `send_enter`）；换 surface 才 `text_input_relay_unset_focus()` → `deactivate` + `leave`（`:557-560`、`:361-368`）。
5. `phoc_input_method_relay_im_submit()` `src/cursor.c:1594` → 实现 `src/input-method-relay.c:615-635`：只做 `submit_preedit()`，**不发 `activate`**。⇒ **链到此终止，上游 touch-down 不弹 OSK。**
6. 唯一能弹的两条入口（都由客户端发起）：
   - `handle_text_input_enable()` `:242-264`；门：`relay->input_method != NULL`（`:248`）、`text_input_is_focused()`（`:255` → 定义 `:189-195`，即 `focused_surface != NULL`）、**版本门 `:259-261`：客户端绑 text-input-v3 ≥ 2 就 `return`**（由 `832125a` 2026-09-11 «Add basic text-input-v3 version 2 support» 引入）→ `activate_osk()` `:263`。
   - `handle_text_input_show_input_panel()` `:267-285`；门：`input_method != NULL`（`:273`）、`text_input_is_focused()`（`:280`）→ `activate_osk()` `:284`。**无「重复调用去重」状态**（每次调用都会 activate）。
7. `activate_osk()` `:230-239` = `wlr_input_method_v2_send_activate()` + `relay_send_im_done()` + `elevate_osk()`；OSK（stevia）收到 `activate` 才显示自己的窗口（协议侧原文 `protocols/input-method-unstable-v2.xml:77-99`）。

### 2.1 「输入框仍持有焦点」的客户端能否在下一次**任意** touch-down 重新弹起？——**不能**，需三条同时成立

| # | 必要条件 | 判据 |
|---|---|---|
| a | 客户端在该次触摸上**主动**发 `enable` 或 `show_input_panel` | 上游无合成器侧 activate 路径（§1）；入口只有 `:263`/`:284` |
| b | 发的是 `enable` 时，必须造成 **false→true 翻转** | wlroots `types/wlr_text_input_v3.c:217-233`：`current_enabled = pending_enabled`，只有翻转才 `emit enable/disable`，否则走 `else` 分支 `emit commit` ⇒ **重复 `enable` 被吞**，phoc 的 `handle_text_input_enable` 根本不会被调 |
| c | 该 text-input 资源绑定版本 **< 2** | `src/input-method-relay.c:259-261` |
（发 `show_input_panel` 只受 b/c 之外的那两条门约束；但见 §5：GTK 4.22.4 绑 v1、且根本不调它。）

### 2.2 用户收起键盘时谁发了什么 —— 三种可能 + 判定方法（**不在此下结论**）

| 可能 | 谁发什么 | 对 `is_enabled()` 的影响 | 代码判据 |
|---|---|---|---|
| **A 客户端发 `hide_input_panel`** | 客户端→合成器（`text-input-unstable-v3.xml:528-536` 是 `<request>`，方向 client→compositor）→ phoc `handle_text_input_hide_input_panel()` `:324-332` → `relay_disable_text_input()` `:307-321` → 向 IM 发 `deactivate` | **仍为 true**：`is_enabled()` 读 `current_enabled`（`:596-603`），而 wlroots 的 `text_input_hide_input_panel()` 只 `emit` 信号、不改 `current_enabled`（`wlr_text_input_v3.c:245-251`；改它的只有 `:217-218`） | 日志：`G_MESSAGES_DEBUG=phoc-input-method-relay` 出现原文 `Explcit request to hide input panel`（`:330`，上游拼写如此） |
| **B OSK 自己收起（stevia 下滑手势 / D-Bus `SetVisible(false)` / phosh home bar）** | **协议层零流量**：input-method-v2 里 IM→合成器的请求全集 = `commit_string`(XML:210)、`set_preedit_string`(:230)、`delete_surrounding_text`(:262)、`commit`(:283)、`get_input_popup_surface`(:312)、`grab_keyboard`(:325)、`destroy`(:361) —— **没有任何可见性/deactivate 请求**；`deactivate` 是**合成器→IM 的 event**（`:101-113`） | **保持 true**（焦点不变 + `current_enabled` 不变） | 日志：无 A 那行；应用侧 `WAYLAND_DEBUG=1` 看不到 `leave`/`disable` |
| **C 客户端 `disable`（焦点/IM focus_out）** | 客户端 `disable`（XML:120-128）→ `current_enabled=false` → phoc `handle_text_input_disable()` `:371-378` → `deactivate` | **变 false** | `WAYLAND_DEBUG=1` 见 `zwp_text_input_v3.disable` |
⇒ **未测**：本机 stevia 下滑收起究竟落到 A/B/C 哪一条，`reports/ux-ime-line-r72-20261210.md` §②1 只做了代码路径枚举，**没有 journal/WAYLAND_DEBUG 逐条读数** → 标「待确认」。
最小判据实验：`G_MESSAGES_DEBUG=phoc-input-method-relay`（区分 A）+ 在应用侧 `WAYLAND_DEBUG=1` 跑一次收键盘（区分 B/C）+ `busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible`。

### 2.3 我们本地补丁后的链（= #436 现象的真正来源）

```console
$ grep -n "im_activate" patches-userland/phoc-t98-20261203/0001-input-method-activate-on-press.patch
+      phoc_input_method_relay_im_activate (&seat->im_relay, surface);   # phoc_cursor_press_button()，state==PRESSED
+    phoc_input_method_relay_im_activate (&seat->im_relay, surface);     # phoc_cursor_handle_touch_down() ← 每次按下都发
```
投递件 `out/gitlab-r73-phoc/final-0001-*.patch`（= 仓内提交 `e83264b`）把 touch 路径挪到 `handle_touch_up` 的 tap 判定，但仍保留 **pointer press 即 activate**；新函数 `phoc_input_method_relay_im_activate()` 的门 = `input_method != NULL && is_enabled()` + `relay_get_focused_text_input()`。
**顺带发现我方补丁自身一处缺陷（代码级、无需上机）**：按 §2.2-A，客户端**显式**发 `hide_input_panel` 后 `current_enabled` 仍为 true ⇒ 该补丁在「客户端明确请求隐藏」之后仍会在下一次点按重新弹起。

## 3 `issue-body.md` 逐句核（9 句判定）

| 行 | 原句（截） | 判定 | 判据 |
|---|---|---|---|
| 3-4 | 「focus… dismiss the OSK, then drag… **the OSK is shown again on every touch**」 | **[错误]**（对上游） | §1 阴性对照；真实现象只在带 T98 的构建上（`reports/phoc-t114-tap-r72-20261210.md` §3/§4：在役 `/usr/bin/phoc` = `345d1e64…`，即打补丁件；Debian 原件在 `phoc.dpkg-dist` `0f2b6bd8…` **未跑过**） |
| 6-7 | 「scroll 的 touch down 与 tap 的 touch down 是同一事件」 | [可证-已证] | `src/cursor.c:1552-1596` 收到的 `wlr_touch_down_event` 只有坐标/时间/`touch_id`；tap/drag 只能由后续 motion+up 判定 |
| 7-8 | 「滚动不撤焦点，**所以客户端不发 disable/enable**」 | **[过度概括]** | 前半已证（`input-method-relay.c:557-560` 只在换 surface 时撤焦）；后半不成立：GTK 4.22.4 在点击**释放**上重发 `enable`（§5） |
| 8 | 「nothing in the event distinguishes the two cases」 | [可证-已证]（单事件）/ 但作为「合成器无信息可判」则**[过度概括]** | 到 `touch_up` 时位移与时长已知 —— 我们补丁自己就是这么判的（`final-0001` hunk 6：`Δ²≤10² && Δt≤400ms`） |
| 10-11 | 「text-input-v3 没有事件告诉客户端面板被隐藏；`hide_input_panel` 只是 client→compositor」 | [可证-已证] | `text-input-unstable-v3.xml` 的 event 全集 = `enter`(333)/`leave`(347)/`preedit_string`(364)/`commit_string`(390)/`delete_surrounding_text`(404)/`done`(425)/`action`(477)/`language`(490)/`preedit_hint`(555)，无可见性事件；`hide_input_panel` 在 `:528` 是 `<request since="2">` |
| 12-13 | 「`show_input_panel` 是 hint，其 "repeated calls will be ignored"」 | [可证-已证]（**作为规范引文**） | `text-input-unstable-v3.xml:518-525` 原文逐字命中；注：这句只存在于较新的 wayland-protocols（`out/sysroot-sid-arm64/…` 命中 2 次；`/opt/elden/arm64-trixie`、`out/sysroot-trixie-arm64` 副本命中 **0** 次） |
| 13-15 | 「**所以客户端既不知道面板没了、也没有被允许的再请方式**」 | **[错误]**（对 phoc） | `handle_text_input_show_input_panel()` `:267-285` 每次都 `activate_osk`，无去重/无状态；「再请一次」的通道自 v2 起就存在 |
| 14-15 | 「**Whatever the compositor does on the next touch is a guess**」 | **[错误]**（前提不成立） | 上游合成器在下一次 touch 上**什么都不做**（§1） |
| 15 | 「…and so is the input method hiding itself」 | [可证-已证]（无可见性通道）/ 「是猜测」属观点 | input-method-v2 IM→compositor 请求清单（§2.2-B） |
| 18-19 | 修法 1「re-send activate only for a tap. **Works for every client**」 | **[过度概括] / [可证-未证]** | 门 `is_enabled()` 要求 `current_enabled`（`:596-603`）⇒ 对「隐藏即 disable」的客户端无效；且与 GTK4 客户端已有的 tap 门（§5）叠加 = 双次 activate，未测 |
| 20-21 | 修法 2「today **neither** exists」（学不到隐藏 **且** 不能再请） | **[错误]**（后半） | 同第 13-15 行；`show_input_panel` since=2（XML:518） |
| 27 | 「all technical claims verified by hand」 | **[错误]** | 实测样本全部在打补丁构建上；`reports/phoc-t114-tap-r72-20261210.md` §6 自记「T114-a…g **本轮未做**」；上游行为一条未跑 |
**计数：[错误] 5（3-4 / 13-15 / 14-15 / 20-21 / 27）、[过度概括] 2（7-8、18-19）。**

## 4 MR !830 正文/标题的同类问题

| 位置 | 句 | 判定 |
|---|---|---|
| `mr-body.md:5-7` | 「Sending `activate` on every touch down where text input is enabled **restores that path but pops up…**」 | **[过度概括]**：该现在时描述的是**我们 T98** 的行为，上游不存在（§1）；读者会读成「上游现状」 |
| `mr-body.md:14-17` | 「`deactivate` is not sent when the IM hides itself」= 已证；「`show_input_panel` … **repeated calls are ignored for a client that still holds focus**」= **[错误]**（phoc 实作每次都 activate，`:267-285`） |
| 标题 `Activate on tap, not on touch down` | **[过度概括]**：隐含「上游在 touch down 上 activate」= 不成立 |
| `mr-body.md:3-5` | 「a client that keeps focus **never re-sends** `enable`」 | [过度概括]：GTK 会重发（§5），但会被 wlroots 吞（`wlr_text_input_v3.c:225-233`）⇒ 结论方向对、机制写错 |

## 5 guidog 的反例在代码上意味着什么（GTK 4.22.4 本地源码 `/tmp/gtk-src`，`meson.build:2 version: '4.22.4'`）

1. **GTK4 绑 text-input-v3 version 1**：`gtk/gtkimcontextwayland.c:726-728`（`wl_registry_bind(..., &zwp_text_input_manager_v3_interface, 1)`）⇒ 不会命中 phoc 的 v2 早退门（`input-method-relay.c:259-261`）；全文件 `grep show_input_panel|hide_input_panel` = **0 命中** ⇒ GTK 走不了 v2 那条「再请」通道。
2. **GTK 的「请键盘」在点击释放上，且带门**：`gtk/gtktext.c:3092-3107`（`n_press == 1 && !priv->in_drag && current_pos == selection_bound` → `gtk_im_context_activate_osk()`）；`gtk/gtktextview.c:5982-6001`（无选区且可插入才发）——**这正是 guidog 说的「scrolling text element」那个部件**。
3. Wayland 后端把它实现成**重发 enable**：`gtk/gtkimcontextwayland.c:910-924`（`zwp_text_input_v3_enable()`，不发 `show_input_panel`）。另有同 context 早退：`focus_in` 在 `global->current == context` 时直接 return（`:799-800`）；`enter→enable`（`:677-688`）、`leave→disable`（`:690-701`）、`disable→zwp_text_input_v3_disable`（`:656-675`）。
4. ⇒ 他那句「swipe away the keyboard and see how it stays hidden even when scrolling」在代码上有**两条独立支撑**：
   (i) 拖拽滚动时点击手势不以 `released(n_press==1)` 结束（被滚动认领/取消）⇒ 不发 `enable`；
   (ii) 即使发了重复 `enable`，wlroots 在无状态翻转时只 `emit commit`（`wlr_text_input_v3.c:225-233`）⇒ phoc 的 `handle_text_input_enable` 不被触发。
   注：(i) 的手势仲裁我**未在 GTK 源码逐行核到**（未查 `GtkGestureClick` 被 scroll 控制器 cancel 的确切行）⇒ **推断**；(ii) 已核到行。
5. **判定实验（他或我们任一方都能复跑）**：
   - `WAYLAND_DEBUG=1 <gtk4-app>`：分别在「点输入框」「拖拽滚动」两次动作上看 `zwp_text_input_v3@*` 出现的是 `enable`/`commit`/`disable` 及**时机（press 还是 release）**——(i)(ii) 一次分辨。
   - phoc 侧 `G_MESSAGES_DEBUG=phoc-input-method-relay`：出现 `Explcit request to show input panel`（`:283`）/`Explcit request to hide input panel`（`:330`）⇒ 客户端在用 v2 通道；无 ⇒ 走 `enable` 路径。
   - 决定性阴性对照：发行版原件 phoc（本机 `/usr/bin/phoc.dpkg-dist` = Debian `0.59.0-1`，`sha256 0f2b6bd8f4627663…`，见 `reports/phoc-t114-tap-r72-20261210.md` §4）跑「聚焦→收键盘→拖三屏→点一下」，读 `busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible`。

## 6 自查：我们错在哪

| 判据式 | 说明 |
|---|---|
| **把「本地补丁下的行为」当成「上游行为」上报** | 现象观察 = 打过 T98/T114 的 `/usr/bin/phoc`（`345d1e64…`）；断言对象 = 上游 `main`；**两者之间缺一次阴性对照**（Debian 原件 `phoc.dpkg-dist` 从未跑过该动作序列） |
| **违反了本仓已立的判据纪律** | `.pi/AGENT-OPS.md` §3「判据在设备侧 / 无设备证据不得写已修复」＋「一次正反判断」的正向半边（**正向样本必须配阴性对照**）；`reports/ux-ime-line-r72-20261210.md` §①1 与 §②1 **在 r72 已明确写出**「上游 0.59 两处都没有」「于是『反复弹』来自我们自己那枚钩子」——**结论在手，投递时却没带这个限定词**，属"报告与投递件口径不一致" |
| **把规范文本当实现事实** | `show_input_panel` 的 "repeated calls will be ignored" 是 XML 措辞；phoc 的实现（`:267-285`）相反。协议文本 ≠ 合成器行为，须两侧各核一次 |
| **`verified by hand` 用词越界** | 手测的是本地构建 + 手读的是协议 XML；上游行为一条未跑 ⇒ 应写 `read from spec/patches, baseline not measured` |
| **防复发门（今后提上游 issue/MR 前必须过）** | ① `git grep` 上游 tag 里"我方引用的符号"（本次一秒可判：`im_activate` 零命中）；② 在**发行版原件包**（`*.dpkg-dist` / chroot pristine）上跑一次同一动作序列，读数为阴性才算"上游缺陷"；③ 正文每个普遍句都必须带「客户端/条件」限定；④ 引用协议文本必须写「spec wording」而非「implementation behaviour」；⑤ 投递件口径与本地报告口径做逐句 diff（本次 r72 报告正确、r73 投递件丢限定词）。建议总管把 ①② 落进 `scripts/` 上游化门。 |

## 7 待确认 / 最坏诚实结果

- 待确认：①§2.2 收起路径本机属 A/B/C 哪条（无日志读数）；②§5(i) GTK 手势仲裁的确切行（未核）；③phoc main 所用 wlroots backport（`subprojects/packagefiles/wlroots/text-input-v2/0003-*.patch` 只新增 show/hide handler，未改 `text_input_commit` 的翻转判定 ⇒ 判定在 0.20.x 副本上核过，main 生成树逐字复核待做）；④「上游 OSK 被 IM 自己收起后客户端无法再请回」是否为真缺陷 —— **必须先在干净发行版包上实测**。
- 最坏诚实结果：**#436 与 !830 均需撤回**；我方对外材料（issue/MR commit message 的 `verified by hand`）需更正留痕；若上游后续判定「重复 `enable` 被吞」为缺陷，也要以**新 issue + 干净基线数据**重开，而不是复用本次结论。
