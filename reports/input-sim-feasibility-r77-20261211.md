# 把人工验收转成机械可判：输入源自造 + 取证面的成体系可行性（r77，2026-12-11）

> 一句话：可行，且三种输入源里**两种的现成件已经在机上跑**（uinput 触摸 = `/usr/local/bin/uinput-touch`；
> Wayland 原生键盘 = `wtype`），第三种「看起来像物理设备」的键盘本机唯一可行路是 **uhid**（`CONFIG_UHID=y` 在机）。
> 「看屏」这条路另外找到两个**比 `grim` 强的取证面**：phoc 自带**触摸点渲染**（D-Bus 开关）与
> **ext-image-copy-capture 的 software-cursor 锁** ⇒ `grim` 拍不到光标、落点未标定这两条已知限制**都有机判替代**。
>
> 纪律：**本轮设备侧零写**（14 条只读读数全部经 `scripts/device-lock.sh`；未装包、未 scp 上设备执行、未重启任何服务、
> 未注入任何输入事件）。未跑的实验标 **未跑**，只给命令级步骤与预期读数。

## 0 结论速览

| # | 结论 | 依据 |
|---|---|---|
| 1 | **触摸模拟已成熟，不用重造**：`uinput-touch`（`INPUT_PROP_DIRECT` + `ABS_MT_*`）被判为真触摸并走正常 touch 路径（历史实测 `libinput debug-events` 出 `TOUCH_DOWN/MOTION/UP`），在役二进制 = 源树同 sha。真障碍只有**坐标标定**（#895 镜像、`device-ctl` 的 `t==270` 支与实测公式互斥），本轮找到**不用人眼**的标定法 | §1 |
| 2 | **「假物理键盘」本机只有 uhid 一条路**：`uinput` 键盘的 syspath 落在 `/sys/devices/virtual/input/` 下，phoc 的 `ID_INPUT_KEYBOARD` 判据认它（= lane C 的 bug），但**恰好不能**用来验「修好之后」的语义；`uhid` 是 `/sys/devices/virtual/misc/uhid/…` ⇒ 天然满足补丁的 syspath 规则。USB gadget HID **不可用**（`F_HID`/`G_HID` 未编，且 UDC 被承载 ssh 的 `g1` 占着） | §2 |
| 3 | **可机判率**：H37/H38/H40/H41 这类「3 分钟人工验收」约 **70% 的动作面**能机判（触摸/指针/键鼠插拔事件/OSK 显隐/docked 的 gsettings 指纹/电源键 DPMS）；**不可机判** = 真硬件通路（触屏控制器 evtest、倾角、USB-C 真插拔）+ 主观项（音色、好不好看） | §4 |

## 1 触屏模拟（Q1）

**1.1 平台事实（本轮只读读数，可复跑）**

```
uname -r → 7.4.0-rc6-debug-vk189-suspend-g06781135fc2d
/proc/config.gz: CONFIG_INPUT_UINPUT=m（lsmod uinput 20480 2，已被 ydotoold 拉起）、CONFIG_UHID=y、
                 # F_HID / G_HID / RAW_GADGET 均未编
/dev/uinput crw-rw----+ root input（ACL: xuqianhui1001 rw） / /dev/uhid crw------- root:root
/proc/bus/input/devices → 9 条（★回滚判据）
event4 NVTCapacitiveTouchScreen: DEVPATH=/devices/platform/soc@0/…/input/input4, ID_INPUT_TOUCHSCREEN=1,
       /sys/class/input/input4/properties = 2（= INPUT_PROP_DIRECT）
event7 ydotoold: DEVPATH=/devices/virtual/input/input7, ID_INPUT_KEYBOARD=1, capabilities/key = ffffffffff…
/usr/local/bin/uinput-touch → usage 含 long-press/hold-swipe/hold-arc；sha256 f1f874e8… = out/tools/uinput-touch
```

**1.2 phoc 会不会把它当真触摸？会。** libinput 认屏条件 = `INPUT_PROP_DIRECT` + `ABS_MT_POSITION_X/Y`，
`tools/uinput-touch.c:47-62` 正是这套（`UI_SET_PROPBIT(INPUT_PROP_DIRECT)`、`ABS_MT_SLOT/TRACKING_ID/POSITION_X/Y`
+ `ABS_X/Y` max 65535），`:64-70` 再 `usleep(400000)` 等 libinput 认设备。
**直接证据**（非推断）：`PITFALLS #893` 用同一手段在 `libinput debug-events` 拿到 `TOUCH_DOWN/MOTION/UP`；
`PITFALLS #715`（2026-11-24 实测）记录「自建虚拟触摸屏 ⇒ phosh 认作触摸输入」，能点 URL 栏/导航。
**不需要手写 udev 规则**：`ID_INPUT_TOUCHSCREEN` 由 udev `input_id` 从 `INPUT_PROP_DIRECT`+`ABS_MT` 派生
（本机真屏 `input4` 的 `properties=2` 即同一来源）。
**属性清单**（少一条就退化）：`INPUT_PROP_DIRECT`；`ABS_MT_SLOT`(0..9)、`ABS_MT_TRACKING_ID`(−1..65535)、
`ABS_MT_POSITION_X/Y`(0..65535)；`BTN_TOUCH`；建议兼给 `ABS_X/Y`；`UI_DEV_SETUP` 名字带固定前缀（回滚/断言按名字找）。

**1.3 与 ydotoold 的 uinput 键盘冲突（实测口径）**
- 冲突真实且就是 lane C 根因：`ydotoold virtual device` 广告整张键表（上面的 `ffffffff…`）+ `ID_INPUT_KEYBOARD=1`
  ⇒ `phoc_input_device_get_is_keyboard()` 判真（`src/input-device.c:297-345`）⇒ `phoc_seat_has_hw_keyboard()`
  恒真（`src/seat.c:1885-1898`）⇒ KEYBOARD 位恒 1（`src/device-state.c:419-420`）。**ydotoold 在跑 ⇒ 任何「无外接键盘」验收都被污染。**
- 现态：`ydotoold` 是**手工起的、无 systemd 单元**（`systemctl is-active` → inactive，但 `ps -eo comm|grep -cx ydotoold` = 2）
  ⇒ 停/起可逆、不进 SystemD 状态（§5 E3）。
- **推荐前置配方**：触摸 `uinput-touch`（不造键盘）+ 文字 `wtype`（`zwp_virtual_keyboard_manager_v1`，**非 libinput**，
  `src/input-device.c:315-318` 已排除）+ 指针 `wlrctl pointer`（`zwlr_virtual_pointer_manager_v1` v2 在机）⇒ **全程不用 ydotoold**。
- 另一处绕不开的静态冲突：`mobi.phosh.osk ignore-hw-keyboards` 现为 **true** ⇒ 若 lane C 的 stevia 补丁上机而 phoc 的
  uinput 排除补丁没上，OSK 会被永久压成候选栏（`TASKS/next/T126.md` §0 已记）。

**1.4 落点标定：无人工的新做法（关键发现）** phoc 会把触摸点画在屏上，且可由 D-Bus 开关：
`src/render.c:497,743` `render_touch_points()`（仅在 `PHOC_SERVER_DEBUG_FLAG_TOUCH_POINTS` 打开时画）；
`src/touch-point.c:150-…` 画法 = HSV 彩虹外框（色相 = `touch_id*100+240`）+ 透明白芯 + 8×2 十字；
`mobi.phosh.Phoc.DebugControl` 的属性 `TouchPoints`(b, rw) —— 本机 introspect 实读（§3.2）。
⇒ **E5**：`long-press X Y 4000` 保持按下 4 s，期间连拍 `grim`，取那团彩色像素的 bbox 中心 = 一手落点读数。
这条同时解决三件事：① #895 镜像/方向；② `device-ctl:397`（`t==270`：`px=ly·s, py=mh−lx·s`）与 #895 实测公式
（`nat_x=NAT_W−ly·s`、`nat_y=lx·s`，即 `device-ctl:396` 的 `t==90` 支）**互斥**（r77 报告 §8.4 已记未解）；
③ #893「触摸没到 phoc」—— 点被画出来 = 合成器**确实收到**（比 `libinput debug-events` 强一级）。
现役件支持长按（源 `tools/uinput-touch.c:186-190`）；`hold-swipe X Y X Y 6000 100` 是等价写法（先 attach 再停 2 s）。

## 2 外接键盘 / 鼠标 / dock 模拟（Q2）

**2.1 KEYBOARD 位怎么变真（源级判据链）** `zphoc_device_state_v1` v2（本机实读 version: 2）`capability.keyboard=4`；
phoc 侧当且仅当 `phoc_seat_has_hw_keyboard()` ⇒ 遍历 `self->keyboards` 求 `get_is_hw_keyboard()` ⇒
在役件等价于 `is_keyboard()`（`KEY_A`+`KEY_ENTER`+`KEY_SPACE` 或 udev `ID_INPUT_KEYBOARD`）。

| 造法 | syspath | 在役 phoc | 打补丁后 | 本机可行性 |
|---|---|---|---|---|
| `uinput` 全键表（= ydotoold 现在） | `/sys/devices/virtual/input/inputN` | **算物理键盘**（实测 `ID_INPUT_KEYBOARD=1`） | 不算（前缀命中） | ✅ 现成，**已污染现态** |
| `uhid` HID 键盘 | `/sys/devices/virtual/misc/uhid/0005:…/input/inputN` | 算 | **算**（前缀不匹配） | ✅ `CONFIG_UHID=y`；缺客户端（§2.4） |
| 蓝牙 HID | 同上 | 算 | 算 | ⚠ 需第二台设备当 HID host，重 |
| USB gadget HID | `/sys/devices/platform/…/usb…/input/inputN` | 算 | 算 | ❌ `F_HID`/`G_HID` 未编 + UDC(`a600000.usb`) 被 `g1` 占 |
| 真 USB/蓝牙键盘 | platform / uhid | 算 | 算 | 需人插（H34/H41 的人工项就是它） |

**2.2 假鼠标** 优先 (b)：(a) `uinput` REL_X/REL_Y + `BTN_LEFT`（同类污染，只在必须"libinput 层鼠标"时用）；
(b) **`zwlr_virtual_pointer_manager_v1` v2（在机）+ `wlrctl pointer move/click`**（`wlrctl` 已装）——wlroots 直接投进
`wlr_cursor`，**不产 evdev 设备**，因此不动 `/proc/bus/input/devices`、不触发任何"物理设备"判定；代价 = `libinput debug-events` 看不到。

**2.3 假 dock** dock 在本机**不是硬件概念**，不需要造假硬件：`can_dock` 来自 chassis mimicry
（`docked-manager.c:125-138`，`mimicry=DESKTOP` ⇒ 构造时**自动** `set_enabled(TRUE)`，H41 那条的来历）；
上游对 USB-C dock 检测只有 `src/mode-manager.h:54` 的 TODO，**没有实现** ⇒ 无硬件通路可测。
可机读指纹（`set_enabled()` 四处写入，`docked-manager.c:299-311`）：`org.gnome.desktop.a11y.applications
screen-keyboard-enabled`（现 true）、`org.gnome.desktop.wm.preferences button-layout`（现 `'appmenu:close'`）、
`sm.puri.phoc auto-maximize`。机写**只有 UI 一个口**（快速设置按钮 → `quick-settings.c:197-201`），无 D-Bus/CLI
⇒ 机判可行，机控需一次标定后的点击（半保真替代 = 直接写 gsettings，绕过了 `docked-manager` 代码路径，**必须标注**）。

**2.4 uhid 客户端（唯一缺口）** `hid-tools`/`uhid-example`/`hid-recorder` 机上都没有
（`python3 -c "import hidtools"` → ModuleNotFoundError）。两条路都不改内核：① 自写 ~120–150 行 C
（`open("/dev/uhid")` + `UHID_CREATE2_REQ` 塞标准 boot-keyboard descriptor，`UHID_START` 后写 `UHID_INPUT2`），
交叉编法同 E2（`out/sysroot-sid-arm64` 有 aarch64 头）；② 装 `hid-tools`（需装包授权，本轮不做）。`/dev/uhid` 是 600 root:root ⇒ 以 root 起。

**2.5 读数工具（缺失件已定位）** phoc 源里已有现成客户端 `examples/device-state.c`（133 行，
`g_message("Got capabilities: %d", …)`，meson 目标 `device-state`，`examples/meson.build:34-36`）
⇒ 交叉编一个 `out/tools/ds-probe` 即可，**不用新写协议代码**（E2）。它正是 lane C 上机门那条「看 KEYBOARD 位」判据的缺失件。

## 3 屏幕/状态取证面（Q3）

**3.1 可用 Wayland 全局（本机 `wayland-info` 实读）**——与输入模拟/取证相关：
`zphoc_device_state_v1 v2`（能力位）、`zwlr_virtual_pointer_manager_v1 v2`（假鼠标，不产 evdev）、
`zwp_virtual_keyboard_manager_v1 v1`（wtype，非 libinput ⇒ 不算物理键盘）、`zwp_pointer_gestures_v1 v3`、
`wp_cursor_shape_manager_v1 v1`（hover 的形状面）、`zwlr_screencopy_manager_v1 v3`（grim 用的，不含光标）、
`ext_image_copy_capture_manager_v1 v1` + `ext_output_image_capture_source_manager_v1 v1`（★带 PAINT_CURSORS）、
`ext_foreign_toplevel_list_v1` / `zwlr_foreign_toplevel_manager_v1 v3`（窗口面）、`phosh_private v8`。

**3.2 D-Bus / gsettings / 文件面（本机实读）**
```
sm.puri.OSK0 @ /sm/puri/OSK0        property Visible b(false) + method SetVisible(b)     ← OSK 显隐机判锚
mobi.phosh.Phoc.DebugControl        Cutouts / TouchPoints / DamageTracking (b, rw)      ← TouchPoints=屏上画触点
mobi.phosh.Shell.DebugControl       LogDomains (as) 只有日志域，无状态
mobi.phosh.MobileSettings           存在但 /mobi/phosh/MobileSettings 报"该路径无此接口"（§7-④ 未定位）
gsettings  mobi.phosh.osk ignore-hw-keyboards = true    ★旧文档写的 sm.puri.phosh.osk 是过期 schema 名
           mobi.phosh.phoc focus-frame = true；a11y screen-keyboard-enabled = true
           org.gnome.desktop.wm.preferences button-layout = 'appmenu:close'
文件       /proc/bus/input/devices(9)、/sys/class/input/inputN/{properties,capabilities/*}、
           /sys/class/drm/card0-DSI-1/dpms(On)、/sys/class/backlight/*/bl_power(0)、journalctl -b
```

**3.3 `grim` 拍不到光标：三条补法（按推荐度）**
1. **`ext_image_copy_capture` + `PAINT_CURSORS`**：在役 `libwlroots-0.20.so`(0.20.2-1) 导出
   `wlr_ext_image_copy_capture_manager_v1_create`（符号+字符串已核）；wlroots `types/ext_image_capture_source_v1/output.c:46-57`
   对 `with_cursors` 调 `wlr_output_lock_software_cursors(output, true)` ⇒ **光标被合成进抓帧**。
   需 ~150 行客户端（主机有 `wayland-protocols 1.50-1` 的 `staging/ext-image-copy-capture/…xml` + `wayland-scanner`）。
2. **cursor_session 取数字**：`create_pointer_cursor_session` 的 `enter/leave/position/hotspot`
   （wlroots `wlr_ext_image_copy_capture_v1.c:533-535`）直接给指针**全局坐标**，比截图像素更省更稳。
3. **hover 底色**（现成）：`scripts/gtk4-row-probe.sh` 已用（`:hover` 灰底 `(61,61,64)`），只判"在某控件上"，无坐标。

**3.4 判据分档（沿用 inventory §3.2，本轮补第 0 档）** 0 输入侧：`libinput debug-events --device`、
`readlink /proc/$(pgrep -x phoc)/fd/*`（#893 的 fd↔inode）——只证明投递，不证明生效（#895 教训）；
1 语义：AT-SPI(`scripts/atspi-probe.sh`)、`OSK0.Visible`、device-state 能力位、gsettings、`wlrctl toplevel list`（首选）；
2 区域像素：`ux-capture.sh diff` 的 `bbox`；3 整屏差 `ratio`（只当量级，**单独用会误判**，见 r77 §4.3 滚动条像素）。

## 4 体系矩阵（Q4）

| 验收类型 | 能机判 | 模拟源 | 判据形态 | 阴性对照 | 备注 |
|---|---|---|---|---|---|
| 触摸点击（H41①、H33③） | ✅ | `uinput-touch tap` | `OSK0.Visible`/a11y 变化/`bbox` 落在控件矩形 | 点空白区 | 先标定（E5）；<200 物理像素不可靠（#769） |
| 触摸手势（滑/长按/边缘弧） | ✅标定后 | `swipe`/`long-press`/`hold-arc` | a11y/标题 + `bbox` 方向；lisgd 面用 `hold-swipe` 等 attach | 同轨迹 `steps=0` | Transform 270 ⇒ 方向必错一次（#895） |
| 指针拖拽（H40、T125） | ⚠半 | `wlrctl pointer`（首选）/`uinput` REL | 拖拽中多帧 `bbox` 序列 + 松手后 a11y 位置/尺寸 | 只 down+up、`move 0 0` | 光标不进 grim（r77 §8.1/8.2）⇒ 靠 §3.3 的 1/2 |
| 指针 hover/焦点 | ✅ | `wlrctl pointer move` | `:hover` 底色 / `wp_cursor_shape` 形状 | 移到窗口外 | 语义面优于像素面 |
| 外接键鼠插拔（H34/H41） | ✅事件面/❌真硬件 | `uhid` 假键盘（修后）+`uinput`（修前） | `capabilities & 4`；副作用 = OSK 形态截图 | 只带 `KEY_POWER` 的设备 ⇒ 位应 0 | 真 USB 的 xHCI→HID 通路测不了 |
| dock / Docked | ✅ | 无需硬件 | 三键 gsettings 指纹 + 截图；切换 = 标定后点击 | 不点开关只读三键 | 硬件 dock 检测上游未实现 |
| OSK 显隐（H33、H41①） | ✅ | 触摸 tap / 指针 click / `wtype` | `OSK0.Visible` 0.2 s×10 采样 | 点非输入区 | 可复用 `osk-flows.sh`/`osk-face-run.sh` |
| 电源键/DPMS（H30） | ✅ | 只带 `KEY_POWER` 的 uinput 键盘 | `/sys/class/drm/card0-DSI-1/dpms` On↔Off + journal | 注入 `KEY_VOLUMEUP` | T121 已有实测配方 |
| 热 | ⚠半 | 无（只能真跑载） | `thermal_zone*/temp`、dmesg trip | — | 体感/降频时序留人 |
| POR / 冷启动 | ❌ | 无 | — | — | `reboot` ≠ POR（不走 BL/AVB 冷路径） |
| 真触屏驱动（H5 evtest） | ❌ | 注入绕过硬件 | — | — | 只能真手指（nt36536 reset-gpios） |
| 倾角/旋转（H32） | ⚠半 | iio-sensor-proxy 无注入 hook（本轮查不到） | 判据本身机读（journal `orientation changed`） | — | 动作仍需人倾 |
| 音色/撕裂/好看（H7） | ❌ | 无 | — | — | 撕裂连"取证"都不成立（screencopy 与 scanout 不同步） |

可机判率（按 HUMAN 现存 3 分钟行的**动作条数**）：H33 3/3、H34 2/3、H40 4/5、H41 3/3 ⇒ 约 **70%** 可下沉。

## 5 最小实验清单（Q5）

> 全部 `timeout -k 5 … scripts/device-lock.sh` 包裹；注入类由 lock 串行化；实验间不共享设备状态
> （uinput 设备每次销毁 ⇒ #893 的死 inode 不成立）。

**E1 只读基线（1 分钟，零风险）** — 冻结事实，后面每条判据都对比它。
```sh
timeout -k 5 90 scripts/device-lock.sh ssh root@192.168.7.1 '
  grep -c "^I:" /proc/bus/input/devices                 # 期望 9
  udevadm info --query=property /sys/class/input/event4 | grep ID_INPUT   # 期望 TOUCHSCREEN=1
  cat /sys/class/drm/card0-DSI-1/dpms; cat /sys/class/backlight/*/bl_power # 期望 On / 0
  su - xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001 wlr-randr" | grep -E "Transform|Scale"  # 期望 270 / 3.000000'
```

**E2 出件：device-state 探针（主机侧交叉编，唯一需要写设备的一步）**
```sh
cd ~/elden-cache/wt/phoc-pointer-drag-r77
wayland-scanner client-header protocols/phoc-device-state-unstable-v1.xml /tmp/ds.h
wayland-scanner private-code  protocols/phoc-device-state-unstable-v1.xml /tmp/ds.c
aarch64-linux-gnu-gcc --sysroot=out/sysroot-sid-arm64 -O2 -o out/tools/ds-probe \
  examples/device-state.c /tmp/ds.c $(pkg-config --cflags --libs gio-2.0 wayland-client)
scripts/preinstall-soname-check.sh out/tools/ds-probe         # 期望 PASS（sysroot=sid vs 设备 trixie）
scripts/device-ctl put out/tools/ds-probe /usr/local/bin/ds-probe --mode 755   # ⚠ 需写设备，单独批准
```
预期：`su - xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 /usr/local/bin/ds-probe'` 打印 `Got capabilities: <N>`。
阴性对照 = 拿 phoc 的 headless 隔离实例（`WLR_BACKENDS=headless`，无 libinput 设备）跑同一探针 ⇒ 期望 `N&4==0`。
回滚 = 删 `/usr/local/bin/ds-probe`。

**E3 A/B：ydotoold 在 ↔ 不在（最便宜地拿到"物理键盘位"两极性，顺带解 §7-①）**
```sh
D='su - xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001 /usr/local/bin/ds-probe"'
timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 "$D"                    # 期望 capabilities 含 4
timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 'pkill -x ydotoold; sleep 1; ps -eo comm|grep -cx ydotoold'   # 期望 0
timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 "$D"                    # 期望 不含 4
# 回滚（口径见 PITFALLS #715）：
timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 'su - xuqianhui1001 -c "YDOTOOL_SOCKET=/tmp/ydotool.sock nohup ydotoold --socket-path=/tmp/ydotool.sock --socket-perm=0666 >/dev/null 2>&1 &"; sleep 1; ps -eo comm|grep -cx ydotoold'   # 期望 2
```
阴性对照 = B 段本身（去掉唯一假键盘源 ⇒ 位应清）。**顺带**：B 段前后各点一次输入框并采样 `OSK0.Visible`，
一次回答「`ignore-hw-keyboards=true` 时 OSK 是否真被压」这个现存矛盾（§7-①）。

**E4 uhid 假键盘（验"修好之后"的语义）**
```sh
# 前置：写 ~150 行 tools/uhid-kbd.c（UHID_CREATE2 + boot keyboard descriptor），交叉编，装法同 E2
timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 '/usr/local/bin/uhid-kbd 3000 &'    # 造 3 s 的假 HID 键盘
timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 \
 'E=$(grep -l uhid-kbd /sys/class/input/*/name | head -1 | sed "s#.*/input\([0-9]*\)/name#\1#"); udevadm info --query=property /sys/class/input/event$E | grep -E "DEVPATH|ID_INPUT_KEYBOARD"'
#   期望 DEVPATH=/devices/virtual/misc/uhid/0005:… 且 ID_INPUT_KEYBOARD=1
timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 'su - xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001 /usr/local/bin/ds-probe"'
#   无补丁：含 4；补丁后：**仍含 4**（这正是补丁 syspath 规则的阳性对照）
```
阴性对照 = 同一客户端广告**只有 `KEY_POWER`** 的 descriptor ⇒ 位应 0（复证"手机自带键不算键盘"）。
回滚 = 客户端 `UHID_DESTROY` + 断言设备数回到 9。

**E5 ★触摸落点标定（机器读数，不用人眼）**
```sh
U='su - xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001'
timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 \
 "$U busctl --user set-property mobi.phosh.Phoc.DebugControl /mobi/phosh/Phoc/DebugControl mobi.phosh.Phoc.DebugControl TouchPoints true\""
for p in "300 300" "700 300" "300 550"; do
  set -- $p
  timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 \
    "$U /usr/local/bin/uinput-touch long-press $1 $2 4000\" &"
  sleep 1; timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 'grim /tmp/cal-1.png; sleep 1; grim /tmp/cal-2.png'
  scp root@192.168.7.1:/tmp/cal-{1,2}.png out/inputsim-r77/   # 或 device-ctl get
done
# 解 bbox：单指色相固定 ⇒ 找「与基线帧差异最大的成块区域」的中心（PIL 10 行）
```
预期：三点解出**同一个仿射**（含 scale=3 与 90/270 方向）⇒ 判定 `device-ctl` 的 `t==270` 支 vs #895 公式谁对，写回 `device-ctl`（下轮）。
阴性对照 ①`TouchPoints false` 时同一注入 ⇒ 屏上**无**彩色块；②不注入只拍 ⇒ 两帧 sha 相同。

**E6 假鼠标（不产 evdev 的那条路）**
```sh
timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 \
 'su - xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001 wlrctl pointer move 1013 317 && wlrctl pointer click left"'
timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 'grep -c "^I:" /proc/bus/input/devices'   # 期望仍 9
timeout -k 5 60 scripts/device-lock.sh ssh root@192.168.7.1 'grim /tmp/m1.png'                        # 期望目标区域有变化
```
阴性对照 = 同坐标 move **不 click**；再一条 = 移到空白再 click。回滚 = 无持久状态。

**E7 拖拽（多帧序列）** 用现成采样器：`ux-capture.sh run scenes/drag-<目标>.scene --tag pf-drag --dry-run`
→ `--allow-input` 实跑 → `diff 0001 0005 --threshold 0.002`。预期中间帧 bbox 单调移动、末帧落在收尾位。
阴性对照 = 删掉中间 move（只 down+up）⇒ ratio≈0。⚠ 现 `mouse` 动词走 ydotool（引假键盘 + 无光标）⇒ 下轮换 `wlrctl pointer`（需改 `ux-capture.sh`，不在本轮写权内）。

**E8 OSK 显隐回归（替 H33/H41①）** 动作 = 标定后 tap 输入框（或 `wlrctl pointer click`），判据 =
`for i in $(seq 10); do … busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible; sleep 0.2; done`
期望出现 `b true`；下滑收起后回到 `b false`。阴性对照 = 点非输入区（全程 `b false`）。

**E9 电源键链（替 H30）** `/tmp/pwrkey-tap`（只带 `KEY_POWER` 的 uinput 键盘，T121 配方）→ `sleep 3` →
`cat /sys/class/drm/card0-DSI-1/dpms` 期望 `Off`；再按一次期望 `On`。阴性对照 = 注入 `KEY_VOLUMEUP` ⇒ dpms 不变。

**E10 外接键盘的 UI 后果（需先落 lane C 的 phoc+stevia+schema 三件，不在本轮）** uhid attach/detach 时
`ds-probe` 位 4 翻转 + OSK 形态截图在一帧内收敛；阴性对照 = `uinput` 全键表（补丁后应**不**触发形态变化）。

## 6 风险与回滚

| 风险 | 机制 | 处置 |
|---|---|---|
| phoc 抱死 inode（#893） | 每次重建 uinput 设备换 inode，phoc fd 指向旧的 | 标定/长场景用**单个长生命周期设备**；断言 `readlink /proc/$(pgrep -x phoc)/fd/*` 里 eventN ↔ `/sys/class/input/*/name` |
| 假键盘污染全局 OSK | 造出 `ID_INPUT_KEYBOARD` 设备后 `ignore-hw-keyboards=true` 被触发 | 键盘设备只在键盘 lane 造，名字带前缀（`elden-sim-kbd`），结束即 `UI_DEV_DESTROY`；判据 = 设备数回到 **9** |
| 换 phoc 打死会话（#904） | SIGABRT + greetd `start-limit-hit` | 先过 headless 隔离；上机后 `systemctl reset-failed greetd` 再 start；回滚面 = 在役 `acfd3d9e…` |
| 误碰 USB gadget | UDC `a600000.usb` + configfs `g1` = 承载 `192.168.7.1` 的那个 gadget | **禁止**动 `usb_gadget/*` 与 UDC 绑定（等于自断 ssh） |
| 自编件被杀 apt 冲刷（#654） | 覆盖发行版同名路径 | E2/E4 探针只放 `/usr/local/bin` |
| 注入被当证据（#895） | 「截图 sha 不变」≠「没送到」 | 每条场景同时给**投递面**（libinput/TouchPoints）与**效果面**（语义/像素）；缺一条标 SKIP |

## 7 未解问题 / 发现的矛盾（不静默修掉）

1. **`has_hw_kb` 恒真 vs OSK 仍能用（矛盾）**：`#904` README 与 `T126` 说「ydotoold 设备让 `has-hw-kb` 恒真 ⇒ 上游『有硬件键盘就不展开 OSK』一直生效」，
   但 `TASKS/HUMAN.md` H41/H40 的用户实测是「点输入框键盘能弹也能收」。本轮只读到 `ignore-hw-keyboards=true` 与 §2.1 的判据链，
   **两端无法解释并存** ⇒ 必须由 E3 的 A/B 当场测。
2. **`device-ctl:396/397` 两支互斥**（`t==90` vs `t==270`，对应 #895 实测公式 vs 现役代码），本轮未解，E5 专为此设计。
   解出前，**任何**用 `device-ctl tap` 做的历史结论都要打折——含 #755「注入触摸到不了 OSK 层表面」，它很可能与 #895 同源。
3. **`TouchPoints` 的可检出性未验**：渲染代码在（`src/render.c:497`、`src/touch-point.c:150`），但「彩色块能否在 3040×1902
   的 grim 图里稳定分割」要真跑一次（E5 的"应能"属**推断**）。
4. **`mobi.phosh.MobileSettings` 的对象路径未定位**；若它支持 `SetState`，docked 就能机控，H41① 可全自动。
5. **文档过期点**：`sm.puri.phosh.osk` schema 在本机不存在（现为 `mobi.phosh.osk`）⇒ 旧脚本用它 `gsettings set` 会静默失败（`#903` 同类）。

## 8 关联

- 工具：`tools/uinput-touch.c`(+`-build.sh`，在役 sha `f1f874e8…`)、`scripts/ux-capture.sh`、`scripts/device-ctl`、
  `scripts/atspi-probe.sh`、`scripts/gtk4-row-probe.sh`、`scripts/osk-flows.sh`、`scripts/touch-probe.html`
- 坑：`#715`/`#348`（三种注入 + 假键盘）、`#755`（OSK 层表面，**待重测**）、`#769`、`#849`/`#895`、`#893`、`#903`/`#904`
- 报告：`reports/ux-capture-harness-r77-20261211.md` §5/§8、`archive/20261219-reports-old/device-automation-inventory-20261130.md` §3.2、
  `reports/phoc-extkbd-isolation-r77-20261211.md`、`reports/ux-extkbd-candidate-bar-r77-20261211.md` §1/§3、
  `reports/ux-osk-swipe-r77-20261211.md` §2.1
- 源（本轮取证位置）：`~/elden-cache/wt/phoc-pointer-drag-r77/src/{device-state,seat,input-device,render,touch-point,debug-control}.c`、
  `protocols/phoc-device-state-unstable-v1.xml`、`examples/device-state.c`、
  `subprojects/wlroots-0.20.x/types/{wlr_ext_image_copy_capture_v1.c,ext_image_capture_source_v1/output.c}`、
  `/opt/elden/arm64-sid/build-phosh-t120/src/src/{docked-manager,quick-settings,mode-manager}.c`
