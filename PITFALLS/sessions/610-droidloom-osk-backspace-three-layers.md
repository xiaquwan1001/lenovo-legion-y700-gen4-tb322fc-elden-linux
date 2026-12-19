# #774 droidloom 里 OSK 退格失效是三层独立缺陷叠加（数字键盘把退格当文本发 / 私有 keymap 被当 evdev / 键路由认宿主焦点）

- **日期**：2026-11-29（用户报「droidloom 跑的小红书可以输入数字但没法退格」）
- **现场**：XHS 号段框（`inputType=phone`）→ 宿主 `phosh-osk-stub` 出**数字键盘**（`PosKeypad`）；
  数字能进、按 `⌫` 无反应。Android 侧 `mInputShown=true`、EditText `focused=true`，无异常日志。
- **三层根因（各自独立，修任何一层都不够）**：
  1. **`pos-input-surface.c::on_keypad_symbol_pressed()`（OSK 0.46）**：IM 活跃时把按键符号当**字符串**发
     `pos_input_method_send_string(self->input_method, symbol, TRUE)`，而退格/回车的 symbol 是 `"KEY_BACKSPACE"`/`"KEY_ENTER"`
     ⇒ 正文里**打出字面量** `KEY_BACKSPACE`；号段框有 digits-only 过滤 ⇒ 静默吞掉。
     （主 OSK 布局的 `on_osk_key_symbol()` 有 `KEY_` 前缀分支，数字键盘这条漏了。）
  2. **`pos-vk-driver.c::pos_vk_driver_set_keymap_symbols()`** 从 `KEY_1` 起给布局符号**顺序分配私有 keycode**，
     而 `droidloom-wayland` 只转发 `event.raw_code`（evdev 码）当 Android keycode ⇒ 主布局的退格在 Android 侧变成别的键。
     判据：`wtype 8` 在设备上发的是 `wl_keyboard.key(…, 1, …)`（ESC），不是 `KEY_8`；对照 `zenity --entry` 收得到（走 keymap）。
  3. **`droidloom-wayland/src/main.rs`** 的 `press_key/repeat_key/release_key` 只按 `self.focused`（`wl_keyboard.enter` 赋值，
     `set_focus()` 全文仅两处调用）路由；**手指触摸不更新 phoc 的键盘焦点** ⇒ 键事件投给上一个任务、Android 丢弃。
     数字/文字之所以还能进，是因为走 `zwp_text_input_v3` 通道。
- **判据组合（本机可复跑）**：
  - `ydotool type "12345"` / `ydotool key 14:1 14:0`（uinput 物理键盘通道）⇒ 落字/删除正常（Android 侧映射对）；
  - `wtype 5` / `wtype -k BackSpace`（虚拟键盘通道，与 OSK 退格同一条）⇒ 对 droidloom 完全无效、对 `zenity --entry` 正常；
  - `WAYLAND_DEBUG=1` 抓包：droidloom **收到** `wl_keyboard.key`（`key=8` 就是 `ydotool type "7"`）但 Android 文字不变，
    同段时间**没有 `wl_keyboard.enter`** ⇒ 键被路由到别的任务。
  - 注入触摸点 OSK 键永远无效（`#761`/`#769`），键盘类结论只能真手指或 `WAYLAND_DEBUG`。
- **修法（已落两枚补丁 + 已装设备）**：
  - `patches/local/droidloom-local-20261128/0004-key-route-via-text-input-surface.patch`：
    新增 `App::key_target() = self.focused.or(self.text_input.entered)`，三个键盘回调改用它
    ⇒ 触摸打开的编辑器拿得到键（装后 `ydotool type "123"` 立刻落字，修前被丢弃）。
  - `patches-userland/zh-ime-rime-20261123/layout/0006-osk-stub-backspace-via-input-method.patch`：
    IM 活跃时 `KEY_BACKSPACE` 改走 `pos_input_method_delete_surrounding_text(1, 0, TRUE)`（keypad 与主布局两条路径），
    其它 `KEY_*` 仍走 vk ⇒ 绕开 ② 的私有 keycode。
  - **`delete_surrounding_text` 长度单位是字节**（`text-input-unstable-v3.xml:388`）⇒ 只可靠删单字节字符；
    CJK 逐字退格仍走 ②（未根治，需按 keymap 翻 keysym）。
- **上游已投（2026-11-29，§7 默认放行口径）**：droidloom #74（键路由，附 `WAYLAND_DEBUG` 取证 + `key_target()` 补丁）、#75（raw evdev 码 vs 私有 keymap，建议按 keysym 翻 Android keycode）。台账 `out/gh-20261129/SENT.md`。
- **★2026-11-29 更正（本条原写「stevia keypad 字面量 bug 上游 main 已修，故不另开」= 错）**：上游修的只是**另一条** handler（keypad 布局键 `on_keypad_key_symbol()` → `pos_input_surface_submit_symbol()`）；**数字键盘按钮这条 `on_keypad_symbol_pressed()` 在 v0.59.0 仍然未修**（`src/pos-keypad.c:109` 发 `KEY_BACKSPACE` → `pos_input_method_send_string()`）。⇒ 已按上游 0.59 实发 **issue #127 + MR !344**（`World/Phosh/stevia`，2026-11-29T05:54/05:55Z，v2 = 走共用提交路径而不是 `delete_surrounding_text(1,0)`，理由见 `#775`）。`patches-userland/stevia-keypad-backspace-20261129/SENT.md`。
- **验收现状**：①③ 的补丁已上机（droidloom `eee93d5b…`、osk-stub `52dcd4c3…`，备份均在 `/root/*-20261129*`）；
  **待一次真手指**点 `⌫`（注入到不了 OSK；见 `#761`）。回滚见 `archive/20261219-reports-old/droidloom-osk-backspace-20261129.md` §4。
- **取证件**：`archive/20261219-reports-old/droidloom-osk-backspace-20261129.md`。
