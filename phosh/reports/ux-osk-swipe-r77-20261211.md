# OSK 下滑收不起：docked 与鼠标两条链的定因（r78 lane，2026-12-11）

> **只读**：零外发、零设备写（未装包、未改 `/usr/bin`、未改 schema、未重启服务）。
> 设备动作只有 `scripts/device-lock.sh` 包住的 `ssh` 只读查询（`wayland-info` / `gsettings get` /
> `busctl --user get-property` / `sha256sum` / `ps`）；为免长命令转义出错，探测脚本按仓内惯例
> `scp` 到设备 `/tmp` 再 `sh` 执行（只写 `/tmp`，零 `ydotool` 注入、零 root 常驻进程）。
> 源码树（现查，非引旧报告）：stevia = `~/elden-cache/wt/stevia-rebase-20261202`（在役件 `dd0e9ac3…` 的源）、
> phosh = `out/phosh-t120-r73/src`（在役 `/usr/libexec/phosh` = `573e57e1…`）、
> phoc = `~/elden-cache/wt/phoc-pointer-drag-r77`（在役 `/usr/bin/phoc` = `acfd3d9e…`）。
> GTK 版本两侧一致：设备 `libgtk-3-0t64 3.24.52-3`，主机 `/usr/include`/源码 `3.24.52`。

## 0 结论（三行）

1. **鼠标**（Bug A）：上一枚补丁（`touch-only TRUE→FALSE`，已上机 `dd0e9ac3…`）只拆掉了「设备类别门」，
   `swipe` 信号真正发货前还有**速度门 + 直线门**两道（`pos-input-surface.c:48` `MIN_Y_VELOCITY 1000`、
   `:378` 判定）。手指快拨能过、鼠标持续拖拽常态不过 ⇒ 落到 `:382` 的 `else`：**手势成功了但被判「不是下滑」**。
2. **docked**（Bug B）：docked 对 OSK 的**唯一活通道**是把 `org.gnome.desktop.a11y.applications
   screen-keyboard-enabled` 写 FALSE（`docked-manager.c:307`；`is-phone` 两个分支在本机 schema 不存在，`:157-165` 是死路）。
   该标志同时进 phosh 的「OSK 可用」判据（`osk-manager.c:300`）与 stevia 的「能不能显示」判据（`pos-app.c:173-186`），
   于是 docked 一开，**phosh 侧电源条 OSK 切换失效（`home.c:390-396`）、stevia 侧焦点自动弹出被永久否决（`pos-app.c:190-207`、
   `:210-233`）**。而本机因 `ydotoold` 虚拟键盘使 `input_surface_can_show()` **本来就恒 FALSE**，OSK 的显隐全靠外部
   D-Bus `SetVisible`（`pos-app.c:324-337` 双向绑定）⇒ docked 改变的不是「下滑能不能收」，而是**「收起之后谁还能再把它弹出来、
   以及万一状态机失步时还能不能恢复」**。这一条本轮**未取到运行时分叉证据**（需重启 OSK 服务开 debug，属设备写），
   判别读数见 §4。
3. 修法：两枚补丁草案（都已 `git apply --check` 过，见 §3）。鼠标那条**不依赖速度**即可判收；docked 那条改 docked 语义，
   **需用户裁定**后才该上机。

## 1 Bug A：`on_swipe` 的判据细节，鼠标为什么不满足

### 1.1 手势与判据（stevia，基线树行号）

| 环节 | file:line | 事实 |
|---|---|---|
| 手势创建 | `src/pos-input-surface.c:2586-2591` | `GtkGestureSwipe(widget=self, propagation-phase=CAPTURE, touch-only=FALSE)`，挂在**整张 layer surface（toplevel）**上、capture 相位 |
| 阈值 | `src/pos-input-surface.c:48` | `#define MIN_Y_VELOCITY 1000`（**逻辑** px/s） |
| 判定 | `src/pos-input-surface.c:370-383` | `velocity_y > MIN_Y_VELOCITY && velocity_y > 2.0*ABS(velocity_x)` ⇒ `pos_input_surface_set_visible(FALSE)`；否则 `g_debug("Swipe not downwards")` |
| 收起的实际动作 | `src/pos-input-surface.c:2662-2681` → `:1248-1284`（末帧 unmap 在 `:1275`） | 置 `surface_visible`、跑 400 ms 折叠动画、末帧 `gtk_widget_set_visible(self,FALSE)` + `exclusive_zone=0` |

`GtkGestureSwipe` 的 `velocity` 不是「整段拖拽平均速度」，而是**松手前 150 ms 窗口内首末采样点的差分**
（GTK 3.24 `gtkgestureswipe.c`：`CAPTURE_THRESHOLD_MS 150`、`_gtk_gesture_swipe_clear_backlog()`、
`_gtk_gesture_swipe_calculate_velocity()`：`v = Δpx*1000/Δms`）。坐标是**控件逻辑坐标**（应用像素）。

### 1.2 为什么这条门对鼠标是「常态不通过」

根窗口 Scale 3（DSI-1 1904×3040 / 逻辑 634×1013；面板 8.8" ⇒ 1 逻辑 px ≈ 0.117 mm）：

- `MIN_Y_VELOCITY 1000` 逻辑 px/s ≈ **117 mm/s ≈ 4.6 in/s**，且必须在**松手前 150 ms 内持续**；
- 手指「快拨」是脉冲动作，轻松过；鼠标拖拽是持续位移，且松手前 150 ms 往往已在减速 ⇒ 实测值通常落在此阈值以下 ⇒ 走 `:382` 分支；
- 第二道 `velocity_y > 2*|vx|` 进一步要求「几乎竖直到 2:1」，鼠标斜拖会被它挡掉。

⇒ **`touch-only` 这一枚改动只是让 `swipe` 有机会被发出；发出来之后仍被速度判据否掉**，与「鼠标下滑无效」观察一致。
所以 A 的一号根因 = **`pos-input-surface.c:378` 的速度门（+ `:48` 的标定值）与指针语义不匹配**，不是「手势被上层控件抢走」。

### 1.3 「被抢 / capture 相位 / deck 抢先 claim」三种猜测的处置

- **capture 相位被谁抢**：该手势挂在不带子控件的 toplevel 上、`GTK_PHASE_CAPTURE` ⇒ 事件按 GTK 的 capture 顺序
  **先**到它，再到按键按钮（`PosKeypad`/`OskWidget` 的 `GtkGestureMultiPress` 在 bubble 相位）。GTK 的 `DENIED`
  只在**同一 gesture group**（同控件同相位）内传播，跨控件不互否 ⇒ **这条不成立**（且手指能收键盘本身就是该链完好的正证据）。
- **deck/子控件抢先 claim**：同上，不成立。
- **鼠标根本没进手势**：本轮**未核**。判别只需一行 debug（`G_MESSAGES_DEBUG=pos-input-surface` 起一次 stevia，
  看有无 `swipe with v_x…`）；但那是重启服务 = 设备写，本轮不做。§3 的补丁让结论不再依赖这一点。

### 1.4 附：phoc 侧指针链路（排除项，已核）

- 相对指针运动**已经**喂进 phoc 的手势系统（`phoc-pointer-drag-r77:src/cursor.c:1568-1587`，r77 补丁），
  客户端 motion 也早在 `:461`（`wlr_seat_pointer_notify_motion`，layer surface 走 `:442-452` 的 grab-bypass）
  ⇒ **指针运动确实到达 OSK 客户端**，不是「phoc 不喂 motion」。
- phoc 的 `zphoc_draggable_layer_surface_v1` 只对 phosh 自己的面板有意义，OSK 未注册 ⇒ 指针拖拽不会被 phoc 抢走。

## 2 Bug B：docked=on 时链路上到底哪一环变了

### 2.1 docked 的写入面（phosh）

| 步 | file:line | 事实 |
|---|---|---|
| ① 设备类型 | 设备 `hostnamectl`：`Icon name: computer-tablet`、`Chassis: tablet` | `device_type = TABLET`（`src/mode-manager.c:133-135`） |
| ② dock 掩码 | `src/mode-manager.h:56` | `PHOSH_MODE_DOCKED_TABLET_MASK = PHOSH_MODE_HW_POINTER`（**只**要指针） |
| ③ mimicry | `src/mode-manager.c:150-156` | 有 pointer ⇒ `mimicry = DESKTOP`。设备实测 `wayland-info`：`wl_seat capabilities: pointer keyboard touch` ⇒ 恒成立 |
| ④ can_dock + 自动开启 | `src/docked-manager.c:125-138` | mimicry=DESKTOP ⇒ `can_dock=TRUE` ⇒ **构造时自动** `set_enabled(TRUE)` |
| ⑤ 四处写入 | `src/docked-manager.c:299-311` | `wm button-layout`、`sm.puri.phoc auto-maximize=!enable`、`a11y screen-keyboard-enabled=!enable`、两个 `is-phone` |
| ⑥ 死分支 | `src/docked-manager.c:157-165`；设备 `gsettings get org.gtk.Settings.Purism is-phone` → `没有"org.gtk.Settings.Purism"这个架构` | 本机没有 Purism schema ⇒ `gtk_settings`/`gtk4_settings` 皆 NULL，`is-phone` 不写 |
| ⑦ 惰性构造 | `src/shell.c:2276-2287`（`phosh_shell_get_osk_manager`）/ `:2155`（docked manager 的取用点） | docked manager 首次被取用（快速设置/状态图标）才构造，因此它的写入是**一次性的、有先后**的 |

**docked 对 OSK 唯一活通道 = ⑤ 里那一行 `A11Y_KEY_OSK`（`:307`）。**

### 2.2 该标志的两个消费端（这就是「换环」的地方）

| 消费端 | file:line | docked=on（=FALSE）时的后果 |
|---|---|---|
| phosh「OSK 是否可用」 | `src/osk-manager.c:296-301`（`available = has_name_owner && enabled`） | 变 FALSE ⇒ ①`on_availability_changed()` **发一次** `SetVisible(FALSE)`（`:146-153`）；②电源条/长按 OSK 切换直接失败返回（`src/home.c:390-396` + `:400-406`）⇒ **phosh UI 再也叫不回键盘** |
| stevia「能不能显示」 | `pos-app.c:173-186`（`input_surface_can_show()`）、`:190-207`（`im:active`→`surface-visible` 的 transform 恒写 FALSE）、`:210-233`（`activate` 重现直接 return）、`:236-246`（设置翻转时把可见 OSK 收起） | **焦点路径整体失效**：不能自动弹、不能「重复 activate 重现」、翻转瞬间还会收一次 |

### 2.3 本机特有的第三条常量：`can_show()` 本来就恒 FALSE

- 设备有两个 `ydotoold`（session `1762`、**root `268138`**），uinput 设备 `/dev/input/event7`、`event8`
  （`name = ydotoold virtual device`，lane C 已核 `ID_INPUT_KEYBOARD=1`）；
- phoc 因此 `phoc_seat_has_hw_keyboard()` 恒 TRUE、`zphoc_device_state_v1` 的 KEYBOARD 位恒置位
  （`phoc/src/input-device.c:315-332`、`phoc/src/device-state.c:419-420`；
  设备实测该 global 存在：`wayland-info` 有 `zphoc_device_state_v1 version 2`）；
- stevia 侧 `PosHwTracker` 收到 KEYBOARD ⇒ `has_hw_kb=TRUE`（`pos-hw-tracker.c:44-60`），
  而设备 `mobi.phosh.osk ignore-hw-keyboards = false`（现读）⇒ `get_allow_active()` 返回 **FALSE**（`:189-197`）；
- ⇒ `input_surface_can_show()`（`pos-app.c:173-186`）在本机**恒 FALSE**。

**推论（关键）**：本机 OSK 的显隐**只能**由 D-Bus `sm.puri.OSK0.SetVisible` 驱动
（stevia 侧 `pos-osk-dbus.c:105-113` → `pos-app.c:324-337` 的 `surface-visible ↔ osk_dbus:visible` 双向绑定）。
现场读数支持这一点：`sm.puri.OSK0 Visible = b true`，而 **`elden-ime-focusd` 当前没在跑**
（`ps -eo args | grep [e]lden-ime` 只有 `elden-backlight`/`elden-unblank`；注意 `ps -eo comm` 会截断成
`phosh-osk-stevi`/`elden-ime-focus`，用 comm 判会假阴性）⇒ 这个 `Visible=true` 是更早的某次外部写入留下的状态，
不是「焦点自动弹出」的结果。

### 2.4 于是 Bug B 的可证部分与未证部分

**可证**：docked=on 会让 `available=FALSE`（phosh 侧开关失效 + 一次强制收起）与 `can_show=FALSE`（stevia 侧焦点路径失效）。
这两件事都**只会让 OSK 更难被弹回来**，不会让「下滑收起」本身失效。

**未证（本轮未核）**：用户观察到的「docked 下手指下滑收不起」的运行时分叉。两条候选，都有 file:line：

- **B1（一号候选）状态机失步**：`surface_visible` 有 ≥3 个写入者（`im:active` transform `pos-app.c:190-207`、
  设置翻转 `:236-246`、D-Bus 绑定 `:324-337`），而 `pos_input_surface_set_visible()` 在
  **值未变时直接早退**（`pos-input-surface.c:2667`）。若某次「写 FALSE」发生在折叠动画
  （`:2673-2680`，末帧 `:1275` 才真正 unmap）**未完成**时，`surface_visible` 会是 FALSE 而表面仍然在屏上；
  此后用户下滑 → `set_visible(FALSE)` 命中 `:2667` 早退 ⇒ **看着像「手势没反应」**。
  docked 在这里的作用是**多一个写入者**（`:236-246` 的那次收起 + `osk-manager.c:146-153` 的 SetVisible(FALSE)），
  提高失步概率。
  判别：下滑后读 `Visible`。若为 `b false` 而屏上键盘还在 ⇒ **B1 成立**（状态机失步，与手势无关）。
- **B2 外部再弹**：`focusd` 的 `want_keyboard()`（`patches-userland/zh-ime/elden-ime-focusd.c:203-217`）在
  `osk_visible` 已同步为 false 后，任何带非零光标矩形的 kimpanel 活动（`SetSpotRect`/`Enable(true)`/`ShowPreedit(true)`）
  都会再次 `SetVisible(TRUE)`（200 ms 去抖）。docked 下 `available=FALSE` 只是把 phosh 这一路关掉，focusd 这一路照样能弹。
  判别：下滑后 1 s 内键盘又回来 + `Visible` 变回 `b true` ⇒ **B2 成立**。
  注：focusd 本轮**没在跑**，所以 B2 在本 boot 不活跃；但它曾是本机主路径（PITFALLS #279/#289），排查必须带上。

## 3 最小修法（两枚补丁草案，均在写权内、未编未部署）

### 3.1 `patches-userland/stevia-osk-swipe-r77-20261211/0001-input-surface-hide-on-downward-drag-not-only-velocity.patch`

改一个判定 + 两个回调（不新增 schema 键、不动 `.ui`）：

- `on_swipe_begin()` 记按下点；`on_swipe_update()` 累计**向下最大位移**（慢拖可能中途到最低点再微抬，只看松手点会漏）；
- `on_swipe()` 判据 = `swipe_dy > 2*|swipe_dx|`（仍要求接近竖直）且
  `(velocity_y > MIN_Y_VELOCITY || swipe_dy >= max(40 逻辑 px, 0.12 * 表面高度))`；
- `"touch-only", FALSE` 保持（继承 `stevia-pointer-swipe-20261211`）。

为什么是它：速度门是**鼠标语义与手指语义的唯一冲突点**；改成「位移 + 方向」后，鼠标慢拖与手指快拨走同一判据，
且 OSK 上的竖直拖拽原本没有其他语义（deck/keypad 都不竖直滚动），不会抢走任何操作。

### 3.2 `patches-userland/phosh-osk-swipe-r77-20261211/0001-docked-manager-only-disable-osk-with-hw-keyboard.patch`

`docked-manager.c:306-307` 那两行之间加 6 行：只有 dock **自带键盘**（`hw-flags & PHOSH_MODE_HW_KEYBOARD`，
`mode-manager.c:406-410` 的 `"hw-flags"` 属性；该位只在 laptop/desktop chassis 上置位，`:125-130`）才把
`screen-keyboard-enabled` 写 FALSE，否则写 TRUE。

为什么：本机 `can_dock` 恒 TRUE 且 docked **自动开启**（§2.1 ③④），而 dock 掩码只看指针（`mode-manager.h:56`）
⇒ 一块平板只要 seat 报 pointer 就被判成「桌面」并撤掉屏幕键盘，连 phosh 自己的开关（`home.c:390-396`）一起废掉。
上游自己在 `mode-manager.h:54` 留了 `TODO: Use phoc-device-state for keyboard detection`，方向一致。

**但这枚改的是 docked 的产品语义 ⇒ 需用户裁定后再上机**（另一条候选 B 是改 stevia 的 `can_show` 优先级，
见该目录 README §4；不建议动 `PHOSH_MODE_DOCKED_TABLET_MASK`）。

### 3.3 门（本轮实跑读数）

| 门 | 命令 | 读数 |
|---|---|---|
| 可打（stevia） | `git -C ~/elden-cache/wt/stevia-rebase-20261202 apply --check -v <patch>` | **rc=0** |
| 可打（phosh） | `git -C out/phosh-t120-r73/src apply --check -p1 <patch>` | **rc=0**；阴性对照（故意改坏上下文）**rc=1** |
| 编译（stevia） | `out/osk-swipe-r77/syntax-check.sh <该树 _b-059-rebase> pos-input-surface.c <改后源码>`（取 `compile_commands.json` 的同一套 `-I`/警告旗标做 `-fsyntax-only`，不落盘） | **rc=0，0 warning**；改前源码同为 rc=0/0 warning；故意注入语法错的拷贝 **rc=1**（阴性对照有效） |
| 编译（phosh） | — | **未核**（该树无 `compile_commands.json`，本轮写权也不含其构建目录） |
| 上机 | — | **未做**（补丁未编、未部署；`dd0e9ac3…`/`acfd3d9e…`/`573e57e1…` 三件未动） |

## 4 真机判据：4 组合 × 期望读数

前置（每轮开测前各读一次，用来确认「docked 真的开/关了」）：

```sh
U='setpriv --reuid=1001 --regid=1001 --init-groups env XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus'
$U gsettings get org.gnome.desktop.a11y.applications screen-keyboard-enabled   # docked on ⇒ false
$U gsettings get sm.puri.phoc auto-maximize                                    # docked on ⇒ false
$U busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible    # OSK 显隐（唯一可信读数）
```

| # | 组合 | 动作 | 期望（修好后） | 若不符，指向 |
|---|---|---|---|---|
| A1 | docked **off** × 手指 | 焦点在输入框、OSK 可见；手指按住键盘区**快拨**向下 | `Visible` → `b false`；屏上键盘 300–500 ms 内消失（折叠动画 + exclusive_zone 归 0） | 不消失 ⇒ 不在 `on_swipe`（查 `journalctl --user-unit=mobi.phosh.OSK` 有无 `Swipe not downwards`；无该行 ⇒ 手势没进） |
| A2 | docked **off** × 鼠标 | 左键按住键盘区，向下拖 ≥ 一成高度（≈120 逻辑 px）后松手 | `Visible` → `b false`；键盘消失 | `Visible` 仍 `b true` 且日志有 `Swipe not downwards` ⇒ 速度门（并被 §3.1 补丁覆盖）；`Visible=b false` 但键盘还在 ⇒ **B1 失步** |
| B1 | docked **on** × 手指 | 先 `gsettings get` 确认为 `false`；把 OSK 弄到可见（电源条/快速设置/应用焦点，任一路），再手指快拨向下 | `Visible` → `b false`；键盘消失 | `Visible` 恒 `b true` ⇒ 手势没进（→ 查 phoc/phosh 层） |
| B2 | docked **on** × 鼠标 | 同上，鼠标下拖一成高度 | `Visible` → `b false`；键盘消失 | 同上；若 1 s 内 `Visible` 又变 `b true` ⇒ **B2 外部再弹**（focusd/phosh 谁在写，用 `dbus-monitor --session "interface=sm.puri.OSK0"` 抓 sender） |

逐条附「已收但立刻回来」的二次读数：收起后 **每 1 s 读 5 次** `Visible`；全部 `b false` 才算真收。

**回滚**（三件都是 divert+hold 的裸二进制，回滚 = 换回旧件 + 重启对应服务）：

```sh
# stevia（上一件 733828df…，本仓已有备份）
install -m755 /root/bak-ux-r77/phosh-osk-stevia-733828df /usr/bin/phosh-osk-stevia
setpriv --reuid=1001 --regid=1001 --init-groups env XDG_RUNTIME_DIR=/run/user/1001 \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus systemctl --user restart mobi.phosh.OSK
# phoc：本 boot 无旧件备份（/root/bak-ux-r77 只有 stevia）⇒ 要么把 r77 补丁 git apply -R 重编，
#        要么临时用发行版原件 /usr/bin/phoc.dpkg-dist（1775992 B，rpath 与在役件不同：在役件 839656 B + patchelf $ORIGIN:/opt/elden-phoc-059）
# phosh：/usr/libexec/phosh 无 .dpkg-dist、无 divert ⇒ 回滚必须来自备份件或重编（本轮因此不建议动 phosh）
```
`dpkg-divert` 名：`elden-stevia-059-override`、`elden-phoc-059-override`；`apt-mark hold`：`phosh-osk-stevia`、`phoc`、`phosh`（现读，未被本 lane 改动）。

## 5 未核清单（诚实标注）

1. **鼠标拖拽是否真的发出 `swipe` 信号**（需 `G_MESSAGES_DEBUG=pos-input-surface` 重启 OSK 服务 = 设备写）⇒ §3.1 补丁让该未知不影响结论。
2. **docked=on 时手指下滑的实际分叉点**（B1 状态机失步 vs B2 外部再弹）：需要 §4 的 `Visible` 读数 + `dbus-monitor` 抓 sender。
3. **本 boot 的 docked 是否真的被打开过**：现读 `screen-keyboard-enabled=true`、`auto-maximize=true`、
   `button-layout='appmenu:close'`（= GNOME 默认值，而 docked **off** 会写 `"appmenu:"`，`:301-302`）
   ⇒ docked manager 的写入在本 boot **从未发生**（它惰性构造，见 `shell.c:2155`）。所以§4 前必须先读前置三条，
   否则「docked on」可能只是开关视觉翻转。
4. **phosh 补丁的编译门**（该树无 `compile_commands.json`）。
5. GTK 侧「指针拖拽 → swipe」的实机行为本轮没能用宿主 X 合成输入复现（`Xvfb + xdotool` 在本机 GTK3 下窗口不进 X 树，
   合成本身可控性不足）⇒ 未把宿主实验当证据，已删除脚本，只保留 `out/osk-swipe-r77/syntax-check.sh` 这个编译门。

## 6 可复跑的证据命令

```sh
# (a) seat 能力 + zphoc global（决定 mimicry / can_dock）
setpriv --reuid=1001 --regid=1001 --init-groups env XDG_RUNTIME_DIR=/run/user/1001 \
  WAYLAND_DISPLAY=wayland-0 wayland-info | sed -n "/wl_seat/,/^interface/p"
#   → capabilities: pointer keyboard touch；zphoc_device_state_v1 version 2
# (b) ydotoold 虚拟键盘（决定 PosHwTracker:allow-active）
ps -eo pid,user,args | grep -E "[y]dotoold"       # → 1762(xuqianhui) 268138(root)
# (c) ignore-hw-keyboards（决定 allow-active 是否被豁免）
$U gsettings get mobi.phosh.osk ignore-hw-keyboards    # → false
# (d) docked 现态（三条一起看才判得出）
$U gsettings get org.gnome.desktop.a11y.applications screen-keyboard-enabled  # → true
$U gsettings get sm.puri.phoc auto-maximize                                   # → true
$U gsettings get org.gnome.desktop.wm.preferences button-layout               # → 'appmenu:close'
# (e) Purism schema 缺失（docked 的 is-phone 分支是死路）
gsettings get org.gtk.Settings.Purism is-phone   # → 没有"org.gtk.Settings.Purism"这个架构
# (f) OSK 显隐 + 谁拥有 sm.puri.OSK0
$U busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible   # → b true
$U busctl --user list | grep -i osk
# (g) 三件 sha/尺寸（上机判据必须带这一条，PITFALLS #903）
sha256sum /usr/bin/phosh-osk-stevia /usr/bin/phoc /usr/libexec/phosh
```
