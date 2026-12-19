# 设备自动化调试/控制能力盘点（TB322FC / elden）

- 日期：2026-11-30（本轮只读；无写盘、无重启、无装包）
- 设备现态（实测）：`Linux elden 7.3.6-debug-vk189-suspend-ga6726a2def8f`，Debian 13 trixie，`usb0 = 192.168.7.1/24`
- 会话：`greeter`/`user` 会话 uid **1001**，`XDG_RUNTIME_DIR=/run/user/1001`，`WAYLAND_DISPLAY=wayland-0`
- 显示：`DSI-1` `1904x3040`，**`Transform: 90`、`Scale: 3.000000`**（此刻屏是横的）
- 合成器：`/usr/local/lib/phoc-ime-20261129/phoc`（包 `phoc 0.46.0-1`）+ `phosh 0.59.0-elden1` + `phosh-osk-stevia`
- 安卓容器：droidloom 在线（`adb` → `10.177.0.2:5555` `device`）
- 方法：所有设备调用一律 `timeout -k 2 60 ssh -o BatchMode=yes -o ConnectTimeout=5 root@192.168.7.1 '<cmd>'`（原文见 §5 附录）。
  每条论断标注 **实测**（本轮有命令+原始输出）/ **引用**（PITFALLS/TASKS 记录，本轮未复测）/【推断】。

---

## 0. 结论速览（数字先行）

1. **注入类三条通道全部在位且本轮现查可用**：`/usr/local/bin/uinput-touch`（777 120 B，建虚拟触摸屏）、`/usr/local/bin/uinput-back`（597 920 B，只广告 `KEY_BACK`）、`ydotoold`（socket = `$XDG_RUNTIME_DIR/.ydotool_socket`，`ydotool debug` 打得通）。
2. **`wtype` 3 件 / `grim` / `wlr-randr` / `wlrctl` / `adb` / `gsettings` / `gdbus` / `python3+gi` 全在**；缺 `wayland-info`、`xdotool`、`wf-recorder`、`evemu-record`、`libgtk-4-dev`（⇒ 设备端编不了 GTK4 测试件，只能交叉编/主机侧验）。
3. **`/dev/uinput` = `crw-rw----+ root input`，ACL 里 `user:xuqianhui1001:rw-`** ⇒ 会话用户直接注入，不需要 `sudo`（实测 getfacl）。
4. **本机没有 PIN**：`passwd -S xuqianhui1001` = `NP`（无密码）。所以「锁屏解锁」当前 = 翻到 UNLOCK 页即解，**键盘 `Space`(57) 即可**（`引用` T76 实测），不需要人脸/指纹/PIN 输入。
5. **AT-SPI（无障碍）通道是活的，且是本轮唯一新发现的可编程面**：`at-spi2-registryd` 在跑，注册 **5 个应用**（phosh / phosh-osk-stevia / evolution-alarm-notify / xdg-desktop-portal-gtk / gnome-control-center），`toolkit-accessibility=true`。
   - **phosh 侧有 8 个节点带 `动作=点击`**（`关闭`/`菜单`/`开关`/`亮度设置`/`声音设置`…）⇒ 外壳按钮可**按语义点击**，不必盲打坐标。
   - **gnome-control-center（GTK4）侧 192 个节点，侧栏行能按名字定位到（`'声音'`/`'键盘'`…），但行节点 `GetActions` = `[]`**（只有其子 label 有 `clipboard.copy` 一类文本动作）⇒ **GTK4 列表行没有可调用动作**，与 #799 的「注入点不动列表行」是同一条死路的两端（实测）。
6. **软进 fastboot 仍然成立**：`scripts/lib-soft-bootloader.sh --selftest` = **6/6 PASS**（本轮跑）；`fastboot oem edl` 在本机**已验证可用**（`引用` `archive/20261219-reports-old/uefi-ddr-fallback-plan-20261101.md:24`）⇒ **fastboot/EDL 不属于「只能物理键」**，只有「内核/USB gadget 死了」时才是。
7. **观测面新增两个强项（本轮实测）**：`wlrctl toplevel list` → `org.gnome.Settings: 设置`（可按 app_id/标题断言窗口在不在）；`arecord -D hw:0,2 -c 2 -d 1 … /dev/null` = **rc=0**（音频可自动采样判定）。
8. **仍然「只能物理/真人」的只剩 6 类**（详见 §2）：真手手势与手感（#760/#784/T36）、`GtkListBox` 行激活（#799）、宿主 OSK/layer surface 上的触摸（#755）、**内核对**的物理键（电源长按硬复位/音量键短接硬入口）、需要「看见/听见」的主观验收（画面是否撕裂、声音是否有杂音）、**USB gadget 死掉后的失联态**（#472）。

---

## 1. 现有手段表（通道 / 真实路径 / 现在能干什么）

| # | 通道 | 真实路径（现查） | 现在能干什么 | 证据 |
|---|---|---|---|---|
| 1 | SSH（唯一总入口） | `ssh root@192.168.7.1`（`usb0`，`lib-ssh.sh` 的 `S()` 统一了选项） | 读一切 procfs/sysfs/journal；跑设备侧任意只读命令；1 次往返取多状态（`S_kv`） | 实测（附录 C1/C2） |
| 2 | 设备互斥锁 | `scripts/device-lock.sh` → `scripts/lib-device-lock.sh`（`flock` fd9，`/tmp/elden-device-root_192_168_7_1_.lock`） | 串行化多 agent 抢设备；`--status` 现查 = `free` | 实测 `--status` = `free (...)` |
| 3 | 软进 fastboot | `scripts/lib-soft-bootloader.sh` `soft_to_bootloader()`：探测 `systemd reboot --help` 是否支持 `--reboot-argument`，再发 `sync; systemctl reboot --reboot-argument=bootloader`，轮询 `fastboot devices` | Linux→fastboot 全自动（~21 s，PITFALLS #712）；失败时才打「长按电源10s→音量下+电源」文案 | 实测 selftest 6/6；`引用` #712 |
| 3b | fastboot→EDL | `fastboot oem edl`（`scripts/android-ksu-flash.sh:90`、`scripts/esp-apply.sh:210` 走 `adb reboot edl`） | 9008 免按键可达（前提 = fastboot 已在） | `引用` `archive/20261219-reports-old/uefi-ddr-fallback-plan-20261101.md:24`（「本机已验证可用」），本轮未复测 |
| 4 | 触摸注入（点按/长按/滑/弧） | `/usr/local/bin/uinput-touch`（源码 `tools/uinput-touch.c`）：`tap X Y [W H]`、`long-press X Y [hold_ms]`、`swipe X1 Y1 X2 Y2 [steps] [W H]`、`hold-swipe …[attach_ms][steps]`、`hold-arc …[bow]`；`VS_W/VS_H` 覆盖逻辑尺寸 | 建 **`INPUT_PROP_DIRECT`+`ABS_MT_*`** 虚拟触屏 ⇒ phosh 认作真触摸；**对 ≥200 px 的大目标有效**（关窗按钮/列表项/桌面图标/锁屏滑动）；`hold-*` 先等 attach 让 lisgd 之类 daemon 认节点 | 实测文件在位；能力/边界 `引用` #715/#769/#755/#760/#799 |
| 5 | 反向键注入 | `/usr/local/bin/uinput-back`（`tools/uinput-back.c`）：只广告 `KEY_BACK`+`EV_SYN`，无字母键 ⇒ 不被当 hw keyboard | 命中 phoc 的 `wm.keybindings close`（需含 `XF86Back`）关窗；`lisgd-edge-swipe` 的最终执行器 | 实测在位；语义 `引用` D13 |
| 6 | 指针/键盘注入 | `ydotool`（`ydotoold` socket `$XDG_RUNTIME_DIR/.ydotool_socket`）：`mousemove --absolute -x/-y`（0..65535 换算）、`click`、`key`、`type` | 真指针移动/点击（**能给窗口键盘焦点** ⇒ #761 的正解）、任意键（`key 57` = Space）、`type` 打 ASCII 文本 | 实测 socket 路径 + `ydotool debug` 通；用法 `引用` #715/#761 |
| 6b | 文本输入（Wayland 协议） | `wtype`（`zwp_virtual_keyboard`）、`wl-copy` | 往有焦点窗口打真文本 / 塞剪贴板；**但算硬件键盘** ⇒ 压掉 OSK（#715） | 实测在位；坑 `引用` #715 |
| 7 | 窗口面断言 | `wlrctl toplevel list`（wlr-foreign-toplevel） | 列出 `app_id: 标题`，例如 `org.gnome.Settings: 设置`；还能 `focus/close/fullscreen`（破坏性） | 实测（附录 C7） |
| 8 | 截图 | `grim`（会话用户即可）：`grim -` / `-g 区域` / `-o DSI-1` | 全屏 PNG（本轮 **96 247 B**）；判据须先核 DRM 输出状态（#464） | 实测 96 247 B；坑 `引用` `PITFALLS/sessions/128-*` |
| 9 | 事件面取证 | `libinput debug-events [--show-keycodes] [--device /dev/input/eventN]`（**需 root**） | 证明「事件到没到内核/合成器」，区分「注入没发出」vs「上层没响应」 | 实测二进制在位；判据 `引用` #799/#760 |
| 10 | 输入设备口径 | `/proc/bus/input/devices`：`event4 = NVTCapacitiveTouchScreen`（唯一真触屏）、`event0 pmic_pwrkey`、`event1 pmic_resin`、`event5 gpio-keys`、`event2/3 aw86927-haptics`、`event7/8 ydotoold virtual device` | 按名字（不是按号）定位节点；注入设备与真触屏可区分 | 实测（附录 C3） |
| 11 | 触屏手势旁听 | `lisgd-edge-swipe`（`/usr/local/bin/lisgd-edge-swipe`，593→634 行）：盯 `event4`，`-w 1904 -h 3040 -r 45 -o 0`，transform 变化时重启子进程换 `-g` 表 | 现役日志实测 `transform=90(src=wlr-randr)` + 9 条 `-g`（B/T 边）；注入侧可另起第二个 lisgd 实例做映射验证 | 实测 `ps` 原文（附录 C3） |
| 12 | 无障碍树（AT-SPI） | `gdbus --address unix:path=/run/user/1001/at-spi/bus` + `org.a11y.atspi.Accessible.GetChildren` / `Action.GetActions` / `Component.GetExtents`；`python3 + Gio` 可遍历 | **按名字读 UI 树**（哪个面板/哪个按钮在）、读 `GetExtents` 得矩形、对 GTK3/St 按钮调 `动作`；**GTK4 行控件无动作** | 实测（附录 C5/C6） |
| 13 | 会话/锁状态 | `loginctl show-session <id> -p LockedHint -p Active -p Type`；`gdbus … org.gnome.ScreenSaver.GetActive` | 判定「现在是不是被锁/会话是否活跃」；`LockedHint=no`、`GetActive=(false,)` | 实测（附录 C4） |
| 14 | 系统日志 | `journalctl -n N --no-pager`、`journalctl -k`、`dmesg`（`kernel.dmesg_restrict=0`） | 应用/内核事件取证；`healthd` 行还带电池/温度 | 实测（附录 C8） |
| 15 | 容器侧 | `adb devices` → `10.177.0.2:5555 device`；`droidloomctl {status,launch,applications,logs,crashes,install,backup,dpi,gpu}`；`waydroid` 二进制仍在（冷备） | 起/停 cell、装 APK、`adb shell input tap`（**注意假阴性**）、`adb shell uiautomator dump` 读文本框 | 实测 adb 在线；纪律 `引用` #761/#753 |
| 16 | 音频/相机观测 | `arecord -D hw:0,2 -c 2 -d 1 … /dev/null`（rc=0）；`v4l2-ctl --list-devices`（`qcom-camss`，`Video Capture Multiplanar`）、`ffmpeg` | 采 N 秒音频算 RMS/频谱；列/开 v4l2 节点取帧（**本轮只列节点，未取帧**） | 实测（附录 C9） |
| 17 | 触觉 | `/usr/local/bin/ffrumble`（无参数即 `rumble ON id=0 dev=/dev/input/event2 mag=0xffff 600ms`）；`event2/3 = aw86927-haptics` | 程序化振动（可做「振动是否触发」的客观判据） | 实测（⚠ 本轮误触一次 600 ms 振动，见 §5 备注） |
| 18 | 屏幕方向/尺寸 | `wlr-randr`（`Transform:` / `Scale:`）、`lisgd-edge-swipe` 的 `ELDEN_TRANSFORM` 覆盖 | 读当前 transform/scale；方向变化影响一切坐标（#769） | 实测 `Transform: 90`、`Scale: 3.000000` |

---

## 2. 缺口表（现象 / 现有工具 / 卡在哪（机制级） / 候选自动化手段 + 判据）

### G1 锁屏 / PIN 解锁
- **现象**：会话 idle 后进锁屏，agent 想继续做桌面验证得等人。
- **现有工具**：`ydotool key 57`（Space）、`grim`（判屏）、`loginctl … LockedHint`、`uinput-touch swipe`。
- **卡在哪**：锁屏是 **GTK HdyCarousel 翻页**（`phosh src/lockscreen.c:526-533`，`page==UNLOCK && !require_unlock` ⇒ 直接 emit unlock），**不走 phoc 的 gesture/drag 路径**（`PITFALLS #784`）；`loginctl unlock-session` = `Session does not support lock screen`、`org.gnome.ScreenSaver GetActive` 恒 false ⇒ **没有 DBus 解锁 API**。触摸注入在 layer surface 上不可靠（#755/#760）。
- **候选 + 判据**：
  1. **键注入（当前主路，`引用` T76 2026-11-30 15:4x 实测「键盘 `Space` 可以解锁（ydotool key 57）」）**。可复用步骤与判据见 §3.1；本轮**未复测**（不愿在用户会话里制造锁屏）。
  2. AT-SPI 兜底（【推断】）：锁屏出现时若 `phosh` 暴露可点节点（本轮解锁态下 `关闭/菜单/开关` 均有 `动作`），可 `DoAction`，**未验证锁屏页是否有该节点**。
  3. **有 PIN 时按项目裁决留人工**（`.pi/plans/2026-11-30-T79-上游风格与设备自动化.md` §3：「锁屏 PIN … 永远留人工」）；本机现为 `NP`（无密码），所以这条裁决目前不阻塞。

### G2 GTK ListBox 行激活点不动（#799）
- **现象**：`uinput-touch tap` 点侧栏/列表行 → 只闪高亮、页面不切；点按钮（关闭）却生效。
- **现有工具**：`uinput-touch tap/long-press`、`ydotool mousemove/click`、AT-SPI、`grim`。
- **卡在哪（机制级）**：GTK4 的 `GtkListBox` 是 **press 只记 `active_row`、release 才 select+activate**（`gtklistbox.c:1921/1946-1955`），且 `GtkGestureClick` **移动超 `gtk-dnd-drag-threshold`（默认 8 px）即 stop**（`gtkgestureclick.c:253-254`）⇒ 触摸抬起抖动/未配对 release 就 **无 `row-activated`**（`引用` T76 深证据节 / #799）。触摸注入的落点误差（#769 小目标错键）+ 每次建/毁设备的 calibration 抖动，正是踩这条 8 px 线的成因。
- **本轮新增实测**：GTK4 cc 的行节点在 AT-SPI 里 `GetActions = []`（只有子 label 有 clipboard 类动作）⇒ **语义点击这条路对 GTK4 行不存在**；对比 phosh（GTK3/St）的按钮有 `动作=点击`。
- **候选 + 判据**：
  a. **`ydotool` 指针点击（未测，最有希望）**：指针走 `wl_pointer` 而非 touch，没有 `accept_unpaired_release=false` 的触摸特例；T76 已证 `ydotool mousemove` 能让行出现 `:hover` 底色（`(61,61,64)`），说明指针确实命中该行。**判据** = `grim` 前后内容页标题字节变化（不是只看高光）；阴性对照 = 同行 `uinput-touch tap`。
  b. **标定式绝对坐标**：用 AT-SPI `Component.GetExtents`（本轮实测 cc 行返回 `(0,0,241,44)`，**坐标系可疑**，需先与 `grim` 像素对照）+ 3×3 网格标定算仿射，再把 `VS_W/VS_H` 设成逻辑尺寸（635×1013）。
  c. **最小 GTK4 复现件**：写只含 `GtkListBox` 的 20 行程序，验证「8 px 阈值 + 未配对 release ⇒ 无 activate」。设备无 `libgtk-4-dev`（实测），所以**只能在主机侧编**（host `libgtk-4-1 4.22.4` + `libadwaita-1-dev`；设备 `libgtk-4-1 4.18.6` ⇒ 版本差要在报告里注明）。承载见 §3.3。
  d. 真手（现状）：只在 a/b/c 全失败后才留。

### G3 宿主 OSK / layer surface 注入（#755 / #760 / #594）
- **现象**：点宿主 OSK 的键一个字符都进不去；注入滑动不触发 phoc 手势。
- **现有工具**：`uinput-touch`、`ydotool`、`wtype`、`WAYLAND_DEBUG=1`。
- **卡在哪**：注入触点**只到 toplevel，到不了 layer surface**（#755）；同一虚拟设备的**手势维度不生效**（#760：事件到内核、`libinput debug-events` 完整，但 phoc 手势分发不认）。`ydotool` 点击 OSK 还会把 phosh 推进 overview；`ydotool`/`wtype` 造的是**键盘**设备 ⇒ phosh 认为有 hw keyboard ⇒ OSK 不展开（#715，`ignore-hw-keyboards` 已 `true` 但仍不展开）。
- **候选 + 判据**：
  a. **不点 OSK，改走 IME 协议**：`wtype` 直接打文本（有焦点时），或 `gsettings`/`gdbus` 走输入法；判据 = 目标文本框内容（`uiautomator dump` 或 AT-SPI 读 `Name`）真的变了。
  b. **`WAYLAND_DEBUG=1` 观察 `wl_touch`/`zwp_text_input_v3`**：判「osk-stub 有没有收到事件」，而不是拿注入失败当「OSK 坏了」（#755 的假阴性纪律）。
  c. 常驻时间对齐：`hold-*` 的 `attach_ms` 给足（daemon 认设备有延迟，10 s 不够、20 s 稳，`引用` D13）。
  d. OSK 键盘功能本身：**只能真手**（#755 明确排除注入证据效力）。

### G4 「真手手感」类验收（T36 / D13）
- **现象**：「顺不顺 / 误不误触」只能人判。
- **现有工具**：`lisgd-edge-swipe --selftest`（35 项仿真断言）、第二个 lisgd 实例 + `uinput-touch hold-arc`（可验**映射**，不能验**手感**）。
- **卡在哪**：lisgd 只 **旁听** evdev（`O_RDONLY`，无 `EVIOCGRAB`）⇒ 同一次触摸照常送应用（Firefox 误滚动）；注入能触发 lisgd（旁听者），但 **phoc 手势/GTK 手势不信注入**（#760/#784）⇒ 「跟手、回弹、动画」这类判据没有代理指标。
- **候选 + 判据**：映射/方向/档位 → 已有自动化（`--selftest` + 第二实例）；**手感三条（OSK 弹出时、全屏视频内、左右手各一次）继续留人**，但可先用「机器预筛」缩小人工面：`grim` 连拍 + 窗口计数（`wlrctl toplevel list`）判「关没关」，人只判「顺不顺」。

### G5 进 fastboot / EDL 的物理键与短接
- **现象**：文档里长期写「要物理键」。
- **现有工具**：`soft_to_bootloader`（#712，实测 selftest 6/6）、`fastboot oem edl`、`fastboot reboot bootloader`。
- **卡在哪**：**只在「内核没起来 / USB gadget 没枚举」时才是物理独占** —— 那时 ssh 与串口控制台**同源同灭**（`PITFALLS #472`），任何软路径都发不出去。另外 `fastboot devices | grep -q` 会 SIGPIPE 打断 bulk 通道（#584）⇒ 一次取全再判。
- **候选 + 判据**：正常态一律走软路径（判据：`fastboot devices` 出现 `HA2EXB0E`）；EDL 判据 = `lsusb` 见 `05c6:9008`；仅当「ssh rc=255 且 fastboot 无设备」才落人工文案（`bl_phys_hint`）。**别再用「只能物理键」当默认结论**（#712 已推翻 #690/#701）。

### G6 断电 / 长按电源 / 音量键（硬件对手件）
- **现象**：硬复位、音量组合键、EDL 短接。
- **现有工具**：`systemctl poweroff`/`reboot`（软）、`gpio-keys`/`pmic_pwrkey`/`pmic_resin` 只是**输入**节点。
- **卡在哪（机制级）**：`event0 pmic_pwrkey`、`event1 pmic_resin`、`event5 gpio-keys` 是 **PMIC/GPIO 硬件事件源**，用户态只能**读**，无对应 uinput 反向通道能让 PMIC 真的走「长按 10 s 硬断电」（那是 PMIC/ABL 层行为）；`KEY_POWER` 用 `ydotool key 116` 只是给合成器一个键，**不会**触发硬断电。
- **候选 + 判据**：软等价物 —— 断电 = `systemctl poweroff`；重启 = `reboot`；休眠 = s2idle（D11 已验「电源键短按=挂起」，但**唤醒仍需人按电源键**，`pm_wakeup_irq=23=pmic_pwrkey`）。**判据**：`last -x`/`journalctl --list-boots` 看是否真的重启；硬复位/短接**永远留人**。

### G7 摄像头 / 音频等「看见 / 听见」的观测
- **现象**：验相机、验扬声器/麦克风、验画面撕裂。
- **现有工具（本轮实测）**：`v4l2-ctl --list-devices`（`qcom-camss` 多节点 + `Iris Decoder/Encoder`）、`arecord -D hw:0,2 -c 2 -d 1` rc=0、`ffmpeg`、`grim`、`ffrumble`（触觉）。
- **卡在哪**：**取帧/取音的「对不对」没有客观判据**；且 `adb screencap` 类证据在容器侧是**假绿**（#753：图形 IME 只在 cell 里可见）。
- **候选 + 判据**：① 音频 = 采 N 秒算 RMS/过零/主频（静音 vs 有音 可自动判）；② 相机 = `v4l2-ctl --stream-mmap --stream-count=1 --stream-to=/dev/null` 成功 + 帧率/分辨率（**本轮未取帧，属未验**）；③ 画面 = `grim` 连拍 + PIL 逐像素差（§3.2）判「撕裂/闪黑」；④ 「好不好看/难不难听」仍留人。

### G8 屏幕方向与坐标换算（#608 → 现编号 #769，scale 3.0）
- **现象**：`uinput-touch tap 1655 2380`（按截图算）打进 `*`；小目标必错。
- **现有工具**：`wlr-randr`（`Transform`/`Scale` 现查 `90` / `3.000000`）、`VS_W/VS_H`、`lisgd-edge-swipe` 的映射表 + `--selftest`。
- **卡在哪**：phoc 把绝对设备的 0..65535 映射到**逻辑坐标**（1904/3×3040/3 ≈ 635×1013），而 `uinput-touch` 默认 `SW/SH` 取**物理**分辨率 ⇒ 每像素放大 3 倍再取整，小目标（单键 ≈70 逻辑 px）误差放大成错键；`Transform: 90` 时 x/y 还要交换。**未定因**部分 = `INPUT_PROP_DIRECT` 设备每次重建后的 calibration（#769 原文「未定因」）。
- **候选 + 判据**：① 一律显式 `VS_W=635 VS_H=1013`（+ transform 90 时交换）；② **3×3 网格标定**（点 9 个已知点，`libinput debug-events` 读回 mm 坐标，算仿射后反解）；③ 命中判据只认**效果**（输入了什么/界面变没变），不认「我算的坐标」；④ 大目标（≥200 物理 px）才允许盲打。

### G9 失联态（USB gadget 死）
- **现象**：新内核起不来 / UDC 没枚举 ⇒ ssh 与串口同时没有。
- **卡在哪**：`PITFALLS #472` —— 串口控制台与 SSH 同源（都是 USB gadget）；`#136` 同结论。`PITFALLS #132` 记了「自建 bootimg 上机后 USB 消失」的三条件。
- **候选 + 判据**：① 上机前先 `fastboot boot`（零写盘）而不是烧槽；② 用 RAM 变体做对照；③ **判据化等待**：`wait-ssh` 带 deadline + 明确分类（未枚举 / 枚举未 sshd / sshd 起但 XDG 未起）。

### G10 容器侧键盘焦点假阴性（#761）
- **卡在哪**：`adb shell input tap` 在 cell 里点，宿主 phoc 看不到指针 ⇒ droidloom 窗口拿不到 `wl_keyboard.enter` ⇒ `zwp_text_input_v3.enable` 永不发 ⇒ 宿主 OSK 不起。**`adb` 点击去验「键盘能不能弹出」必假阴性**。
- **候选 + 判据**（#761 已给三步）：① 宿主侧 `ydotool mousemove -a X Y` + `click` 拿焦点；② `grim` 看**宿主**截图（不看 `adb screencap`）；③ `adb shell uiautomator dump` 读文本框内容核对字符。

---

## 3. 设计建议

### 3.1 `scripts/device-ctl` 子命令清单

统一约定（沿用现有库，不另造）：
- 选项解析后**先拿设备锁**（`. scripts/lib-device-lock.sh; device_lock_acquire`），除 `--status`/`--selftest`/`--dry-run`；锁不可得 ⇒ rc=75（EX_TEMPFAIL）。
- 每条子命令支持 `--dry-run`（打印将执行的远端/本地命令，不执行）与 `--json`（机器可读）。
- 会话环境统一由 `_session_env()` 注入：`XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus`，并以**会话用户**执行（`setpriv --reuid=1001 --regid=1001 --init-groups`，不要用 `su -`，避免 fork shell）。
- 统一超时：`timeout -k 2 60 ssh -o BatchMode=yes -o ConnectTimeout=5 root@192.168.7.1 …`（`TAB` 可覆盖）。
- rc 口径：0 成功 / 2 用法错 / 3 设备不可达 / 4 前置不满（如未装 uinput-touch）/ 5 断言失败 / 75 锁被占。

| 子命令 | 参数 | 破坏性 | 失败判据（rc≠0 的条件） |
|---|---|---|---|
| `wait-ssh` | `[--timeout 90] [--expect-uid 1001]` | 否 | 超时未见 `echo up`；或 ssh 通但 `loginctl` 无 user 会话（分层报告：`no-usb`/`no-sshd`/`no-session`） |
| `ps` | `[PATTERN] [--user U]` | 否 | ssh 不可达；pattern 存在但不匹配 ⇒ rc=0 且 `found:false`（不是失败） |
| `status` | `[]` | 否 | —— 汇总：内核串、transform/scale、锁状态、`phoc/phosh/lisgd/droidloom` 计数、`LockedHint` |
| `grab` | `OUT.png` 或 `-`；`[-g WxH+X+Y] [-o DSI-1]` | 否（落一张 PNG） | 文件 <20 KB（黑屏/无输出）；`wlr-randr` 说 `Enabled: no`（#464） |
| `diff` | `A.png B.png [--threshold N] [--region …]` | 否 | 像素差比例 > 阈值；或尺寸不一致 |
| `unlock` | `[--timeout 15] [--method key\|swipe\|auto]` | **半破坏性**（会向会话注入 Space；若屏上有输入框可能插入空格） | `LockedHint` 15 s 内仍 `yes`；或 `grim` 前后无变化（判「没解开」）。`--method swipe` 用 `uinput-touch swipe` 上滑（#784 说不可靠，仅作对照）。**有 PIN 时直接 rc=4 + 提示留人工**（可先查 `passwd -S` 是否为 `NP`） |
| `tap` | `X Y [--vs WxH] [--scale N] [--transform 0\|90\|180\|270]` | 半（会点到东西） | `uinput-touch` 缺件（rc=4）；`libinput debug-events` 无对应 `TOUCH_DOWN`（rc=5，判「没发出去」）。**不承诺行激活**（#799 见 `tap-row`） |
| `tap-row` | `--name 声音`（AT-SPI 名字）/ `--index N` | 半 | **默认 rc=4 并报「GTK4 行无 a11y 动作」**；若 `--pointer` 变体，判据 = `grim` 内容页标题变化 |
| `swipe` / `arc` | `X1 Y1 X2 Y2 [--steps][--bow][--attach-ms]` | 半 | 同 `tap`；**手势语义请用 `gesture`**（#760：注入不触发 phoc 手势） |
| `gesture` | `--edge L\|R --dir in [--leniency 45]` | 半 | 判据 = `wlrctl toplevel list` 窗口计数 −1（不靠肉眼）；lisgd 日志无 `Execute` ⇒ rc=5 |
| `key` | `KEY…`（支持 `57`、`KEY_SPACE`、`ctrl+alt+f1`） | 半 | `ydotoold` socket 不通（rc=4）；可选 `--verify-focus app_id` 先核 `wlrctl toplevel list` |
| `type` | `TEXT…` / `--stdin` | 半 | `wtype` 非零；`--verify-atspi --name <框名>` 时内容未变 ⇒ rc=5 |
| `focus` | `APP_ID` 或 `--title RE` | 半（改焦点） | `wlrctl toplevel list` 无匹配（rc=5） |
| `launch` | `APP…` 或 `--android PKG`（走 `droidloomctl launch`） | 半（起进程） | 10 s 内 `wlrctl toplevel list` 无新 toplevel（宿主）/`adb shell pidof` 空（容器） |
| `a11y-dump` | `[--app NAME] [--depth N] [--grep RE]` | 否 | registry 不通（rc=4）；命中 0 条 ⇒ rc=0 且 `matches:0` |
| `a11y-act` | `--app NAME --name 关闭` | **是**（点按钮） | 动作名不存在（rc=5）；`GetActions` 为空（rc=4） |
| `adb` | `-- <adb args>` | 视 args | adb 无设备（rc=4）；`input tap` 类默认打 `--warn-false-negative`（#761） |
| `boot-bootloader` | `[--wait 90]` | **是**（重启） | 复用 `soft_to_bootloader`；失败打印 `bl_phys_hint` 并 rc=5 |
| `boot-linux` | `[--wait 120]` | **是** | fastboot 无设备（rc=4）；`wait-ssh` 超时（rc=5） |
| `dev` | `-- <命令>` | 视 args | 直通 ssh 执行远端命令（只读白名单校验：`cat/ls/ps/grep/journalctl -n/command -v/dpkg-query/getfacl/sysctl`），白名单外要求 `--force-write` 才放行 |
| `--selftest` | `[]` | 否 | 每条子命令的 `--dry-run` 输出含预期二进制/超时/会话 env；ssh/fastboot 用桩（照 `lib-soft-bootloader.sh --selftest` 的打桩法） |

**三条硬纪律（写进 `--help` 头）**：① 注入只对「点按 ≥200 px 的大目标」承诺有效（#715/#769）；② 手势/滑动/OSK 键盘/手感**不做自动化承诺**（#755/#760/#784）；③ PIN 与 EDL 短接**永不自动化**（T79 计划 §3）。

### 3.2 截图对比自动化（通用做法）

- 采集：`grim -o DSI-1 -` → 落 `reports/artifacts/<lane>/<case>-<n>.png`；先核 `wlr-randr`（`Enabled: yes`、`Transform`、`Scale`），否则判据作废（#464）。
- 断言三档，按「越靠前越稳」优先：
  1. **语义**：`wlrctl toplevel list`（窗口在不在、标题对不对）+ AT-SPI 树（`a11y-dump --grep 声音`）；
  2. **区域像素**：`PIL` 取矩形，算平均色/字符区占比 —— 例如 T76 已用过的「高光底色 `(61,61,64)` vs `(46,46,50)`」就是这类判据；
  3. **整屏差**：逐像素差比例 + 阈值（T76 用的「`grim` 前后字节完全相同 = 289099 B ×2」是最粗的一档，容易自证）。
- 必须带**阴性对照**：同一 case 一组「应无变化」的操作（如点窗外空白处），否则「截图不变」分不清「功能没生效」与「截图没更新」。
- 注意：注入设备每次 `UI_DEV_CREATE/DESTROY` 有 400 ms 建立 + 120 ms 收尾（`tools/uinput-touch.c`），连拍间隔别小于 1 s。

### 3.3 虚拟显示器承载「会抢焦点」的 GUI 测试

**为什么要**：设备上只有一块屏一套会话，自动化点击会与真人互相挤占（T76 2026-11-30 15:3x 就撞上「用户正在操作设备 ⇒ 注入无效」），且 `ydotool`/`wtype` 会改焦点与 OSK 状态。

两条本机已验证可用的承载（**均为主机侧**）：
1. **Xvfb + lavapipe**：本轮实测 `Xvfb :91 -screen 0 1904x3042x24` 起来（`xdpyinfo` → `X.Org`），host 有 `lvp_icd.json`（`VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json`）、`libgtk-4-1 4.22.4`、`libadwaita-1-dev`、`PIL 13.0.0`。用法：`GDK_BACKEND=x11 GSK_RENDERER=cairo DISPLAY=:91 <app>`，配 `dbus-run-session` 拿私有 session bus（**不碰**用户 bus）。
2. **sway headless（wlroots 原生 Wayland）**：本轮实测 `WLR_BACKENDS=headless WLR_RENDERER=pixman sway -c /dev/null` 起得来（生成 `wayland-1` + `sway-ipc.*.sock`）。Gate 到 Wayland 层的件（`wlrctl`、layer-shell、`zwp_text_input_v3`）用它比 Xvfb 更接近设备。注意：host 无 `weston`/`cage`，**别假设有**。

**边界（必须写进报告结论）**：
- host GTK **4.22.4** vs 设备 **4.18.6**（本轮实测 dpkg 版本）⇒ 行为差异只作**机制假设**，结论必须回设备复核；
- 虚拟显示器里没有 phoc、没有 phosh、没有 OSK、没有真触屏 ⇒ 它能答「GtkListBox 8 px 阈值是否成立」，**不能**答「本机 OSK 键位坏没坏」；
- 在虚拟显示器里跑的件必须 `GTK_A11Y=none`（默认）避免连到真实 a11y bus 造成假事件。

---

## 4. 矛盾与缺失证据

- **「解锁」口径两处并存**：`PITFALLS #784` 写「远程没有可用解锁 API ⇒ 只能真手指上滑」，而 `T76` 同日 15:4x 记「**键盘 Space 可解锁**」。**两者不矛盾但容易被误读**：`#784` 说的是「触摸/DBus/手势」无路，`T76` 说的是「键注入」有路。本报告采「键注入可用，触摸滑动不可用」。**本轮未复测**（不愿在用户活跃会话里制造锁屏）。
- **`ydotool` 点击列表行 = 空白证据**：记录里只有「`ydotool` 点击 OSK 不进字、把 phosh 推进 overview」（#755）与「`ydotool mousemove` 触发 `:hover`」（T76），**从未在 cc 行上试过 `ydotool click`**。所以「指针能否激活行」是**本轮最重要的未验项**，不能当已知。
- **AT-SPI `Component.GetExtents` 读数可疑**：cc 行的 `GetExtents` 返回 `(0,0,241,44)`（x=y=0），与界面位置明显不符 ⇒ 该坐标系**不能直接当注入坐标**用（除非先与 `grim` 做一对一标定）。
- **`Role` 属性取不到**：`org.a11y.atspi.Accessible.Role` 报「无此属性」，本轮只能按 `Name` 定位。旧 `RoleName` 同样不可用。⇒ 设计里别依赖角色名做过滤。
- **相机取帧未验**：只确认 `qcom-camss` 节点与 `Video Capture Multiplanar` 能力；**没有真取帧**（怕与 droidloom vendor HAL 抢设备）。
- **`fastboot oem edl` 本轮未复测**（不敢为一次研究重启设备），依据是 `archive/20261219-reports-old/uefi-ddr-fallback-plan-20261101.md:24` 的既往实测。

## 5. 附录：本轮执行过的命令与原始输出（摘）

> 全部为只读（`cat/ls/ps/grep/journalctl/command -v/dpkg-query/getfacl/sysctl/arecord→/dev/null/grim→stdout`）。
> 唯二副作用：① `ffrumble` 无 `--help`，被调用时真的振了一次（600 ms）；② `arecord` 采了 1 s 音频到 `/dev/null`。均已停。

**C1 基础画像**
```
$ timeout -k 2 60 ssh -o BatchMode=yes -o ConnectTimeout=5 root@192.168.7.1 'uname -a; cat /etc/os-release | head -3; command -v adb; ...'
Linux elden 7.3.6-debug-vk189-suspend-ga6726a2def8f #4 SMP PREEMPT Sun Nov 29 19:50:30 CST 2026 aarch64 GNU/Linux
PRETTY_NAME="Debian GNU/Linux 13 (trixie)"
/usr/bin/adb /usr/bin/wl-copy /usr/bin/grim /usr/bin/ydotool /usr/bin/wtype
（swaymsg 缺 ⇒ rc=1）
```

**C2 工具在位普查**
```
$ ssh … 'for c in wlr-randr wlrctl wayland-info jq python3 gdbus busctl gsettings dbus-send evemu-record libinput wtype ydotool grim wl-copy xdotool adb arecord ffmpeg v4l2-ctl wf-recorder phosh phoc sogou; do printf "%-14s %s\n" "$c" "$(command -v $c || echo MISSING)"; done'
wlr-randr /usr/bin/wlr-randr   wlrctl /usr/bin/wlrctl   wayland-info MISSING
jq /usr/bin/jq   python3 /usr/bin/python3   gdbus /usr/bin/gdbus   busctl /usr/bin/busctl
gsettings /usr/bin/gsettings   dbus-send /usr/bin/dbus-send   evemu-record MISSING
libinput /usr/bin/libinput   wtype /usr/bin/wtype   ydotool /usr/bin/ydotool
grim /usr/bin/grim   wl-copy /usr/bin/wl-copy   xdotool MISSING   adb /usr/bin/adb
arecord /usr/bin/arecord   ffmpeg /usr/bin/ffmpeg   v4l2-ctl /usr/bin/v4l2-ctl
wf-recorder MISSING   phosh MISSING   phoc /usr/bin/phoc   sogou MISSING
```

**C3 输入设备与注入件**
```
$ ssh … 'ls -l /dev/uinput; ls /dev/input/; ps -eo user,args | grep -E "[y]dotoold|[l]isgd|[p]hoc|[p]hosh|[d]roidloom"'
crw-rw----+ 1 root input 10, 223 11月29日 20:00 /dev/uinput
event0 event1 event2 event3 event4 event5 event6 event7 event8 mice mouse0 mouse1 mouse2

$ ssh … 'cat /proc/bus/input/devices | grep -E "^N:|^H:" | paste - -'
N: Name="pmic_pwrkey"                  H: Handlers=kbd event0
N: Name="pmic_resin"                   H: Handlers=kbd event1
N: Name="aw86927-haptics"              H: Handlers=event2
N: Name="aw86927-haptics"              H: Handlers=event3
N: Name="NVTCapacitiveTouchScreen"     H: Handlers=mouse0 event4
N: Name="gpio-keys"                    H: Handlers=kbd event5
N: Name="Lenovo-Y700-Gen4 Headset Jack" H: Handlers=kbd event6
N: Name="ydotoold virtual device"      H: Handlers=sysrq rfkill kbd mouse1 event7
N: Name="ydotoold virtual device"      H: Handlers=sysrq rfkill kbd mouse2 event8

xuqianh+ /usr/bin/ydotoold
root     /usr/bin/ydotoold
root     /bin/sh /usr/local/bin/lisgd-edge-swipe
root     lisgd -d /dev/input/event4 -w 1904 -h 3040 -r 45 -t 60 -m 800 -o 0 -g 1 RL B * R …（9 条）
xuqianh+ /usr/local/lib/phoc-ime-20261129/phoc -v -S -C /usr/share/phosh/phoc.ini -E gnome-session --session=phosh
xuqianh+ /usr/libexec/phosh
xuqianh+ /usr/local/bin/phosh-osk-stevia --allow-replacement
root     /usr/bin/droidloomd ; xuqianh+ /usr/bin/droidloom-wayland ; 1069 /vendor/bin/droidloom-lmkd-compat …

$ ssh … 'getfacl /dev/uinput'
user::rw-   user:xuqianhui1001:rw-   group::rw-   mask::rw-   other::---

$ ssh … 'ls -l /usr/local/bin/uinput-touch /usr/local/bin/uinput-back /tmp/uinput-touch; command -v cc gcc'
-rwxr-xr-x 1 root root 597920 11月25日 12:51 /usr/local/bin/uinput-back
-rwxr-xr-x 1 root root 777120 11月30日 06:12 /usr/local/bin/uinput-touch
ls: 无法访问 '/tmp/uinput-touch': 没有那个文件或目录
/usr/bin/cc   /usr/bin/gcc
```

**C4 会话 / 锁状态 / 无密码**
```
$ ssh … 'getent passwd | tail -5'
xuqianhui1001:x:1001:1001::/home/xuqianhui1001:/bin/bash
$ ssh … 'passwd -S xuqianhui1001'
xuqianhui1001 NP 2026-11-19 0 99999 7 -1
$ ssh … 'loginctl list-sessions --no-legend'  → 1321 1001 xuqianhui1001 seat0 509664 greeter tty7 yes -
$ ssh … 'loginctl show-session 1321 -p LockedHint -p Active -p Type'
Type=tty  Active=yes  LockedHint=no
$ ssh … 'gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.GetActive'
(false,)
$ ssh … 'grep -n "KEY_SPACE" /usr/include/linux/input-event-codes.h'
132:#define KEY_SPACE		57
```

**C5 AT-SPI 活体**
```
$ ssh … 'ps -eo args | grep -E "[a]t-spi|[a]11y"'
/usr/libexec/at-spi-bus-launcher
/usr/bin/dbus-daemon --config-file=/usr/share/defaults/at-spi2/accessibility.conf … --address=unix:path=/run/user/1001/at-spi/bus
/usr/libexec/at-spi2-registryd --use-gnome-session

$ ssh … 'gdbus call --address unix:path=/run/user/1001/at-spi/bus --dest org.a11y.atspi.Registry --object-path /org/a11y/atspi/accessible/root --method org.a11y.atspi.Accessible.GetChildren'
([(':1.62','/org/a11y/atspi/accessible/root'),(':1.63',…),(':1.64',…),(':1.65',…),(':1.77',…)])
# 名字：phosh / phosh-osk-stevia / evolution-alarm-notify / xdg-desktop-portal-gtk / gnome-control-center
$ ssh … 'gsettings get org.gnome.desktop.interface toolkit-accessibility'  → true
```

**C6 关键对照：phosh（GTK3/St）有动作 vs cc（GTK4）行无动作**
```
# phosh（:1.62），遍历 1156 节点，带动作的 8 个：
ACT '关闭' -> ['点击']   ACT '菜单' -> ['点击']   ACT '' -> ['开关']
ACT '亮度设置' -> ['点击']   ACT '声音设置' -> ['点击'] …  total nodes: 1156 with-actions: 8

# gnome-control-center（:1.77），192 节点，侧栏行只有 label 的文本动作：
ACT 'Wi-Fi' -> ['clipboard.copy','selection.delete','clipboard.paste','link.open',…]
ACT '声音'  -> [同上 8 个文本动作]        ← 命中的是行的**子 label**，不是行本身
total nodes: 192 with-actions: 6

# 直接取行节点（按名字精确定位，depth=15）：
--- :1.77/org/gnome/Settings/a11y/88e110a8_… depth=15
  GetActions  : ([],)                      ← 行本身没有任何可调用动作
  GetExtents  : ((0, 0, 241, 44),)         ← 坐标可疑（x=y=0）
  Role        : <err InvalidArgs: 无此属性"Role">
```

**C7 显示 / 窗口 / 截图**
```
$ ssh … 'wlr-randr'
DSI-1 "(null) (null) (DSI-1)"
  Physical size: 118x190 mm   Enabled: yes
    1904x3040 px, 165.000000 Hz (preferred, current) … 24.000000 Hz
  Position: 0,0   Transform: 90   Scale: 3.000000   Adaptive Sync: disabled

$ ssh … 'su - xuqianhui1001 -c "XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 grim - | wc -c"'
96247

$ ssh … 'XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 wlrctl toplevel list'
org.gnome.Settings: 设置
```

**C8 日志 / 网络 / 内核**
```
$ ssh … 'ip -br a'  →  usb0 UP 192.168.7.1/24 ; wlan0 UP 114.214.233.60/22 ; dlh1001@if2 UP 10.177.0.1/30
$ ssh … 'sysctl kernel.dmesg_restrict'  →  kernel.dmesg_restrict = 0
$ ssh … 'journalctl -k -n 1 --no-pager' →  elden healthd: battery l=96 v=4355 t=36.5 h=2 st=2 c=-142000 …
$ ssh … 'dpkg-query -W -f="${Package} ${Version}\n" phosh phoc phosh-osk-stub gnome-control-center libgtk-4-1 libadwaita-1-0'
phosh 0.59.0-elden1 ; phoc 0.46.0-1 ; phosh-osk-stub 0.46.0-1 ;
gnome-control-center 1:48.4-1~deb13u1 ; libgtk-4-1 4.18.6+ds-2 ; libadwaita-1-0 1.7.6-1~deb13u1
$ ssh … 'dpkg-query -W libgtk-4-dev ; pkg-config --modversion gtk4'
没有找到与 libgtk-4-dev 相匹配的软件包 / Package gtk4 was not found
```

**C9 音频 / 相机 / 触觉**
```
$ ssh … 'timeout 10 arecord -D hw:0,2 -c 2 -d 1 -f S16_LE -r 48000 /dev/null'
Recording WAVE '/dev/null' : Signed 16 bit Little Endian, Rate 48000 Hz, Stereo    rc=0
（首次不带 -c 2 时：arecord: set_params:1398: Channels count non available）

$ ssh … 'timeout 10 v4l2-ctl -d /dev/video0 --info'
Driver name: qcom-camss ; Card type: Qualcomm Camera Subsystem ; Bus: platform:ad27000.isp
Capabilities: 0xa5201000  Video Capture Multiplanar  I/O MC
（--list-devices 还列出 Iris Decoder /dev/video17、Iris Encoder /dev/video18）

$ ssh … 'ffrumble --help'   # ⚠ 无 --help，直接执行 = 真振
rumble ON id=0 dev=/dev/input/event2 mag=0xffff 600ms
```

**C10 主机侧（软路径自测 / 虚拟显示器可用性）**
```
$ bash scripts/lib-soft-bootloader.sh --selftest
[selftest] reboot-cmd-new PASS / reboot-cmd-legacy PASS / already-fastboot PASS /
ssh-124-then-up PASS / ssh-unreachable PASS / no-fastboot-ever PASS
== lib-soft-bootloader selftest 6/6 PASS ==
$ bash scripts/device-lock.sh --status   →  free (/tmp/elden-device-root_192_168_7_1_.lock)

$ Xvfb :91 -screen 0 1904x3042x24 & DISPLAY=:91 xdpyinfo | head -3
name of display: :91 / version number: 11.0 / vendor string: The X.Org Foundation
$ ls /usr/share/vulkan/icd.d/  →  lvp_icd.json（lavapipe）… virtio/gfxstream/nvidia…
$ python3 -c "import PIL; print(PIL.__version__)"  → 13.0.0
$ dpkg -l | grep libgtk-4-1 → 4.22.4+ds-0ubuntu0.2 ; libadwaita-1-dev 1.9.1 ; host = Ubuntu 26.04.1 LTS
$ WLR_BACKENDS=headless WLR_RENDERER=pixman sway -c /dev/null &
  → 生成 wayland-1 / wayland-1.lock / sway-ipc.1000.1524269.sock（headless 后端可用；swaymsg 需自行 export SWAYSOCK）
$ command -v gtk4-demo → 无（host 未装 gtk-4-tests，需自编最小件）
```

## 6. 下一步（值得做的顺序）

1. **`ydotool click` 打 cc 侧栏行**（一次 2 分钟安静窗）：判据 `grim` 内容页标题变化 + 阴性对照 `uinput-touch tap`。这条直接决定 #799 能否自动化。
2. 把 `AT-SPI` 变成 `device-ctl a11y-dump` 的第一等断言通道（读名字/结构与 `wlrctl toplevel list` 互补）。
3. 主机侧 `Xvfb+lavapipe` 编最小 `GtkListBox` 件（验证 8 px + 未配对 release 机制），结论回设备复核。
4. `unlock` 在**约定窗口**里复测一次 `ydotool key 57`（本轮未做），并把「有 PIN ⇒ 留人工」写进 `--help`。
5. 相机取帧（`--stream-count=1 --stream-to=/dev/null`）在 droidloom 停态下试一次，确认「能自动判相机活」。
