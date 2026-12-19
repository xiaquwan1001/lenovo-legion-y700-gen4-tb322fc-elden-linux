# xdg-nav v1 — RFC 草案配套文本（未投递，2026-12-01）

> 随 `xdg-nav-v1.xml`。目标读者：wayland-protocols 维护者 / wayland-devel。
> 本文仅备料；投递须走 `TASKS/dim/D10.md` 与技能 `upstream-pr-etiquette` 的口径（先问后写、长度硬线、AI 披露）。

## Motivation（≤600 词英文底稿）

On touchscreen-first Linux desktops, swiping in from the screen edge is the
conventional way to go back. Only the compositor sees that touch sequence, so
only the compositor can claim it — but "back" is not a concept any Wayland
protocol exposes. The shell is therefore left with one action that is wrong
for most clients: closing the view. Browsers, e-book readers and any app with
nested navigation (toolkit-side NavigationView/Deck) lose their history, or
the compositor must guess and refuses the gesture for clients that could have
answered it.

What exists today does not fill the gap:

- `wp_pointer_gesture_swipe/pinch/hold` are touchpad-only and carry no
  navigation semantics.
- XF86Back/XF86Forward are keysyms: routing them is a keyboard-focus decision,
  nothing distinguishes a real keypress from a synthesized gesture, and they
  cannot express "this gesture was cancelled half-way" or "back is currently
  unavailable".
- Client-side helpers (libhandy/libadwaita swipeable views) cannot claim the
  touch sequence, so the page also scrolls while the shell gesture is
  in progress.

Android solved the same problem with `OnBackInvokedCallback`: the app reports
whether back is available, the system delivers the intent and chooses the
fallback. The information needed to make edge swipes safe — which client wants
navigation intents, and whether the action is meaningful right now — crosses
the compositor/client boundary, so it must live in the protocol.

`xdg_nav_v1` is deliberately minimal: it carries *intent only*. The gesture
itself (edge geometry, velocity, thresholds) stays compositor policy, as
agreed in wayland-protocols#343. The client reports per-surface availability
via `set_availability`; the compositor delivers `navigation_intent`
(kind back|forward, phase begin/update/end/cancelled) following the
begin/update/end event cycle of the pointer-gestures protocols. No
progress geometry is attached: clients that need progress-dependent visuals
cannot rely on this protocol, and that is intentional.

## 与 `wp_pointer_gesture_*` 三阶段的对照

| 面 | `wp_pointer_gesture_swipe_v1` | `xdg_nav_v1` | 理由 |
|---|---|---|---|
| 事件周期 | `begin / update / end`（+ `cancel`） | `navigation_intent(phase: begin/update/end/cancelled)` | 同形照抄，客户端与合成器已有心智模型 |
| 语义 | 原始手势（指头数、dx/dy） | 语义意图（back/forward），**无几何** | 手势→意图的判定属合成器策略（agx note_3818251） |
| 取消 | `cancel`（抢占时发） | `cancelled` phase；`end` 才算 commit | 允许客户端在 begin→end 之间做 peek 动画 |
| 阈值/几何 | 不进协议（合成器定） | **明确不进协议**（无 distance/velocity/edge 参数） | 与 agx 裁决及 phoc layer-shell-effects 先例一致 |
| 对象形状 | per-seat（pointer-gestures manager） | per-surface（`get_navigation(xdg_surface)`，fractional-scale 同形） | 触摸接收者天然是 surface；popup/IME 可能先吃 |

差异点必须在评审时主动讲清：我们**不**是 "touchscreen 版 pointer-gestures"——
我们砍掉所有几何，只留意图，因为几何判定没有跨合成器共识（KWin 只暴露百分比激活因子，
phoc 有速度向量，mutter 用 SwipeTracker），而意图是唯一有跨栈共识的量。

## 为什么不是 keysym / 不是 xdg-shell 内嵌扩展

1. **keysym（XF86Back 注入）**：否决，四条判据见 `archive/20261219-reports-old/gesture-protocol-references-20261201.md` §2——
   把意图降级成按键（丢 cancelled/availability）、按键盘焦点分发（收件人错）、
   职责倒挂（client 反过来猜这键是不是导航）、多客户端即崩。且 fd.o #343 note_3818255 中
   agx 明确 "1. is out of question"。
2. **xdg-shell 内嵌（往 xdg_toplevel 加事件）**：#343 note_3818229/3818950 已与 agx 收敛
   "Not tied to xdg-shell"。理由：xdg-shell 是稳定协议，加事件要 major 版本；
   导航意图是可选横切关注点，放 staging 独立协议可按惯例单独立项、单独稳定化
   （`xdg-dialog`/`xdg-toplevel-tag` 同为先例）。
3. **全局 trigger 模型（!526 / !216）**：装不下 back 的**目标**（某个 toplevel 的栈）与
   **状态**（能不能退）；判定判据见 gesture-protocol-references §5。若 !526 最终锚定到
   surface 并带可用性状态，可再讨论合并——投递文本要留这句口子。

## 与 xdg-shell #148（禁旋转）的关系

#148（"Allow a xdg_surface to never be rotated"）是**另一条** per-toplevel
能力/意图上报线：客户端向合成器声明"我不能旋转"。它与 xdg-nav 同属
"客户端把 UI 状态/能力上报给合成器"家族，但边界清晰：

- #148 = **能力声明**（我的视图不支持某形态），作用在合成器做旋转决策之前；
- xdg-nav = **意图投递 + 可用性**（合成器把已识别的意图交给客户端）。

两者不互相替代，但 xdg-nav 的 `set_availability` 形状（枚举状态位、per-surface）
可作为 #148 若被重开的形状参考。README 只需一句话交叉引用，**不**在 xdg-nav 里
捎带任何旋转语义（避免 scope creep，这是 `phosh!2013` 被关的直接教训）。

## 下一步投递包（建议，不执行）

- **渠道**：先在 fd.o wayland-protocols **issue #343 内增量发言**（贴 XML 链接 + 一段短说明），
  同步在 wayland-devel 回原线程（In-Reply-To = Guido 邮件 MID）。**不开新 MR**：
  agx 在 note_3818950 之后尚未 ack XML，本仓 12:29Z 已承诺 "I'll write the XML after your ack"
  —— ack 之前只发讨论帖不发正式 XML 投递。
- **首封邮件三件**：① XML 全文（wayland-devel 惯例 inline，非附件）；② 动机一段
  （本文 Motivation 压到 ≤600 词，引 #343 note 编号）；③ **可运行原型承诺**：
  phoc 侧基于 !829（Draft: edge swipe back gesture）改发 xdg-nav 事件 + GTK/libadwaita
  侧 `AdwNavigationView` 消费原型——这是 agx 一贯要求的 evidence（参照 phosh!2013 关闭原话
  "put a human in the loop"；以及 stevia !344 对缺最小复现的批评）。
- **不发的条件**（任一成立即不发，回 #343 里说明等待）：
  1. agx 未 ack XML 形状（我方已书面承诺 ack 后写 XML；#343 notes 末条仍是我方 12-01T01:44Z，无新回复）；
  2. #343 或 wayland-devel 出现同题竞争提案/已有 MR——投前查重须重跑（本轮查重快照见
     `archive/20261219-reports-old/t85-xdg-nav-rfc-20261201.md`，截至 2026-12-01 无同题 MR）；
  3. XML 形状需改（如 per-toplevel vs per-surface 被 agx 重新质疑——note 3819264 曾问过）；
  4. 无法给出可运行原型承诺（纯 RFC 文本+无原型 = 大概率吃 "需要 evidence" 式回复）。

## CHANGES-needed 见 `CHANGES-needed.md`
