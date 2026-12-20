## #826 OSK 的编辑键走「vk 私有 keymap 顺序码」⇒ 吃 raw evdev 的客户端（droidloom/Android）整条事件被丢

- 事实（2026-12-03，T55 退格回归当场定因）：
  `08-0007-backspace-via-real-key` 让 stevia 的 `⌫` 发**真键事件**，但虚拟键盘（`zwp_virtual_keyboard_v1`）的 keycode 是
  **按符号顺序分配的私有码**：us 布局 120 符号 ⇒ `KEY_BACKSPACE` = **174**、`KEY_ENTER` = **171**。
  droidloom 把 raw code 原样当 Android evdev 送进 cell，而 Android 侧 `android_keycode()` 只覆盖 **1–126 / 139 / 158 / 159**
  ⇒ 174 无表项 ⇒ **整条 sample 被拒 + `state.reset()`**（`input_keys.rs:91` → `input.rs:321` → `input_ffi.rs:571-573`）。
  于是「文字能进（走 `commit_string`）、物理键 14 能删、OSK `⌫` 一个事件都没落地」。
- 判据（写死，零手指可复跑）：
  ```console
  $ device-ctl key 14                      # 真 evdev BACKSPACE
  $ ssh … 'ydotool key 174:1 174:0'        # = OSK ⌫ 实际发的码
  ```
  前者删字、后者两帧 `grim` md5 **完全相同** ⇒ 分层结论「不是链路断了，是编码客户端读不懂」。
- 修法（本项目已落地，`patches-userland/stevia-t55-20261203/`）：**编辑键保留自身 evdev 码**（`ESC/BACKSPACE/TAB/ENTER`
  加进 `is_valid_for_electron_apps()` 的保留表 + `extra_keysyms[]` 带自己的 keycode，不再走 `get_next_valid_keycode()`）
  ⇒ 吃 raw 码的客户端与吃 keymap 的 GTK 同时正确；`build_keymap()` 一行不改。
- 一般化：**只要一处消费 raw keycode、另一处消费 keymap，顺序分配码就会让两者分叉**。判据必须取「发出去的码」而不是「按下哪个键」；
  同类已入账 #821/#824/#825（判据自身前提未被证明）。
