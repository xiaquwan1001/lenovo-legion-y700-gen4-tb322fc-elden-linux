# CHANGES-needed — xdg-nav v1 落地后各栈需做什么（草案，2026-12-01）

> 范围：协议若被 wayland-protocols 接受（staging）后，四个栈的最小落地清单。
> 分「必须 = 不做则协议在该栈形同虚设」与「可选 = 增强项」。
> 现状证据：本地 phoc 树 `external/phoc-work/phoc/`（行号直读）；GTK/mutter 侧为公开文档级知识，行号**未证**（本地无 checkout，落地前需复核）。

## 1. phoc（合成器侧，gitlab.gnome.org/World/Phosh/phoc）

**必须**
- 实现 `xdg_nav_v1` global + `get_navigation`（仿 `wlr_pointer_gestures_v1` 服务端：参考本仓 wlroots-0.20.x `types/wlr_pointer_gestures_v1.c` 的对象生命周期写法）。
- 手势识别：边缘 swipe 用现有 `PhocGesture` 体系（`src/gesture.c` / `gesture-swipe.c:147` 速度向量、`src/cursor.c:686` `handle_gestures_for_event_at` 喂事件），只加"边缘起手"判定，**阈值进 phoc 配置不进协议**。
- `navigation_intent` 投递：begin/update/end/cancelled 映射到 PhocGesture 的状态机；抢占（shell 先吃）发 `cancelled`。
- 依赖落点：phoc **!829**（Draft: cursor: Add an edge swipe back gesture）已存在——其手势部分可复用，但**必须把"发什么"从实现私有改成 xdg-nav 事件**；其 issue 对应 **phoc #125**（"Have a back gesture to close dialogs"，open，2020-04）。

**可选**
- shell fallback 策略（back unavailable 时关窗/回 home）读 `set_availability` 决定——这是 agx 提议 xdg-nav 的原始动机，属于策略不是协议必需。
- 阈值/边缘宽度进 phoc 配置文件（gsettings）。

## 2. GTK4（gitlab.gnome.org/GNOME/gtk）

**必须**
- Wayland 后端加 `xdg_nav_v1` 绑定：创建 global 代理、对每个 toplevel 的 surface 调 `get_navigation`。
- 事件桥进 GdkEvent 体系：新增一个 navigation-intent 事件类型（类比现有 touchpad gesture 事件），保证 begin→end 周期把 `cancelled` 映射为 GTK 手势的 cancel 语义。
- 关键修复点：xdg-nav `begin` 一到，GTK 必须 **deny 自己的本地竞技场**（GtkGestureDrag/Swipe 不再抢），解决"合成器抢序列时页面仍滚动"（survey §二 L5 的核心冲突）。

**可选**
- 暴露 `set_availability` 的公共 API（信号或接口方法），让 widget 树声明 back 可用性。

## 3. libadwaita（gitlab.gnome.org/GNOME/libadwaita）

**必须**
- `AdwNavigationView` / `AdwNavigationViewPage` 接上 GTK4 传来的 navigation-intent 事件：`back` → `pop()`，`forward` → forward 栈（现状 nested AdwNavigationView back 手势已有 bug：libadwaita **#1060** "Back gesture fails in nested navigation views"）。
- 栈状态变化时调 `set_availability`：`can_pop` / forward 栈非空 → available。无此步合成器 fallback 永远猜错。

**可选**
- AdwSwipeable/peek 动画接 `begin..update..end` 周期（但协议无 update 几何，动画只能"有/无"两态起步——README 已声明此限制）。
- 与 libhandy HdyDeck 同等接线（仅存量用户需要）。

## 4. mutter / GNOME Shell（gitlab.gnome.org/GNOME/mutter）

**必须**
- MetaWayland surface 附属对象实现（仿 fractional-scale：`MetaWaylandSurface` 挂 xdg_navigation 资源），`get_navigation` 校验 xdg_surface 角色。
- 手势源：MetaGestureTracker / shell SwipeTracker（js/ui/swipeTracker.js）识别边缘 swipe 后向焦点 surface 投递 intent；mutter **#4761**（"Add a protocol to allow screen readers to use touch screen gestures"，open，2026-04）是相邻议题，落地时需交叉评审避免双轨。
- fallback 策略读 availability（不可用 → 关窗/workspace 动作）。

**可选**
- shell 系统手势（Overview、workspace 切换）与 app 内 back 手势的仲裁规则文档化（现状无跨进程约定）。
- 屏幕阅读器消费 navigation_intent（与 #4761 合流）。

## 优先级顺序建议

phoc（已有 !829 原型基建）→ GTK4 事件桥（无它客户端收不到）→ libadwaita 可用性上报 → mutter。
最小可演示闭环 = phoc + 一个 toy GTK client（`set_availability` 翻转 + 打印 intent），
**不需要**等 GTK4/libadwaita 完整接线——这正是首封邮件该承诺的原型。
