# 外接键鼠 / 壳层交互 — 主机侧只读定位（第七十二轮 lane C，2026-12-10）

> 性质：**纯源码定位**。零上机、零外发（仅 GitLab 只读 GET）、零设备访问；唯一写入 = 本报告。
> 行号来源（全部本轮 `grep -n` / `sed -n` 实得）：
> - phoc = `out/phoc-stack-r65/phoc-src`，git `51808950` = `v0.59.0-8-g5180895`，**与在役 phoc 0.59 bundle 同基线**（该树有 174 条浅历史，够跑 `git log --oneline -- <path>`）；
> - phosh = `elden-cache/build/sync-phosh-20261129`（`v0.59.0` = 设备 `phosh 0.59.0-1+b1` 同版本）。**本地 phosh 树无历史**（`git log --oneline | wc -l` = 1）⇒ phosh 侧 sha 只能走只读 API，已在 §3 标注。

## 1. 三行表

| 问题 | 层级 | 文件:行 | 本机可改还是上游缺能力 | 真机最小判据（改了就能验） |
|---|---|---|---|---|
| **Alt+Tab 切换很差**：现在是 phoc 偷键后做**无 UI 的焦点轮转**（`handle_cycle_windows` → `phoc_seat_cycle_focus`：有焦点时只 `peek_tail`/`nth(1)` ⇒ 实为「在两个窗口间来回切」，≥3 窗瞎切、零预览）。抽屉层 = phosh `PhoshHome` 的 `FOLDED↔UNFOLDED`（内容 `PhoshOverview`+`PhoshAppGrid`；**没有 `PhoshSwitcher` 这个类**，`grep -rni switcher src/*.c src/*.h` = 0 命中，任务书这处假设需更正） | **phoc 消费 / phosh 呈现** | 消费点 `phoc:src/keybindings.c:777,779`（上游自己留 TODO 在 `:775`）；handler `:148/:155`；无 UI 的轮转 `phoc:src/seat.c:1536`；抽屉状态机 `phosh:src/home.c:520`（`toggle_application_view_action`）、`:538`（`add_keybindings`）、`:548,554`（`PHOSH_UTIL_BUILD_KEYBINDING`） | **本机可改、零代码**：`<Alt>Tab` 只在 phoc 的 `switch-applications` 默认值里（`/usr/share/glib-2.0/schemas/org.gnome.desktop.wm.keybindings.gschema.xml:83` = `['<Super>Tab','<Alt>Tab']`），phosh 的 `toggle-application-view` 抓键走私有协议可接收 Alt 组合（`phoc:src/phosh-private.c:198` `combo->modifiers >= WLR_MODIFIER_CTRL`）⇒ 把 Alt+Tab 从前者摘掉、加进后者即可复用抽屉 | ①`gsettings get org.gnome.shell.keybindings toggle-application-view` 先确认基线（**宿主与 sysroot 都没有 gnome-shell schema，本 lane 无法核默认值**）；②改后按 Alt+Tab ⇒ 抽屉展开（与下拉同一态）、再按收回；③`journalctl --user -u phosh`（或 phosh stderr）**无** `Accelerator <Alt>Tab not subscribeable` |
| **鼠标没法下拉程序栏 / 没法拖底部 bar** | **phoc（拖拽识别）+ phosh（抓取带几何）**，**不是** touch-only 过滤 | ① pointer 确实喂进 gesture：`phoc:src/cursor.c:1492`（button，且 `:1486` 的 `is_touch` 只用来**跳过** touch 派生的 button）、`:1471`（motion）⇒ **phoc 0.59 无「只接 touch」门**；② HANDLE 模式回落点判定：`phoc:src/layer-shell-effects.c:1424`（HANDLE 才查 handle）+ `:1345` `point_is_handle`（bottom anchor `:1362` `sy < drag_handle`）；③ handle 宽 = app-grid 的 y（`phosh:src/home.c:159,178-188`），折叠态 = 整条可见带 = **15 逻辑 px**（`phosh:src/home.h:16` `PHOSH_HOME_BAR_HEIGHT 15`）⇒ 鼠标 1 px 热点要正中 15 px 条（scale 3 = 45 物理 px），且 `:170-175` 在「已展开且无运行活动」时 `drag_mode=NONE`；④ 鼠标**点击**本来就被显式放行：`phosh:src/util.c:455` `phosh_util_gesture_is_touch` + `phosh:src/home.c:243`（`is_touch==FALSE` ⇒ 直接 toggle）+ `phosh:src/top-panel.c:502` | **本机可改（phosh 一处几何/开关）**；但「pointer 友好」的完整形态（hover 反馈、拖拽光标）上游缺能力 | ①`G_MESSAGES_DEBUG=phoc-cursor phoc` 下鼠标按住 bar 应有 `on_drag_begin` + `phoc_draggable_layer_surface_drag_start: …`；**没有** ⇒ press 没到 gesture，查 `libinput debug-events` 与 seat cap（`phoc:src/seat.c:746`）；**有但被拒** ⇒ 日志是 `drag_start ... REJECTED`，即 §1 ②③ 的 handle 判定。②改后：鼠标按住 bar 上划 ⇒ 抽屉跟手展开；横划（`DRAG_REJECT_THRESHOLD`）⇒ 不误开 |
| **Esc 退不了页面 / Alt+F4 无效** | **phoc**（两条都在合成器），phosh 只有组件级 Esc | Esc = `phoc:src/keyboard.c:191`（硬编码 compositor binding：只`end_grab` 三件套，且 **`return false` 继续透传**给客户端）；Alt+F4 = `phoc:src/keybindings.c:743`（`close` → `handle_close` `:190`）。会静默吞掉所有 binding 的闸 = `phoc:src/keyboard.c:401`（`shortcuts_inhibit` 为真时整段跳过）+ 判定 `phoc:src/seat.c:2063`（只看 focus surface 自己是否 inhibit）；seat 能力判定 = `phoc:src/seat.c:718`（`seat_has_keyboard`）→ `:740,746`（`WL_SEAT_CAPABILITY_KEYBOARD`）+ `phoc:src/input-device.c:322`（libinput 设备须含 `KEY_A`+`KEY_ENTER`+`KEY_SPACE`，否则要 udev `ID_INPUT_KEYBOARD`） | **Esc = 上游缺能力**（Linux 无 back 语义，维护者 2026-11-28 立场见 `TASKS/dim/D13.md`）；**Alt+F4 = 本机可诊断**（若 seat 不广告 keyboard 是驱动/udev 面，与 lane A「本 boot 零外设 USB 枚举、xHCI 未现」合看） | 插键鼠后 `busctl get-property org.gnome.Shell…`/`wayland-info` 看 `wl_seat` capabilities 是否含 `KEYBOARD`；再 `G_MESSAGES_DEBUG=phoc-keyboard` 按 Alt+F4：无 `New keybinding close`/`handle_close` ⇒ 键没进 phoc；有 `shortcuts_inhibited` 日志 ⇒ 是 focus 客户端 inhibit。Esc 侧判据同 D13：`gsettings get …wm.keybindings close` 加 `XF86Back` 才可用 key 代 back |

## 2. 证据段

**A. Alt+Tab 的现状（phoc 侧，实得）**
- `phoc:src/keybindings.c:775-780`：`/* TODO: we need a real switch-applications but ALT-TAB should do s.th. useful */` → `phoc_add_keybinding(..., "switch-applications", handle_cycle_windows, NULL)` 与 `"switch-applications-backward"`。**上游自己承认这不是 switch-applications**。
- `phoc:src/keybindings.c:148,155` → `phoc_seat_cycle_focus(seat, TRUE/FALSE)`；`phoc:src/seat.c:1536` 起：`g_queue_is_empty` 早退、`has_focus` 假时取 `peek_head`、有焦点时 forward 取 `peek_tail`、backward 取 `peek_nth(1)` ⇒ **只有「当前 ⇄ 上一个」两档，没有 MRU 栈、没有 UI**。
- 默认键 = `['<Super>Tab','<Alt>Tab']`（宿主 schema 第 83 行实读）；设备侧 `close` = `['<Alt>F4']`（D13 已实测）。
- phosh 侧抓键通道：`phosh:src/keyboard-events.c:163`（`phosh_private_keyboard_event_grab_accelerator_request`）→ phoc 实现 `phoc:src/phosh-private.c:226`，订阅许可闸在 `:198`（`modifiers >= CTRL` ⇒ Alt(8) 通过）。

**B. 拖拽链路（为什么不是 "touch-only"）**
- `phoc:src/cursor.c:1486` `is_touch = event->pointer->base.type == WLR_INPUT_DEVICE_TOUCH;` + `:1489-1493`：**非 touch 才**把 button 事件喂 gesture（touch 走 `:1565/1652` 的 TOUCH_* 分支）⇒ 鼠标按/放**一定**进 `PhocGestureDrag`。
- `phoc:src/layer-shell-effects.c:1424-1427`：HANDLE 模式下 `!is_handle` ⇒ `PHOC_DRAGGABLE_SURFACE_STATE_REJECTED`；`point_is_handle` `:1345`，bottom-anchored 判据 `:1362` `return sy < drag_handle;`。
- handle 的实际值：`phosh:src/home.c:178-188` 用 app-grid 的 y 坐标当 handle 下发给 phoc（`phosh:src/drag-surface.c:273,580` → `zphoc_draggable_layer_surface_v1_set_drag_handle`）；折叠态该值 = 15（t29 报告设备实测 `drag-handle 15` 与 `home.h:16` 一致）。⇒ **能抓的带子就是那 15 px 条本身**，鼠标可命中但没有容错/反馈。
- 「已展开 → 无运行活动」时 `drag_mode = NONE`（`phosh:src/home.c:170-175`）⇒ 抽屉本身不可拖，只能点击/手势收回（与「鼠标拖不动」体感叠加）。
- 结论：静态面**没有**「只接 wl_pointer 的 touch 类事件」这类门；`PhoshDragSurface` 是 phoc 私有协议 `zphoc_draggable_layer_surface_v1` 的客户端代理（`phosh:src/drag-surface.c:54`），位移与阈值全在 phoc 服务端（`layer-shell-effects.c:1282 accept_drag`、`:1486` reject 阈值、`:1493` accept 阈值）。

**C. Esc / Alt+F4 / seat 能力**
- Esc：`phoc:src/keyboard.c:191-199` 只做 `end_grab` 并 `return false`（`:200`）⇒ 事件照常透传；「退页面」只能由应用决定。phosh 的 Esc 全是**组件级**（`phosh:src/top-panel.c:963` 的 `gtk_binding_entry` 只在面板 binding set 内生效、`phosh:src/system-modal-dialog.c:222`、`phosh:src/home.c:489` 展开态收起）⇒ 焦点在 app 时整条链上没有 back 语义。
- Alt+F4：`phoc:src/keybindings.c:743` → `handle_close`（`:190`）→ `phoc_view_close`；`shortcuts_inhibit` 闸在 `phoc:src/keyboard.c:401`，判定 `phoc:src/seat.c:2063`（遍历 inhibitor 只比对 `keyboard_state.focused_surface`）。
- 外接键盘归类：`phoc:src/input-device.c:304-341`（`libinput_device_keyboard_has_key(KEY_A/KEY_ENTER/KEY_SPACE)` 或 udev `ID_INPUT_KEYBOARD`）；seat 汇总 `phoc:src/seat.c:718-733` → `:740-750` `wlr_seat_set_capabilities`。⇒ 键盘被误归类时客户端**一个字都收不到**，与「Alt+F4 无效」同症状。

## 3. 可参考的上游提交 sha 表

| # | sha（短） | 日期 | 标题 | 参照价值 | 在本机基线 |
|---|---|---|---|---|---|
| 1 | `f9eac69916e4` | 2026-08-07 | phoc: layer-shell-effects: Separate user and compositor driven surface movement | 把「用户拖动」与「合成器动画」两条位移路径拆开（本机树 10 行 + 协议 19 行）；给 pointer 加行为必须落在这条分界上 | 已含（`git log --oneline -- src/layer-shell-effects.c` 首条） |
| 2 | `a9e2c3db0507` | 2026-09-10 | phoc: cursor: Check touch point right before use | `on_drag_update` 里 `wlr_seat_touch_get_point()` 判空；pointer 走同函数时照抄这条防崩 | 已含 |
| 3 | `20b66c847216` | 2026-09-10 | phoc: cursor: Don't leak sequences | drag 序列生命周期；改 pointer 分支前先对齐 | 已含 |
| 4 | `1b8b8ad9` | 2026-12-03 | phosh: home: Revert "Reveal activity only when drag finished" | 抽屉拖拽「松手才显现」被上游回退 ⇒ 拖拽手感的**最新**上游意图（我们若改 handle 先读它） | **post-0.59.0，设备上没有** |
| 5 | `5080c85e` / `3e52c906` | 2026-11-19 | phosh: home: Reveal activity only when drag finished / Simplify dragged handling | 抽屉拖拽状态机本体（被 #4 部分回退） | 已在 0.59.0 内 |

来源：1–3 为本机 `git log --oneline -- src/*.c` 实得；4–5 因本地 phosh 树无历史，取 GitLab 只读
`GET /projects/16747/repository/commits?path=src/home.c`（HTTP 200，未写文件）。

## 4. 最小修复路径（按代价从小到大）

1. **Alt+Tab → 抽屉（零代码，先做）**：`gsettings set org.gnome.desktop.wm.keybindings switch-applications "['<Super>Tab']"` +
   `gsettings set org.gnome.shell.keybindings toggle-application-view "['<Super>a','<Alt>Tab']"`。
   落地形态 = `packaging/elden-userland` 的 gschema override（随件分发，不靠人手 gsettings）。若上游要「真 switch-applications」，
   那是 phoc `seat.c:1536` 加 MRU 栈 + phosh 加高亮层 ⇒ 上游缺能力，另立项。
2. **鼠标拖 bar（phosh 一处）**：`home.c:159` 的 handle 只是「可见带」；要 pointer 可用就得让**条形以外的可视区域**也能起拖
   （例如折叠态把 handle 抬到条带 + 一个 ≤24 px 的容错带，或对 `state==FOLDED` 直接用 `DRAG_MODE_FULL`），并给 `phosh:src/home.c:243`
   的点击 toggle 加「拖动过就不 toggle」闸（现在拖完松手会再 toggle 一次，是「拉了又弹回」的静态嫌疑）。
3. **Esc/back**：按 `TASKS/dim/D13.md` 结论走协议/工具包层，本机只保留 lisgd/uinput 的临时手段；不要往 phoc 塞 back。
4. **Alt+F4**：先做一次真机二分（seat capabilities → phoc-keyboard 日志 → shortcuts_inhibit），再决定是修 udev/驱动还是报上游。

## 5. 数字

- 定位到文件:行的条数 = **27** 个独立锚点（§1 表逐格核实；phoc 18 / phosh 9）。
- 上游参考 sha 条数 = **5**（§3）。
- 判为「本机可改」的条数 = **2**（Alt+Tab 零代码 1 条 + 鼠标拖 bar phosh 小改 1 条）；其余 = 上游缺能力（Esc back）、驱动/诊断面（Alt+F4）。
