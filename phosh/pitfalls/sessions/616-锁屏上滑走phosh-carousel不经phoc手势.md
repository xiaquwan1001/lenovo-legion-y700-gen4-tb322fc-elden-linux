# #784 phosh 锁屏「向上滑动以解锁」走 GTK HdyCarousel 翻页，**不经过** phoc 的 gesture/drag 路径 —— 别把解锁不了归因到合成器补丁

- **日期**：2026-11-29（T28 popup 件在役期间，锁屏后用户无法上滑解锁；lane 定因）
- **症状**：在役 phoc = 自编 bundle（v0.59 + IME popup 0001/0002），greetd 会话 idle 后进锁屏，
  屏上显示黑底时钟 + 底部「向上滑动以解锁」，**无密码框**；用户现场反馈只能开关屏、无法滑动解锁。
- **判据链（先分清层，再怀疑补丁）**：
  1. **无密码配置**下 `phosh` 锁屏解锁条件 = `lockscreen.c` 中 `page == UNLOCK && !require_unlock` ⇒
     `g_signal_emit(LOCKSCREEN_UNLOCK)`（phosh 0.46 源码 `src/lockscreen.c:526-533`）——
     **翻到 UNLOCK 页即自动解锁**，不需要任何认证输入。
  2. 翻页手势 = phosh 自己的 **HdyCarousel（GTK4 触摸事件）**，`carousel_page_changed_cb`；
     phoc 侧 `gesture-edge-swipe.c` / `layer-shell-effects.c`（含 `DRAG_ACCEPT_THRESHOLD_DISTANCE 16`）
     只服务 home-bar / top-panel 的 drag 层 → **锁屏上滑根本不走这条路径**。
  3. 所以「上滑不解锁」**不能**作为「phoc 补丁/手势回归」的证据；也不要拿 `uinput-touch` / `ydotool`
     注入滑动的失败当证据（#760：注入能点不能滑，手势验收只能真手指）。
- **本栈现有解锁通道（实测）**：
  - `loginctl unlock-session <id>` → `Failed to issue method call: Session does not support lock screen`（rc=1）；
  - `org.gnome.ScreenSaver GetActive` = `false`（DBus 层自认未激活，`SetActive` 无意义）；
  - `sm.puri.phosh` 服务名在该用户 bus 上不存在（`busctl --user list` 现查为准，别猜服务名）。
  ⇒ 远程**没有**可用解锁 API；只能真手指上滑，或 `systemctl restart greetd`（回滚级会话重置，21:24 实测有效但会连同应用一起重置）。
- **取证口径（锁屏再现时一次性 60 s）**：持锁跑
  `ssh elden-root 'timeout 60 libinput debug-events --device /dev/input/event4 > /tmp/swipe.log 2>&1'`
  同时让用户真手指上滑 2 次；有 `TOUCH_DOWN/MOTION` = raw 通（问题在 GTK 手势/组件层），
  0 行 = raw 丢失 → 查 `dmesg | grep -i novatek` + `/proc/interrupts` 差分（本栈触屏 = `NVTCapacitiveTouchScreen`、
  驱动内建 `novatek-nvt36xxx-spi`，灭屏再点亮会出现 `firmware boot-ready asserted` 行，可作驱动活着的阳性信号）。
- **避免误判的附加事实**：本栈锁定屏出现是**正常 idle 行为**（`idle-delay=300`、`lock-enabled=true`），
  不是会话崩溃；`pgrep -c phoc`=1 + `grim` 能出图（>60 KB）即合成器与屏都在。
