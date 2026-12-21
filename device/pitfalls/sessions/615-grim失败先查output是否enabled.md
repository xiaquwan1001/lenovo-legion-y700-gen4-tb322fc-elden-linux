# #783 `grim`/screencopy 失败先查 output 是否 enabled —— idle 关屏态下 screencopy 必然失败，且 `wlr-randr --off` 会让 phoc 退出

- **日期**：2026-11-29（T28 弹窗件验收，父代理误判 → 子代理更正 → 父代理独立复核）
- **误判经过**：打补丁的 phoc bundle 上机后 `grim` 连续 3 次 `failed to copy output DSI-1`；换回在役 wrapper 后立刻成功
  ⇒ 父代理判「0002 渲染补丁破坏 screencopy」并回滚。**这个因果是假的**：当时设备 DSI-1 处于 **idle 关屏态（`wlr-randr` 显示 `Enabled: no`）**，
  而换 wrapper 的同时把屏点亮了 ⇒ 两个变量一起变。
- **真判据（子代理实测 + 父代理复核）**：
  - `wlr-randr | grep -m1 Enabled` = `no` 时，**在役件（无任何补丁）的 grim 同样失败**；
  - `wlr-randr --output DSI-1 --on` 后：在役件 `grim` = 102 546 B；补丁 bundle `grim` = 102 917 / 147 596 B（连拍，间隔 >10 s）；
    父代理复核 = 147 407 / 143 457 B，`/proc/pid/exe` = 补丁 bundle，cell `Android is ready` ⇒ **补丁无缺陷**。
- **第二个更好笑的坑**：想主动复现关屏态时用 `wlr-randr --output DSI-1 --off`，**phoc 直接退出**（`failed to create display`），
  greetd 自动重启会话 —— 比 grim 失败严重得多。⇒ **禁止**用 `--off` 造关屏条件，只能等自然 idle 或跳过。
- **纪律**：任何「截图/录屏失败」先分三步查：① `wlr-randr` 的 `Enabled`；② `pgrep -c phoc` 与 `/proc/<pid>/exe`（哪份件在跑）；
  ③ 才怀疑补丁。换件与改屏态**一次只变一个变量**。

## 附（2026-11-29 22:0x，锁屏无法解锁的判据链，lane E 取证）

- **症状**：phosh 锁屏页（黑底时钟 + 底部「向上滑动以解锁」，**无密码框**）真手指上滑不解锁。
- **判据 1（先分清在哪一层）**：无密码配置下 `phosh-0.46.0/src/lockscreen.c:526-533` 的条件是
  `page == UNLOCK && !require_unlock` ⇒ `g_signal_emit(LOCKSCREEN_UNLOCK)`；**上滑是 HdyCarousel 的
  GTK 触摸事件**，**不经过** phoc 的 `gesture-edge-swipe`/`layer-shell-effects`（那是 home-bar/top-panel drag）
  ⇒ **不要因为「我们改过 phoc」就先怀疑 phoc 补丁**。
- **判据 2（非物理解锁三路，全部无效，别再试）**：`loginctl unlock-session <id>` →
  `Session does not support lock screen`；`org.gnome.ScreenSaver.SetActive(false)` → DBus 自认
  `GetActive=b false`（no-op）；`sm.puri.phosh` 服务名在该用户 bus 上不存在（见 #652）。
- **判据 3（触屏链路先静态排除）**：`/proc/bus/input/devices` 有 `NVTCapacitiveTouchScreen`
  （event4，ABS_MT + PROP=DIRECT）、驱动 `novatek-nvt36xxx-spi` 内建、灭屏再点亮会出
  `panel prepared → firmware boot-ready asserted`（固件重传）= 硬件/驱动侧正常。
- **判据 4（动态）**：`timeout 60 libinput debug-events --device /dev/input/event4 > /tmp/swipe.log`
  同时**真手指**上滑：有 `TOUCH_DOWN/MOTION` = raw 通（问题在手势/组件层）；0 行 = raw 丢失
  （查 `dmesg | grep novatek` + `/proc/interrupts` 差分）。
- **本例现场（未复现）**：90 s 采集 0 事件但用户动作未确认；会话在 22:05 自行回到可用态 ⇒
  **未定因**。发作时的最小恢复顺序：① 电源键灭屏→点亮（触发 nvt 固件重传）→ 再上滑；
  ② `systemctl restart greetd`（回滚级会话重置，非整机重启）。**不要在无 raw 证据时回滚 phoc bundle**。
