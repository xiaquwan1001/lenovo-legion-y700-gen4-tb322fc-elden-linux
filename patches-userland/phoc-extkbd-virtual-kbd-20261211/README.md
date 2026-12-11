# phoc：uinput 注入设备不算「物理键盘」（第七十七轮伴生补丁，2026-12-11）

> 补丁：`01-0001-input-device-ignore-uinput-keyboards.patch`
> 源树：`/home/xuqianhui/elden-cache/wt/phoc-pointer-drag-r77`（HEAD `28370f6`，仅 `src/cursor.c` 有 t125 的改动；
> 在役件 `out/phoc-pointer-drag-r77/phoc` = `acfd3d9e75d4f5b0…` 839 656 B 由同树较早状态产出）。
> 立项理由：`reports/ux-extkbd-candidate-bar-r77-20261211.md` §3。

## 为什么需要它

`zphoc_device_state_v1` 的 KEYBOARD 能力位来自 `phoc_seat_has_hw_keyboard()`（`src/seat.c:1885-1898`），
后者用 `phoc_input_device_get_is_keyboard()`（`src/input-device.c:297-345`）判「物理键盘」。
该函数对 libinput 设备要求 `KEY_A`+`KEY_ENTER`+`KEY_SPACE` 或 udev `ID_INPUT_KEYBOARD=1`，
而**本机 `ydotoold` 创建的 uinput 虚拟键盘广告了整张键表**（实测 `/sys/class/input/event7/device/capabilities/key`
= `ffffffff…`，udev `ID_INPUT_KEYBOARD=1`，`/sys/devices/virtual/input/input7`）⇒ 被算成物理键盘 ⇒
`has-hw-kb` 恒真 ⇒ 上游本来就有的「有硬件键盘就不展开 OSK」在这台机器上一直生效
（`PITFALLS #348`：`ydotoold virtual device` 在 `/proc/bus/input/devices` 里就是完整键盘 ⇒ 只要 ydotool 在用，OSK 永不展开）。

在这条修好之前，`../stevia-extkbd-candidate-bar-20261211/` 的新键会让 OSK **永远**只剩候选栏
（不是因为接了键盘，而是因为注入设备）。

## 改动

| 文件 | 改什么 |
|---|---|
| `src/input-device.c` | 新增 static `phoc_input_device_get_is_uinput()`（udev syspath 直接落在 `/sys/devices/virtual/input/` 下）+ 导出 `phoc_input_device_get_is_hw_keyboard()` = `!uinput && is_keyboard` |
| `src/input-device.h` | 声明 `phoc_input_device_get_is_hw_keyboard()` |
| `src/seat.c:1893` | `phoc_seat_has_hw_keyboard()` 改用 `..._get_is_hw_keyboard()` |

**刻意不动** `phoc_input_device_get_is_keyboard()` 与 `phoc_seat_has_keyboard()`（`src/seat.c:700-718`）：
后者决定 `wl_seat` 的 KEYBOARD 能力（含虚拟键盘），改它会把 `PITFALLS #343`（phoc 无键盘 ⇒ `wl_seat` 无 KEYBOARD
⇒ GTK `is-active` 恒假 ⇒ 相机 App 永远转圈）重新挖回来。本补丁只改「是否有物理键盘」这一个判据，
`wl_seat` 能力面与今天完全一致。

## 判据（为什么不会误伤真键盘）

- USB 键盘：syspath 形如 `/sys/devices/platform/…/usb1/1-1/1-1:1.0/0003:…/input/inputN` ⇒ 不以
  `/sys/devices/virtual/input/` 开头 ⇒ 仍算物理键盘。
- 蓝牙键盘：syspath 形如 `/sys/devices/virtual/misc/uhid/0005:…/input/inputN` ⇒ 前缀不匹配
  （注意前缀必须写全到 `virtual/input/`，只写 `/sys/devices/virtual` 会把蓝牙 HID 一起误杀）。
- 手机自带电源/音量键：本机 `event0/1/5`（pmic_pwrkey / pmic_resin / gpio-keys）key 位图各只有 1 个键，
  本来就不满足 `KEY_A` 判据（实测位图见报告 §3.1）。
- `zwp_virtual_keyboard`（OSK 自己、`wtype`）：非 libinput 设备，`input-device.c:315-318` 已排除。

## 验证状态（本轮）

```console
$ cd ~/elden-cache/wt/phoc-pointer-drag-r77   # 工作树 = t125 状态
$ git apply --check <本目录>/01-…             CHECK OK
$ git apply <本目录>/01-… && ninja -C /tmp/phoc059-r77-build src/phoc
[1/4] Compiling C object src/libphoc.so.p/input-device.c.o     ← 无新增告警（只有 sysroot 头文件的既有 -Wredundant-decls）
[2/4] Compiling C object src/libphoc.so.p/seat.c.o             ← 同上
FAILED: src/phoc   ← **链接失败与补丁无关**：sysroot 漂移
  ld.bfd: warning: libglycin-2.so.0, needed by …/libgdk_pixbuf-2.0.so, not found
  ld.bfd: …/libglib-2.0.so: undefined reference to `pcre2_get_error_message_8@PCRE2_10.47'
```

⇒ **编译通过、链接环境坏**（`out/sysroot-sid-arm64` 被别的 lane 更新过，与 t125 出件时不同）。
**出件 + 校验 + 上机不在本轮范围**（phoc 换件属 r77 合成器 lane，需要自己的回归）。上机前必须补齐：

1. 在能链通的 sysroot 上出件，记 sha/尺寸，`scripts/preinstall-soname-check.sh` 过一遍；
2. 上机后 `wayland-info` 之外还要看 `zphoc_device_state_v1` 的 capabilities 事件值（报告 §3.2 的验证配方）；
3. 回滚面 = 在役件 `acfd3d9e…`（divert `elden-phoc-059-override` + `apt-mark hold phoc` 已在位）。

---

## ⚠ 2026-12-11 上机事故与当前状态（必读，先看 `PITFALLS #904`）

- 第一版（`is_uinput()` 放在 `is_keyboard()` **之前**）上机后 **phoc SIGABRT**：
  `backend/libinput/keyboard.c:10: device_from_keyboard: Assertion 'kb->impl == &libinput_keyboard_impl' failed`
  ⇒ 会话被系统重启，随后 greetd 撞 `start-limit-hit`，桌面彻底起不来（已回滚 `acfd3d9e…` 恢复）。
- 机制（**推断，未取证**）：`self->keyboards` 里含 `zwp_virtual_keyboard`（OSK 自己的虚拟键盘），
  它们没有 libinput handle；旧版第一次调用就 `libinput_device_get_udev_device(NULL)` 走 udev API。
- 现在这枚补丁已改成 **先 `phoc_input_device_get_is_keyboard()` 再判 uinput**（非 libinput 直接 FALSE），
  让 udev API 不可达。
- **状态（2026-12-11 16:50 更新）：隔离验证已通过**，候选件 = `out/phoc-pointer-drag-r77/phoc-extkbd-v2`
  = `a9ea1617fbbedef58811…`（839 824 B，当前工作树重编）；上机仍未做。
  读数与配方 = `reports/phoc-extkbd-isolation-r77-20261211.md`（三件套：在役 `acfd3d9e` 不崩 / 旧件崩 / 候选件不崩）。
- ⚠ **`109518b4…` 是废件**：它是 16:00 建的**旧逻辑**（件 mtime 比修复提交 `e685087a47` 早 9 分钟，改完没重编），
  隔离面必崩。以后记「件 mtime + 件 sha + 源 mtime」三件，别只信 README 的“已重编”。#903 的兄弟坑。
- 上机门：隔离通过 ⇒ 备份 → 装 → `zphoc_device_state_v1` KEYBOARD 位判据（ydotool 在 ⇒ 0；插 USB 键盘 ⇒ 1）→ 回滚面 `acfd3d9e…`。
