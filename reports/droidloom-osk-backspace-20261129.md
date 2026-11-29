# droidloom 里 OSK 退格失效（XHS 号段框）——三层定因、两枚补丁（2026-11-29）

**症状（用户报）**：droidloom 容器里的《小红书》手机号输入框，**数字能进、退格没反应**。

**一句话结论**：**不是一层 bug，是三层各自独立**——
① 宿主 OSK（`phosh-osk-stub` 0.46）的**数字键盘（`PosKeypad`）把退格当文本发**：`commit_string("KEY_BACKSPACE")`，
   号段框有 digits-only 过滤 ⇒ 静默吞掉（源码可证，`src/pos-input-surface.c::on_keypad_symbol_pressed`）；
② 同一 OSK 的**字母/符号布局退格走虚拟键盘**，而 `pos_vk_driver_set_keymap_symbols()` 给每个符号**顺序分配私有 keycode**，
   `droidloom-wayland` 却**只转 raw keycode、不看 keymap** ⇒ Android 收到的是别的键（如 BACKSLASH），退格自然无效；
③ `droidloom-wayland` 的键盘事件按**宿主键盘焦点**（`wl_keyboard.enter`）路由，而**手指触摸不改变 phoc 的键盘焦点**
   ⇒ 键盘事件被投给上一个任务，Android 丢弃（数字/文字之所以还能进，是因为走 `zwp_text_input_v3` 通道）。

## 1. 判据（命令 + 原始输出）

设备 `elden`（TB322FC）、droidloom `0.1.0-52` + `patches/local/droidloom-local-20261128/000{1,2b}`、
OSK `phosh-osk-stub 0.46.0-1` + T49 补丁件、phoc 会话 `Scale 3.0`。

| 实验 | 命令 | 结果 |
|---|---|---|
| 物理键盘通道（uinput） | `ydotool type "12345"` | 框内 `123 45` ✅（`android_keycode()` 映射对：evdev 2–11 → 8–16） |
| 物理键盘退格 | `ydotool key 14:1 14:0` | `123 4` ✅（evdev 14 → KEYCODE_DEL 67） |
| 虚拟键盘通道（与 OSK 退格同一条） | `wtype 5` / `wtype -k BackSpace` | **完全无效**（宿主 GTK `zenity --entry` 对照：`1234` → 退格 → `123` ✅ ⇒ phoc 的 vk 通路本身正常） |
| 注入触摸点 OSK 键 | `uinput-touch tap` / `ydotool click` 点 keypad `1`、`⌫` | 无效（`PITFALLS #761/#769`，注入到不了 OSK 层表面） |

`WAYLAND_DEBUG=1`（systemd user drop-in `Environment=WAYLAND_DEBUG=1`）抓到的 key 事件：
`<- wl_keyboard@26.key, (350, 4537876, 8, 1)`（evdev 8 = `KEY_7`，就是 `ydotool type "7"`）——
即 **droidloom 确实收到键，但 Android 侧文字不变**；同段时间**没有任何 `wl_keyboard.enter`**（焦点停留在会话早先那个任务）。
`wtype` 发的则是 `key 1`（= ESC），因为 wtype 的 keymap 与 `pos_vk_driver` 一样是**私有压缩 keycode**，
这正是 ② 的机制在第三方客户端上的复现。

## 2. 源码级定因

- `phosh-osk-stub/src/pos-input-surface.c::on_keypad_symbol_pressed()`（0.46.0）：
  ```c
  if (pos_input_method_get_active (self->input_method)) {
    pos_input_surface_submit_current_preedit (self);
    pos_input_method_send_string (self->input_method, symbol, TRUE);   /* symbol = "KEY_BACKSPACE" */
  }
  ```
  ⇒ IM 活跃时退格/回车被当**字符串**提交，正文里就是 `KEY_BACKSPACE`。主 OSK 布局的同一个键走的是
  `on_osk_key_symbol()`（有 `KEY_` 前缀分支），数字键盘这条**漏了前缀判断**。
- 同一文件 `on_osk_key_symbol()`：`KEY_` 前缀走 `pos_vk_driver_key_down/up`；
  `pos-vk-driver.c::pos_vk_driver_set_keymap_symbols()` 从 `KEY_1` 起**顺序分配** keycode（只在本客户端的私有 keymap 里成立），
  而 `droidloom-wayland/src/main.rs` 只把 `event.raw_code`（evdev 码）原样当 Android keycode。
- `droidloom-wayland/src/main.rs::press_key/repeat_key/release_key` 用 `self.focused` 路由；
  `set_focus()` 只由 `wl_keyboard.enter/leave` 驱动（全文只有两处调用）⇒ 触摸换窗口不更新键盘路由。

## 3. 处置

| 层 | 补丁 | 落盘位置 | 状态 |
|---|---|---|---|
| ②③ 宿主侧的根因在客户端，但热修 | **`0004-key-route-via-text-input-surface.patch`**（droidloom）：新增 `App::key_target() = self.focused.or(self.text_input.entered)`，三个键盘回调改用它 | `patches/local/droidloom-local-20261128/` | **已装设备**（二进制 sha `eee93d5b…`，备份 `/root/droidloom-backup-20261129/droidloom-wayland.52patched-19105ad1`）；实测 `ydotool type "123"` 已能落字（修前同一状态被丢弃） |
| ①（顺带把 ②的退格绕开） | **`0006-osk-stub-backspace-via-input-method.patch`**（phosh-osk-stub）：IM 活跃时 `KEY_BACKSPACE` 改走 `pos_input_method_delete_surrounding_text(1, 0, TRUE)`（键盘与主布局两条路径都改）；其它 `KEY_*` 仍走 vk | `patches-userland/zh-ime-rime-20261123/layout/` | **已装设备**（sha `52dcd4c3…`，备份 `/root/osk-stub-backup-20261129-t49` = `75e2a199…`）；出厂自检 `ELDEN_OSK_HAPTIC`=3、`Rime`=29、max GLIBC 2.34 |

**注意 `delete_surrounding_text` 的长度单位 = 字节**（`text-input-unstable-v3.xml:388`），所以这条退格只可靠删除
**单字节字符**（数字/ASCII，正好是数字键盘用途）；CJK 逐字退格仍走 vk（`②` 未根治）。

## 4. 上机验收状态（诚实标注）

- 已自动验：补丁件在机（两处 sha）、会话重建后 `droidloomctl status = Android is ready`、`adb devices` 在线、
  keypad 布局出现、`ydotool type "123"` 落字（= ③ 修好的直接证据）。
- **待一次真手指**（注入触摸到不了 OSK 层表面，`PITFALLS #761/#769`）：在号段框按 `⌫` 1–2 次，数字应减少；
  对照组 = 同一会话里 `ydotool key 14:1 14:0` 仍应删除（物理键盘通道未回归）。
- 回滚：`install -m755 /root/osk-stub-backup-20261129-t49 /usr/bin/phosh-osk-stub` +
  `install -m755 /root/droidloom-backup-20261129/droidloom-wayland.52patched-19105ad1 /usr/bin/droidloom-wayland`，
  再 `systemctl restart greetd`（OSK 换件必须重开会话，`PITFALLS #756`）。

## 5. 上游动作（2026-11-29 已发，按 §7「默认一律允许 + 发完报备」）

| # | 面 | 链接 | 结论 |
|---|---|---|---|
| 1 | droidloom #74 | <https://github.com/denialwm/droidloom/issues/74> | **键路由**：`press_key/repeat_key/release_key` 只认 `wl_keyboard.enter`，触摸不移焦点 ⇒ 键投给旧任务；附 `WAYLAND_DEBUG` 取证 + `key_target()` 补丁全文 |
| 2 | droidloom #75 | <https://github.com/denialwm/droidloom/issues/75> | **raw code vs keymap**：虚拟键盘装私有 keymap（`pos_vk_driver_set_keymap_symbols` 顺序分配 keycode），droidloom 只转 `raw_code` ⇒ Android 收到别的键；建议按 keysym → Android keycode |

- **`phosh-osk-stub` 的 keypad 字面量 bug 已由上游自己修掉**（现仓名 = `World/Phosh/stevia`，`main` 的 `on_keypad_key_symbol()` →
  `pos_input_surface_submit_symbol()`），所以**不另开 issue**；Debian trixie 仍发 0.46 ⇒ 我方 0006 是**本地 backport 等价物 + 为 droidloom 绕开 #75** 的双重用途。
- 外发三件前提（AI 披露 / 每条论断可复现证据 / 逐条回应）在两份正文里都写了首行披露与命令。报备台账 = `out/gh-20261129/SENT.md`。

## 6. 证据文件

- 构建树：`/tmp/osk-t49/src`（OSK，已含 0001–0006）、`/tmp/dl52build`（droidloom 52 + 0001/0002b/0004）。
- 判据日志：本轮的 `WAYLAND_DEBUG` 抓包见正文引用行（会话内 `journalctl --user -u droidloom.service`）。
