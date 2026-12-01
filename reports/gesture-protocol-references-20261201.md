# 手势/导航意图协议：外部参考与「keysym 方案」否决记录（2026-12-01）

> 来源 = 用户 2026-12-01 提供的联网调研要点 + 对 keysym 路线的四点分析；本文件做归档与判据化，
> 供 `TASKS/next/T35.md`（phoc #125）、`T37`（上游线程跟进）、`D13`（侧滑返回）与
> `patches/upstream/wayland-navigation-intent-20261129/` 的后续投递引用。
> **本文件不含上游意见**，凡「上游怎么说」一律另注出处。

## 1. 可直接借鉴的先例（按可借鉴度排序）

| # | 参考 | 它定了什么 | 对我们的用法 |
|---|---|---|---|
| 1 | **`wp_pointer_gesture_swipe_v1` / `pinch_v1`**（wayland-protocols，已成熟） | **只上报语义，不上报阈值**：手势以 `begin / update / end` **三阶段周期**交给客户端；「滑多快算滑动」由合成器定 | **直接照抄形状**：我们只在协议里传 intent + 三阶段，不写死边缘宽度/速度阈值；阈值由合成器调，客户端拿同一组读数就能自己抢先判定 |
| 2 | **phoc `phoc_layer_surface_effects_unstable_v1`**（Phosh 自家合成器扩展，非上游标准；MR `!344`、issue `#265`） | 让特定 layer surface 声明「可拖拽」，从而滑动开面板 / 划走通知 | **这是「标准协议缺位时移动端合成器自己先跑起来」的现成先例**，也是我们主张「合成器侧必须有这个能力」的实证：phoc 已经这么做了一件，缺的只是把「返回意图」也搬上协议 |
| 3 | **river** 的移动化讨论（用窗口管理协议拼移动界面，而非自写整合成器） | 把**触摸手势**与**屏上键盘**列为移动端两个必须由协议/接口层解决的能力 | 佐证「compositor 与 shell 可分离」；也是审稿时回答「为什么不是 shell 自己的事」的第二条论据 |
| 4 | **at-spi2-core / Orca** 的触摸手势议题 | 无障碍栈也要消费触摸手势 | 补一条**非移动端专属**的正当性：语义化手势对屏幕阅读器同样需要（否则读屏只能靠模拟按键） |

## 2. 「keysym 方案」（合成器把边缘手势发成 `XF86Back`/`XF86Forward`）—— 评估结论 = 否决

**结论**：作为**对照方案**记录，不进我们的提案，也不作为过渡实现。

| # | 问题 | 判据 |
|---|---|---|
| 1 | **把意图降级成按键** | `XF86Back` 只是「一个键被按下」；导航意图携带的信息远多于按键：手势是**滑到一半取消**还是**滑到底确认**、当前 app **能不能返回** —— 按键一个都表达不了。接收方只能猜「真返回 vs 误触」，中间信息全丢 |
| 2 | **把「谁该收到」搅糊** | Wayland 键盘事件按**焦点**分发。但返回意图未必只属于焦点客户端：可能该由合成器处理（栈底 ⇒ 关 app），也可能该由某个容器窗口处理。用键发 ⇒ 默认收件人变成「当前焦点客户端」，合成器想插手只能截胡；多客户端同时映射该键时没人说得清谁收到 |
| 3 | **把 compositor / client 职责混回去** | 我们与 `agx` 已收敛的口径 = **手势归合成器、协议只传意图、client 上报可用性**。keysym 等于反过来：合成器认完手势塞一个「键」给 client，client 还得自己判断这键是不是导航、该不该响应 ⇒ 不是协议，是把问题推给接收方 |
| 4 | **「能用」是假象** | 单 app / 单环境下能跑；一旦多客户端、多环境、有取消态、有可用性判断立刻崩。最危险的是「demo 能跑」让人以为不必做标准协议 |

**唯一价值**：它是**反例基准** —— 后续任何「要不要干脆发按键」的讨论，直接引本节。

## 3. 另两条已被排除的路线（归档用）

- **Toolkit 自处理**（GTK/Qt 自己认手势）：现有 libhandy/GTK 助手**无法「认领」触摸序列** ⇒ 手势过程中页面仍在滚动，体验不成立。这也是 `agx` 说「需要 toolkit 维护者支持」时我们该拿出的具体阻塞点（见 `out/mail-20261201/fdo-343-note-2.md`）。
- **纯本地私有协议**（phoc 自己加一条）：能让本机跑起来，但正是 phoc `layer_surface_effects_v1` 走到今天的状态 —— 上游无法复用；只作**过渡实现**，不作目标。

## 4. 形状结论（给协议草案用）

1. **状态 / 可用性** = **per-toplevel**（「这个视图栈还能不能往回」是窗口级状态，不是某个 surface 的属性）。
2. **事件投递** = **per-surface**（`wl_surface` 对象，与 `wp_fractional_scale_v1` 同形），因为触摸的接收者天然是 surface（popup / IME / 子 surface 可能先吃）。
3. **阶段** = `begin / update / end (+ cancelled)`，阈值留在合成器（照 `wp_pointer_gesture_swipe_v1`）。
4. **不做**：不塞 xdg-shell、不发 keysym、不要求 toolkit 先改。

> 第 1/2 条正是 `agx` 2026-11-30T14:08:04Z 在
> <https://gitlab.freedesktop.org/wayland/wayland-protocols/-/work_items/343#note_3819264> 提出的疑问
> （「I'm not certain "back" is a per surface (not a per toplevel state)」）⇒ 已在回复草稿里按本节回答。

## 5. 2026-12-01 新增外部参考：`!526` / `!216`（「全局输入触发器/动作绑定」家族）

> 触发 = fd.o `#343` 里 `RAOF`（Christopher James Halse Rogers）2026-12-01T01:08:44Z 的 note `3821031`：
> 「This is similar to what !526 is intended to be extended into … It's not clear to me why this even needs to be
> tied to toplevel rather than delivered to whichever client has focus (and has bound the action)?」
> 我方回帖 = note `3821089`（2026-12-01T01:44:09Z，2 457 字符 / 14 行；`out/mail-20261201/SENT.md` §7）。

| 件 | 它是什么 | 状态（现查） | 与本议题的边界 |
|---|---|---|---|
| **`!526`**「Add extensions that let a client react to global input triggers」 | `ext_input_trigger_registration_v1`（**特权**侧注册 action↔trigger，可由 portal/gatekeeper 代管策略）+ `ext_input_trigger_action_v1`（**任意**客户端凭 token 订阅、事件附 `xdg_activation_v1` token 以便自己取焦点）；description 明写 trigger 不限键盘「extends to pointer, touch and future gesture」 | open（2026-07-29 起，2 条人类讨论） | **全局 action-name 模型**：动作由订阅方选定、与「哪个窗口」无关 ⇒ 装得下 media key / push-to-talk / Alt-Tab 切窗；**装不下** back 的**目标**（某个 toplevel 的导航栈）与**状态**（能不能退） |
| **`!216`**「[RFC] Add action binder protocol」 | 客户端自己把 action 绑到 trigger（走 wl 而非 DBus；作者自陈新手、求反馈） | **Draft**；同族 `!56` 已 closed | 同上属「绑定层」；它解决「谁按了什么」，不解决「这个窗口现在能不能退」 |
| 已合入的相关件 | `ext_foreign_toplevel_list` / `xdg_activation` / `wp_fractional_scale_v1` | — | 我方提案只复用形状：**per-toplevel 状态对象 + per-surface 事件投递**（fractional-scale 形状）、**begin/update/end**（pointer-gesture 形状） |

**判据（写进后续回帖，判断「该不该搬到 !526」）**：若 !526 的手势 trigger 语义是「**事件投递给订阅方，与手指下方的 surface 无关**」，
则与本议题的锚定要求冲突（订阅方会拿到别的窗口上的手势）⇒ 两件必须分开或补锚定参数；
若 !526 最终改成「锚定到拥有触摸的 surface + 带可用性状态」，则本议题可降级成它的一个 action 名，届时再合并讨论。
