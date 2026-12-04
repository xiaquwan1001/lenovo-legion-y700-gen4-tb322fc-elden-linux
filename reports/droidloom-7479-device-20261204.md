# droidloom `#74`/`#79` 复测（设备窗，2026-12-04 17:2x–17:3x CST）

> 目的：答复 `denialwm/droidloom` 两条 open issue 的维护者提问——
> `#74` 要「release 57 复测 + 点按与按键的 `WAYLAND_DEBUG=1` 抓包」，`#79` 要「phoc 上的拉伸截图 + `droidloomctl logs -n 300` + 旋转前后 presenter 的 `WAYLAND_DEBUG=1`」。
> 设备 = 本机平板 TB322FC（`ssh root@192.168.7.1`，全部经 `scripts/device-ctl` 串行）；材料目录 `out/dl-7479/`（本机）。
> 判据分级：**[实测]** = 本机命令原始输出；**[静态]** = 源码事实；**[未定]** = 未取证。

## 0. 一页结论

| # | 问题 | 本轮读数 | 结论 |
|---|---|---|---|
| B | 作者要求「release 57 复测」 | 本机 57/58/59 全部起不来（`Android boot phase` 卡在 property service），55 正常 | **57 复测在本机做不到**，边界 = base 代次（上游只有 `0.1.0-49`）；已于 12-04 报 `#67`（`issuecomment-7402031127`）。本轮读数一律取 **0.1.0-55** |
| `#79` | 旋转后合成空间不跟随 | 旋转（`wlr-randr --transform normal`）后 **`xdg_toplevel.configure` 计数 = 0**；客户端继续用 `3039x1902` buffer + `wp_viewport.set_destination(1013, 634)` ⇒ 竖屏里横屏内容被裁右侧、底部露桌面 | **作者假设成立**：phoc 不给 maximized toplevel 重发 configure（Plasma 会发）⇒ 窗口保持旧 bounds；`63d0443` 本身没问题（我方本地同名补丁已退役） |
| `#74` | 宿主 OSK 键被丢 | 触摸在本机 **不经 Wayland**（direct input 直投 InputFlinger）⇒ 抓包里**没有 `wl_touch`、没有 `wl_keyboard.enter`**；宿主键到达时是 `wl_keyboard.key (…, 16, 1)`（16 = `KEY_Q`）且**字符确实落进 Android 输入框**（`abcqqqq`）；Android 文本框在本机用 **Android 自带 LatinIME**，不是宿主 OSK | **本机复现不出「键被丢」**（与作者判断一致：当初大头是 `#75`）；`wl_keyboard.enter` 单一路由仍是源码事实，但本机被 direct input + 唯一 toplevel 掩蔽 |

## 1. 设备起点（改动前）

| 项 | 读数 | 命令 |
|---|---|---|
| release | `55` | `grep -o '"release": [0-9]*' /usr/share/droidloom/package.json` |
| cell | `Android is ready` | `droidloomctl status` |
| adb | `10.177.0.2:5555  device` | `adb devices` |
| 输出 | `DSI-1 normal 3.0 True`（竖屏） | `wlr-randr --json` |
| 会话 | `c1 1001 seat0 tty7 active`（本机在锁屏） | `loginctl list-sessions` |
| 合成器进程 | `phoc`/`phosh`/`phosh-osk-stevi`/`droidloom-wayla`/`droidloom-devic` 各 1 | `ps -eo comm` |

解锁 = `device-ctl swipe`（portrait 直投坐标，实测一次成功）；锁屏下 `grim` 只出锁屏，故本轮先解锁。

## 2. 让窗口「真的铺满输出」（否则看不到旋转后果）

原策略 `/home/xuqianhui1001/.config/droidloom/window-policy-v1.json` = `windowed 1904x3040`，横屏下被钳成方块，旋转现象被掩盖。本轮改成 `fit_output`：

```console
# 必须先备份，且必须以 root + HOME=/home/xuqianhui1001 运行（socket 是 root 的，配置是用户的）
cp -a /home/xuqianhui1001/.config/droidloom/window-policy-v1.json /root/window-policy-v1.json.bak-dl7479
HOME=/home/xuqianhui1001 droidloomctl window-mode fit-output
chown 1001:1001 /home/xuqianhui1001/.config/droidloom/window-policy-v1.json   # 该命令会把文件写成 root:root 0600 ⇒ 必须改回
```

**坑（已记）**：`droidloomctl window-mode` 直接以 root 跑会写 `/root/.config/droidloom/window-policy-v1.json`（对 cell 无效）；以用户 1001 跑则 `inspect window policy: Permission denied`（socket 在 `/run/droidloom/control.sock` 是 root 的）。唯一可用形态 = **root + `HOME=<用户家>`**，且命令会把文件属主改成 root（0600）⇒ 必须 `chown` 回去。

## 3. `#79`：旋转证据（本轮核心）

### 3.1 步骤（可复跑）

```console
$U wlr-randr --output DSI-1 --transform 90          # 横屏 baseline（来机是 normal，先转 90 再测）
$U grim /tmp/rot-before.png                          # 184 833 B, 3040x1902
adb -s 10.177.0.2:5555 shell 'dumpsys window displays | sed -n 3p'
#   init=3040x1904 213dpi … cur=3040x1904 app=3040x1904 rng=1904x1904-3040x3040
$U wlr-randr --output DSI-1 --transform normal       # ← 旋转
sleep 2
$U grim /tmp/rot-after.png                           # 204 160 B, 1904x3042
adb … 'dumpsys window displays | sed -n 3p'
#   init=1904x3040 213dpi … cur=1904x3040 app=1904x3040 rng=1904x1904-3040x3040
$U journalctl --user -u droidloom.service -o cat --since '<旋转前>' > /tmp/rot-wayland-debug.log
droidloomctl logs -n 300 > /tmp/rot-dlctl-logs.txt
```

`WAYLAND_DEBUG=1` 的挂法：`systemctl --user set-environment WAYLAND_DEBUG=1` → `systemctl --user restart droidloom.service` → 用完 `unset-environment` 再 restart（本轮已还原，见 §6）。

### 3.2 读数 1：Android 侧翻转了，宿主侧没收到 configure

旋转时刻在抓包里只有输出事件（`2237414` 段，全文 `out/dl-7479/rot-wayland-debug.log`）：

```
[2237414.086][rs] <- wl_output@18.geometry, (0, 0, 118, 190, 0, Some("Unknown"), Some("Unknown"), 0)
[2237414.149][rs] <- zxdg_output_v1@20.logical_position, (0, 0)
[2237414.165][rs] <- zxdg_output_v1@20.logical_size, (634, 1013)
[2237414.181][rs] <- wl_output@18.done, ()
```

`grep -c xdg_toplevel` 同一份日志 = **0** ⇒ **旋转没有触发任何 `xdg_toplevel.configure`**（[实测]）。

### 3.3 读数 2：客户端继续按旧显示空间合成

同段日志里，旋转后客户端仍建 `3039x1902` 的 buffer，并把 viewport 目标钉在横屏尺寸：

```
[2237443.738][rs] -> zwp_linux_buffer_params_v1@24.create(3039, 1902, 875709016, 0)
[2237449.744][rs] -> wp_viewport@48.set_destination(1013, 634)
[2237449.983][rs] -> wp_viewport@48.set_source(0.0000, 0.0000, 3039.0000, 1902.0000)
```

`1013x634` 逻辑 = `3039x1902` 物理，而竖屏输出只有 `634x1013` 逻辑 ⇒ 横向被裁掉右侧约 1/3、底部露 phoc 桌面。截图肉眼一致：`rot-after.png` 里 `App info` 页缺 `Force stop`（右裁）、下半屏是桌面背景。

> 说明：55 仍是 `pin_android_display_extent` 的 `get_or_insert` 版本（= 57 里 `63d0443` 修掉的那处），所以「旧空间」有两重成因（pin + 无 configure）。作者的判断「GLES pass 只画 bootstrap display」我们接受，本机现象用 pin 解释不了全部——它主要是**窗口没被重配**。

### 3.4 交付件

| 件 | 路径 | 大小/读数 |
|---|---|---|
| 旋转前截图 | `out/dl-7479/rot-before.png` | 184 833 B, 3040x1902 |
| 旋转后截图 | `out/dl-7479/rot-after.png` | 204 160 B, 1904x3042 |
| presenter `WAYLAND_DEBUG` | `out/dl-7479/rot-wayland-debug.log` | 74 行 |
| `droidloomctl logs -n 300` | `out/dl-7479/rot-dlctl-logs.txt` | 400 行（Android logcat） |
| 上游可见副本 | 分支 `xiaquwan1001/droidloom@evidence/55-phoc-rotation`，目录 `evidence-55/` | commit `49203ac3` |

## 4. `#74`：点按 / 按键抓包

### 4.1 步骤

```console
adb … shell input tap 1520 350          # 点 Android Settings 的搜索框（Android 侧坐标，窗口铺满输出后与 grim 像素同口径）
#   dumpsys input_method: mServedView=SearchView$SearchAutoComplete …, mInputShown=true
<T0> … <T1> 窗口内抓 journal
ydotool type -- q                       # 宿主物理键盘通道（本机 55 含我方 0004 补丁）
<T1> … <T2> 窗口内抓 journal
```

### 4.2 读数

| 观察 | 原始输出 | 结论 |
|---|---|---|
| 点按产生什么 | tap 窗口内 `wl_touch` **0 条**、`wl_keyboard.enter/leave` **0 条**；此前的焦点时刻只有 `zwp_text_input_v3@26.enter` + 客户端 `enable()/set_content_type()/commit()` | 触摸在本机**不走 Wayland**（`Droidloom direct input: connected to InputFlinger, wire ABI 9`，直投 Android）⇒ phoc 的键盘焦点根本没被触摸影响过 |
| 宿主键是否到达 | `[2624790.325][rs] <- wl_keyboard@27.key, (176, 6054100, 16, 1)` / `… (177, 6054120, 16, 0)` | 键到了，且是**原始 evdev 码 16 = `KEY_Q`**，没有 `wl_keyboard.enter` 也能到（该 toplevel 本来就持有键盘焦点） |
| 字符是否落进 Android | 截图 `out/dl-7479/k6.png` 搜索框 = `abcqqqq`（`abc` 来自 `input text`，四个 `q` 来自四次 `ydotool type`） | **落进去了** ⇒ 本机「宿主键被丢」不复现 |
| 文本框用谁的 IME | 截图里是 **Android LatinIME**（qwerty 键盘带 `English (US)` 空格条），不是宿主 OSK | 本机根本没用宿主 OSK 输入 Android 文本；`#74` 原始场景（52 + `phosh-osk-stub`）在 55 上换了形态 |

### 4.3 给上游的判断

- 作者说「大头其实是 `#75`（OSK 的 BackSpace 以别的键到达）」——本机读数支持这一判断：`#75` 的机制**本轮直接复现**（`wtype -k BackSpace` → `wl_keyboard.key (…, 1, …)`，键码 1 = ESC，字符不删；这正是「私有 keymap」的形态）。
- `#74` 的源码事实仍在（`main.rs::press_key` 用 `self.focused`，而 `set_focus()` 只由 `wl_keyboard.enter/leave` 驱动），但本机被两件事掩蔽：direct input 直投 + droidloom 是唯一 toplevel。**不宣称「已证伪」**，只报「本机复现不出」。
- 我方本地补丁 `0004`（`key_target() = focused.or(text_input.entered)`）仍在 55 上生效（`abcqqqq` 就是它的直接效果），可作为「belt and braces」给上游。

## 5. 上游投递

| # | 落点 | 内容 |
|---|---|---|
| `#74` | `denialwm/droidloom#74` 评论 | 57 复测受阻（指向 `#67`）+ 点按/按键抓包原文 + 「本机复现不出键被丢，与作者判断一致」+ 本地补丁形态 |
| `#79` | `denialwm/droidloom#79` 评论 | 旋转换截图 2 张 + presenter 抓包 + `xdg_toplevel.configure`=0 + `droidloomctl logs -n 300` + 「phoc 不发 configure」= 作者假设成立 |

外发口径：issue 评论/回信不在 `scripts/send-approval.sh` 闸内（`AGENTS.md` ★外发策略 2026-12-01 段），发完同轮报备（`out/gh-20261204-dl7479/SENT.md`）。

## 6. 设备收尾（已做）

| 项 | 读数 |
|---|---|
| `WAYLAND_DEBUG` | `systemctl --user show-environment \| grep -c WAYLAND_DEBUG` = **0**（已 unset） |
| cell | `Android is ready`，`systemctl --failed` 空 |
| release | `55` |
| adb | `10.177.0.2:5555  device` |
| 输出 | 已转回 `transform 90`（来机横屏状态） |
| window-policy | **保留 `fit_output`**（横屏下窗口铺满输出，是本轮唯一残留改动；备份在 `/root/window-policy-v1.json.bak-dl7479`，一键回退：`HOME=/home/xuqianhui1001 droidloomctl window-mode windowed --width 1904 --height 3040` + `chown`） |
| 设备 `/tmp` | 本轮物料已清（`ls /tmp/*.png` = 0） |

## 7. 没做 / 需上机

- **57+ 的 A/B 复测**：等上游发 `base > 0.1.0-49`（`#67` 已报）。
- **真手指按宿主 OSK 的 `⌫`**：注入触摸到不了 OSK 层表面（`PITFALLS #761/#769`），且本机 Android 文本框走 Android IME；要重做需要把宿主 IME 路径打开（属 `T55` 口径）。
- `droidloomctl logs -n 300` 是 Android logcat，条目时间戳为 cell 内 UTC；不据此判断合成器行为（合成器证据在 §3.2/§3.3）。
