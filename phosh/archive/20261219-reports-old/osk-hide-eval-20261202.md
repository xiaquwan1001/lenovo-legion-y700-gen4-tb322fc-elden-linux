# 研究：本机 OSK 没有「收起」入口（焦点在 foot 这类非文本输入客户端时）

> 只读评估，2026-12-02。目标落盘名 `archive/20261219-reports-old/osk-hide-eval-20261202.md`（本轮按运行约束只写到 artifacts 路径）。
> 源码依据用**本机已有上游树**（无网络也能复算）：
> `build/sync-phosh-20261129`（phosh `main` @ `d587ead`，= `rel-0.59.0` 合并点）、
> `build/sync-stevia-20261129`（Stevia `0.59.0`）、`build/sync-phoc-20261129`（phoc `0.59.0` + 我方在役补丁，`git log` 见 `50968fa`）。
> 设备现态（只读命令）：内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`、`Phoc 0.59.0`、`Stevia 0.59.0`（`/usr/local/bin/phosh-osk-stevia --allow-replacement`，pid 1147652）、`phosh` pid 1147468、`foot --server` pid 1148584。

## Summary
这套栈里 OSK 的**可见性只有一个真源：Stevia 自己的 `surface-visible`**，它由 `zwp_input_method_v2.activate/deactivate`（phoc 发）驱动，并向 `sm.puri.OSK0.Visible` 双向镜像；phosh（0.59）**只镜像、不决策**，**没有任何「焦点离开文本输入就隐藏」的规则**。foot 不建 text-input-v3 对象 ⇒ 永远不发 `enable/disable` ⇒ 这条链对它完全不生效，键盘一旦被人为唤出（长按 home bar 的 powerbar → `SetVisible(true)`），**再没有任何状态变化会把它收回去**，只剩两条「官方但不可发现」的退路：**在键盘上快速下滑**（stevia 自有 GTK 手势）和**再长按一次那条 5 px 高的 powerbar**。本机不是配置缺，而是**栈本身就没有「显式收起键/可见入口」**，且 powerbar 的可见标记实测只有 ~432×5 设备像素。

## 结论表（每问一行）

| # | 问题 | 结论 | 证据强度 |
|---|---|---|---|
| 1 | 显示/隐藏由谁决定 | 唯一真源 = stevia `PosInputSurface:surface-visible`；输入 = phoc 的 `im.activate/deactivate`（来自 text-input `enable/disable`、`show/hide_input_panel`、或焦点离开**已聚焦的** text-input）；phosh 仅镜像 `sm.puri.OSK0` | 直证（源码） |
| 2 | 官方有没有「收起」入口 | **有 3 个**：① 键盘上快速下滑（stevia，`MIN_Y_VELOCITY=1000`）② 长按 home bar 的 powerbar（phosh，双向 toggle）③ DBus `sm.puri.OSK0.SetVisible(false)`。**没有**：布局里的收起键、菜单项、p-m-s 开关、标准协议的用户侧入口 | 直证（源码+NES 要+设备实测） |
| 3 | 本机为什么不行 | **不是配置缺**（`screen-keyboard-enabled=true`、`osk-unfold-delay=1.0`、legacy `elden-ime-focusd` = disabled）。是「foot 无 text-input ⇒ 无自动收」＋「唯一可见入口是 5 px 细线」＋「下滑手势藏得深且从未上机验过」。`#753` **不同源**（见下） | 直证（设备只读）+ 推断 |
| 4 | 候选手法 | ① gsettings/DBus 级（零代码，可机判）② stevia 布局加「收起」键（本机补丁 vs 上游 MR）③ phosh/phoc 焦点规则（**上游已有 open issue，不要造**）④ 触屏手势（stevia 已有，phoc 不必改） | 直证偏多 |
| 5 | 上游现状 | `phosh#1329`(open, 2026-04-06)、`phosh#1196`(open, 2025-02-06)、`phosh#995`(open, 2023-11-07)、`phosh#667`(closed 2024-08-16) —— **同类诉求已存在且长期 open** | 直证（GitLab API） |

## 机制（文字版图）

```
[客户端] zwp_text_input_v3.enable + commit            (仅「文本输入」客户端；foot 不发)
        │
        ▼  wlroots text_input
[phoc] src/input-method-relay.c
        handle_text_input_enable()            :271-292   → activate_osk()
        handle_text_input_show_input_panel()  :295-313   → activate_osk()
        handle_text_input_disable()           :400-407   → relay_disable_text_input()
        handle_text_input_hide_input_panel()  :353-357   → relay_disable_text_input()
        text_input_relay_unset_focus()        :389-397   → relay_disable_text_input()   ← 焦点离开「已聚焦」的 text-input
        relay_disable_text_input()            :336-351   → zwp_input_method_v2.send_deactivate()
                                     ↑ 全部带闸门 `text_input_is_focused()`（:219 focused_surface != NULL）
        ▼  zwp_input_method_v2.activate / .deactivate
[stevia] src/pos-input-method.c handle_activate() :89 / handle_deactivate() :110
        ▼  属性 "active"
[stevia] src/pos-app.c:298-305  g_object_bind_property_full(im,"active" → input_surface,"surface-visible")
        src/pos-app.c:173-200  set_surface_prop_surface_visible()：再与 screen-keyboard-enabled /
                               activation_filter(ignore-activation) / hw-Tracker 相与
        ▼  属性 "surface-visible"
[stevia] src/pos-app.c:292-297  surface-visible ⇄ org.freedesktop… `sm.puri.OSK0.Visible`（BIDIRECTIONAL, SYNC_CREATE）
        ▼
[phosh]  src/osk-manager.c:100-113 set_visible_real() → DBus sm.puri.OSK0.SetVisible(bool)
         src/osk-manager.c:157-168 on_visible_changed()：注释「Just need to sync the property, osk shows/hides itself」
         src/osk-manager.c:25-31 ：「there's no way to ensure keyboard state via this interface …
                                   Any text input can make the keyboard show again」
         src/osk-manager.c:146-154 on_availability_changed()：available 变假 ⇒ SetVisible(false)
         src/osk-manager.c:175-181 on_shell_locked_changed()：锁屏 ⇒ SetVisible(false)
```

要点（全部直证）：

1. **phosh 0.59 里没有 `PhoshOSK` 控件**：`src/` 只有 `osk-manager.c`（`PhoshOskManager`）。旧名 `phosh_oskkbd`/`PhoshOSK` 在 0.59 已不存在；`phosh_osk_manager_set_visible()`（`osk-manager.c:314-322`）就是全部对外开关，调用者只有两处：`home.c:377-403`（powerbar 长按）与 `lockscreen.c` 的锁屏关系。
2. **phosh 无任何「按焦点自动隐藏」逻辑**：全仓 `grep "set_visible (osk"` 只有 home/lockscreen 两处。焦点规则完全在 phoc（上面第 3/4/5 行）。
3. **为什么 foot 不隐藏**：foot 不发 `zwp_text_input_v3.enable` ⇒ phoc 侧没有它的 `PhocTextInput` ⇒ `set_focus`（`input-method-relay.c:650-681`）里没有任何对象需要 `unset_focus` ⇒ 没有 `deactivate`。对 foot 而言 OSK 的「显示/隐藏」是纯手动状态位，`sm.puri.OSK0.Visible=true` 之后**没有任何自动回退路径**（除锁屏/OSK 掉线）。
4. **点键盘不会抢焦点**：`kbd-interactivity=FALSE`（`pos-app.c:283`），phoc 只在 `layer->current.keyboard_interactive` 为真时才 `set_focus_layer`（`cursor.c:1618-1631`、`1413-1420`）⇒ 敲键盘不会触发 deactivate（设计如此）。
5. **phoc 的 OSK 层管理**：`layer-shell.c:243-254 find_osk()` 按 namespace `"osk"` 认；`layer-shell.c:446-505 update_osk()` 只在「有 layer 拿到焦点且其 IM enabled」时把 OSK 抬到 OVERLAY。

## 现有入口逐条（有/没有 + 证据）

| 入口 | 有/没有 | 证据 |
|---|---|---|
| 键盘上「快速下滑」收起 | **有** | `pos-input-surface.c:339-352 on_swipe()`：`velocity_y > 1000 && > 2*|vx|` ⇒ `set_visible(FALSE)`；手势 `pos-input-surface.c:2523-2528`（`GTK_TYPE_GESTURE_SWIPE`, `propagation-phase=CAPTURE`, `touch-only=TRUE`），**无条件安装**；常量 `MIN_Y_VELOCITY 1000` 见 `:48`；NEWS「Allow to swipe close the keyboard」(0.41.0)、「Lower velocity needed to swipe close the OSK」(0.42.0)；上游 MR `stevia!125` merged 2024-09-09、`stevia!144`（防误收） |
| home bar powerbar 长按 toggle | **有（双向）** | `home.c:377-403 on_powerbar_pressed()`：`osk_new_state = !osk_current_state` → `phosh_osk_manager_set_visible()`；手势 = `src/ui/home.ui:70-76`（`GtkGestureLongPress` 绑在 `powerbar` 这 200×15 的盒子上）；延时系数 `mobi.phosh.shell osk-unfold-delay`（`data/mobi.phosh.shell.gschema.xml:97`，设备现值 `1.0`）；NEWS 0.35.0「Make home bar smaller. OSK opens via long press on pill.」 |
| stevia 按键布局里的 hide/close 键 | **没有** | 布局文件只描述键位；`pos-input-surface.c:2464-2471 entries[]` 的 action 只有 `clipboard-paste / settings / select-layout / menu / speech-input`；菜单 UI `src/ui/input-surface.ui:75-100` 只有 layouts + config 两组 |
| stevia 其它 GUI 入口 | **没有** | `grep -i "hide\|close"` 于 stevia `src/` 仅命中 `pos-indicator-popup-hide`（指示器弹出层），与键盘无关 |
| phosh 顶层下拉/手势收起 | **没有** | 0.59 无此代码；`phosh#995`（open, 2023-10）正是「讨论一个统一的隐藏/关闭手势」，至今只是设计讨论 |
| p-m-s（phosh-mobile-settings）开关 | **没有** | 上游 `src/ms-osk-panel.c`（975 行，repo `main`）只绑 `screen-keyboard-enabled`、`osk-unfold-delay`、布局/快捷键/高度/hw 键盘/指示器/completion；无「立即隐藏/可见性」控件 |
| 标准协议 | **只有客户端侧一种** | `zwp_text_input_v3.hide_input_panel`（客户端请求收起自己的输入面板；phoc 已实现 `input-method-relay.c:353-357`）。`zwp_virtual_keyboard_v1` 只发键、无可见性；`zwp_input_method_v2` 无可见性；**没有**「用户侧全局收起」协议 |
| 脚本/DBus 口 | **有** | `src/dbus/sm.puri.OSK0.xml`：`method SetVisible(b)` + `property Visible (read)`；设备实测 `busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible` → `b false`（当前隐藏态） |

## 本机为什么不行（Q3）

- **不是配置缺**：`gsettings get org.gnome.desktop.a11y.applications screen-keyboard-enabled` = `true`；`mobi.phosh.shell osk-unfold-delay` = `1.0`；`mobi.phosh.osk ignore-activation` = `['org.gnome.Calculator']`（未含 foot，但这条只管「不自动展开」，与收起无关）；`elden-ime-focusd.service` = **disabled**（0.46 期的 fcitx 桥没在跑，排除「外部脚本把 Visible 顶住」）。
- **不是 phoc 补丁导致**：在役 phoc 的 `input-method-relay.c` 相对 0.59 只有两处 DIAG `fprintf` + `osk-versiongate`（去掉 `enable` 里的 version≥2 早退，见 `git show 50968fa -- src/input-method-relay.c`）；`deactivate` 路径**未改**。`gesture-edge-swipe.c` 只在**左/右**边缘 `edge_width` 带内识别（`gesture-edge-swipe.c:155-160`），不吃中部下滑。
- **真正的三个本机因素**（按可疑度）：
  1. **foot 场景无自动收回**（机制根因，见上第 3 点）——键盘一定是被手动唤出的。
  2. **唯一「看得见」的入口是 powerbar 那条细线**：11-12 落在库的截图 `reports/artifacts/ime-osk-focusd-20261112/firefox-urlbar-osk.png`（1904×3042）**键盘弹起时**逐像素量得：白色 powerbar 位于 `y = h-28 … h-24`、`x = 736 … 1168` ⇒ **432×5 设备 px**，在键盘下方 76 px 的黑色间隙里。控件本身是 200×15 逻辑 px（scale 3 ⇒ 600×45 设备 px），但**画出来的可见标记只有 5 px 高**。
  3. **下滑手势从未在本机验收**：库里唯一相关记录是 `archive/20261219-reports-old/t29-u3u4-pending-accept-20261130.md:88`「展开态『下滑收起键盘』只能从键盘上方那条看不见的带子拖起，可见键盘区拖不动」——但那份报告的 `drag-handle 15/274`、`margin -587`、`902→` 几何读数与 **phosh 自己的 draggable 层表面**（`home.c:94` 继承 `PHOSH_TYPE_DRAG_SURFACE`，`drag-surface.c:273` 才 `set_drag_handle`）吻合，而**在役 stevia 二进制里没有任何 `zphoc_draggable_layer_surface` 符号**（`strings usr/local/bin/phosh-osk-stevia | grep zphoc` 只有 device-state 三个）⇒ T29 §4 很可能把 **home 表面**的把手当成了 OSK 的把手。**该结论存疑，见「矛盾」节。**
- **`#753` 不同源**：`PITFALLS #753` 记的是 droidloom 的图形 Android IME 窗口不投影到宿主；项目里「`#753` 同源」是**可观测性**口径（layer-shell 表面不在 `wlr-ctl` 的 foreign-toplevel 列表里，宿主侧脚本看不见 OSK）。它解释的是「为什么脚本判不了键盘可见」，**不是**「为什么收不起来」。判「键盘可见/不可见」只能读 `sm.puri.OSK0.Visible` 或 `grim` 像素。

## 候选手法（按代价排序，各给判据）

| # | 手法 | 谁该做 | 上游先例 | 代价 | 验收判据（可机判） |
|---|---|---|---|---|---|
| ①a | **DBus 收起**：`busctl --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b false` | 本机（0 代码） | 接口自 0.44 就有（`sm.puri.OSK0.xml`），phosh 自己就这么调 | 1 条命令 | 前置 `Visible=true` ⇒ 调用后 `get-property … Visible` = `b false`，且 `grim` 两张整帧 md5 不同、键盘区回到底色 |
| ①b | **a11y 开关当逃生阀**：`gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled false` | 本机（0 代码） | `osk-manager.c:146-154 on_availability_changed()` 会连带 `SetVisible(false)` | 一条命令；副作用 = 键盘全局禁用（需再开回） | 同上 + `set … true` 后 `available` 恢复（`busctl get-property` 的 Visible 可再被置真） |
| ①c | 把 ①a 挂到一个**已有**触发点 | 本机 | 无（phoc 只绑 `org.gnome.desktop.wm.keybindings` 的固定 action 名，见 `keybindings.c:742-790`，**没有** mutter 式 `custom-keybindings` exec） | 需一个小 daemon（lisgd 只能边沿手势；B 边向下划物理上不可行） | 触发后同 ①a |
| ② | **给 stevia 布局加「收起」键**（`on_swipe` 已有 `set_visible(FALSE)` 的现成路径，加一个 key → `win` action） | 本机补丁（`patches-userland/stevia-059-20261129/`，与 T49 的 keypad 补丁同套路）**或**上游 | 无先例：`stevia#62`「Move special keys to layouts」、`#121`「system keys 独立抽象」都还 open；**没有任何 issue 要「hide 键」** | 本机 1–2 h；上游要先问落点（T79：guidog 要求先问后写） | 真手指点该键 ⇒ `Visible=false` + `grim` 无键盘；回归 = `scripts/ime-single-stack.sh --check` C1–C9 全绿 |
| ③ | **焦点离开文本输入时隐藏** | 上游（phoc/phosh） | **已有 open 诉求，不要重复造**：`phosh#1329`(2026-04-06, open)、`phosh#1196`(2025-02-06, open)、`phosh#995`(2023-11-07, open)；且 0.59 的 `deactivate` 已覆盖「从输入框移到 foot」这一半——**缺的是「手动唤出后无人认领」这一半**，属设计取舍（`osk-manager.c:25-31` 明说这是 DBus「偏好」而非状态） | 高（跨仓、要维护者定语义） | 不适用（先看 #1329 结论） |
| ④ | **触屏手势（键盘下滑收起）** | 不需要新代码 | 已在 stevia 里（`stevia!125` merged）；**不需要 phoc 支持**（纯客户端 GTK 手势，phoc 只负责把触摸送到 OSK 表面） | 0 | 见下机判清单 T3（uinput 注入下滑 ⇒ `Visible` 翻假） |

## 需要上机机判的清单（每条都给命令）

全部经 `scripts/device-ctl ssh`，会话 D-Bus 前缀：
`su - xuqianhui1001 -c 'export XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus; …'`

| ID | 判什么 | 命令 | 期望 |
|---|---|---|---|
| T1 | DBus 收起的**唯一真源**成立 | `busctl --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b true` → 读 Visible → `… b false` → 再读 | true→false 翻转；`grim` 两帧 md5 不同 |
| T2 | powerbar 长按可达性（真手指或注入长按底边中线 x≈952,y≈h-15） | `device-ctl tap` 不行（点太短），用 `tools/uinput-touch long-press` | 长按后 Visible 翻转；若 0.59 上不可达则记录「键盘遮住底边」 |
| T3 | 键盘区下滑能否收起（**关键**，也是 T29 存疑点） | 先 `SetVisible true`，再 `uinput-touch swipe` 键盘中部向下（注：raw 轴 = `x↔视图y`，见 `t29` §3 换算），≥1000 逻辑 px/s | `Visible` 翻假；若假 ⇒ 确认「可见键盘区收不起」，② 才有必要 |
| T4 | 「上方透明带」是否属于 OSK 表面、是否吞掉 foot 的触摸 | 开 `mobi.phosh.Phoc.DebugControl.TouchPoints` 打点 + `grim`；同时看 `journalctl -b -t phoc \| grep -i "drag_start\|Draggable Layer surface"` | 判定 T29 §4 的 `drag-handle 274` 属于 **OSK** 还是 **home 表面**（本机静态分析倾向后者） |
| T5 | phoc 是否真的对 foot 不发 deactivate | 临时把 stevia 的 glib 日志开起来（等同 T29 §2 的 D-Bus LogDomains 手法，作用于 stevia 不可用 ⇒ 改用 `phoc` 侧 `DIAG`/`phoc-cursor` 域）或 `WAYLAND_DEBUG=1 foot` | 从 GTK 输入框焦点→foot：`deactivate` 出现（预期有）；手动唤出后无任何 `activate/deactivate`（预期无） |

⚠️ T1/T3 会**瞬时改变设备状态**（键盘显隐），按纪律需先用 `scripts/trial.sh record` 记一条 trial、并得到用户放行。

## 矛盾 / 缺失证据

1. **T29 §4 的「OSK 把手」归属矛盾（重要）**：`archive/20261219-reports-old/t29-u3u4-pending-accept-20261130.md:88` 断言展开态 OSK 的可拖区是「表面顶 274 逻辑 px」。但静态证据指向另一解释：`set_drag_handle` 的**唯一**客户端实现是 phosh `src/drag-surface.c:273`，其使用者是 `PhoshHome`（`home.c:94`）与 `PhoshTopPanel`（`top-panel.c:123`），而 `PhoshHome` 的几何正好是「y=32、高 602、折叠 margin -587（= -602+15）」——与 T29 记的 `0,32 1013x602` / `-587` / `drag-handle 15` 完全一致。在役 stevia 二进制**不含** `zphoc_draggable_layer_surface` 符号。⇒ **T29 §4 可能把 home 表面当成 OSK**；未下结论，列入 T4 机判。
2. **stevia 的 GTK 下滑手势在本机是否真的生效未知**：代码无条件安装，但库里没有任何上机通过记录；`phosh#1196` 只说「用手势在 OSK 上滑掉」，未涉及「可见键盘区」。
3. **上游 issue 的维护者回复取不到**：`issues/:iid/notes` 需鉴权（`401 Unauthorized`），故 `phosh#667`（2024-08-16 closed）与 `stevia#85`（2026-11-04 closed）的关闭理由**未取证**；#667 的标题与正文是同类诉求，关闭原因可能是「已有下滑手势」。
4. **0.59 上「键盘弹起时 powerbar 是否仍在最底且可点」未上机确认**：唯一截图是 0.46 期（11-12）。phoc 的 layer 排序按 `output->layer_surfaces` 插入序（`layer-shell.c:124-215`、`274-310`），home 表面先建 ⇒ 应占最底 15/20 px；`phosh#967`（closed 2023-07-06，「Remove bottom bar when squeekboard is showing」被关）也说明上游有意保留底栏。

## Sources
- Kept：
  - `build/sync-phosh-20261129`（本地 phosh `rel-0.59.0` 树）—— `osk-manager.c`/`home.c`/`ui/home.ui`/`data/mobi.phosh.shell.gschema.xml`/`drag-surface.c` 的机制直证。
  - `build/sync-stevia-20261129`（本地 Stevia 0.59.0）—— `pos-app.c`/`pos-input-surface.c`/`pos-input-method.c`/`dbus/sm.puri.OSK0.xml`/`NEWS`。
  - `build/sync-phoc-20261129`（本地 phoc 0.59.0 + 在役补丁）—— `input-method-relay.c`/`layer-shell.c`/`cursor.c`/`gesture-edge-swipe.c`，并用 `git show 50968fa` 区分上游与我方改动。
  - `https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2F{phosh,stevia,phoc}/issues?search=…`（公开 API，2026-12-02 现查）—— issue/MR 编号与时间。
  - `https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphosh-mobile-settings/repository/files/src%2Fms-osk-panel.c/raw?ref=main` —— p-m-s 无隐藏控件。
  - `reports/artifacts/ime-osk-focusd-20261112/firefox-urlbar-osk.png`（本机像素实测 432×5 的 powerbar）。
  - `archive/20261219-reports-old/t29-u3u4-pending-accept-20261130.md`、`PITFALLS/README.md`（#753 行）。
- Rejected：
  - `TASKS/G1.md` G1-38 与 `archive/20261219-reports-old/ime-osk-lifecycle-20261112.md` 的自动收起链（0.46 + `elden-ime-focusd`/fcitx kimpanel）—— 该服务现 `disabled`，与 0.59 栈无关，若照抄会把「自动收起」误判成已实现。
  - `archive/20261219-reports-old/phosh-touch-ux-gap-vs-ios-android-harmony-20261201.md:28`（写「OSK=squeekboard、收起=home-bar fold」）—— squeekboard 早已换 Stevia，且「收起=fold」是现代码里不存在的说法，只作对照。
  - 网络搜索聚合页（无一处给出比源码更强的证据）。

## Next steps（值得做的只有 3 件）
1. 先跑 **T1 + T3**（~10 min，需用户放行一次状态瞬变）：这两条直接决定「是入口问题还是手势坏了」。
2. **T4** 把 T29 §4 的归属钉死（读 `phoc` 的 `Draggable Layer surface …` 日志 + TouchPoints 打点），否则以后每轮都会被这条错误前提带偏。
3. 若 T3 判「可见键盘区收不起」⇒ 走候选 ②（本机 stevia 补丁加收起键，成本 1–2 h），并**先在** `phosh#1329` 下问一句再谈上游（T79 纪律：先问后写）。

## 一句话「最可能真因」
**foot 不建 text-input，所以整条 `deactivate` 隐藏链对它天然不存在；键盘唯一的「看得见」的开关是 home bar 上那条实测 432×5 设备像素的 powerbar，而真正能收起它的「键盘上下滑」是个零可见提示、且本机从未验收过的手势 —— 也就是说：能力在，入口不在。**
