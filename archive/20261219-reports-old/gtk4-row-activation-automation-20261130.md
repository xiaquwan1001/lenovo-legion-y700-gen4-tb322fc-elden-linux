# GTK4 列表行激活自动化：指针点击与键盘导航都能过，`uinput-touch` 与 `ydotool click` 不能

- 日期：2026-11-30 17:0x–18:0x（设备窗）
- 工单：**L**（设备实测，有边界：只写本报告 + `scripts/gtk4-row-probe.sh`，不 commit、不改设备配置、不装包）
- 对象：`PITFALLS #799`（注入触摸点不中 GTK4 `GtkListBox` 行）与 `TASKS/next/T76.md` ③（"点太快只高亮不切换"）
- 设备：TB322FC / elden，Debian 13，`gnome-control-center 1:48.4`，GTK 4.18，phosh 0.59，
  输出 `DSI-1` 1904x3040 **Transform 90 / Scale 3**（grim 帧 = 物理 3040x1902，logical 1013x634）
- 结论一句话：**#799 的"列表行不能用注入验收"只对触摸注入成立**。真指针点击（自建 uinput 指针的
  `BTN_LEFT`）与键盘导航（`wtype` 方向键 + Enter）**各 5/5 都能激活侧栏行并切页**；而 `ydotool click`
  在本机是**静默空操作**（rc=0 但不发任何按键事件），`ydotool mousemove --absolute` 在本机
  等价于**相对移动**。⇒ 行激活现在可以给机器判据（`scripts/gtk4-row-probe.sh`，rc + 像素判据）。

---

## 1. 方法与判据（先说判据，避免"看到没反应就说应用坏了"）

| 判据 | 定义 | 标定值 |
|---|---|---|
| **页面是否切换** | grim 帧 `x=1000..3000, y=200..400`（页面标题带）归一化 MAE | 同页 = **0.00000**（逐字节相同）；不同页 = **0.016 ~ 0.113** |
| **行是否被 hover** | 侧栏列 `x=600` 上行中心像素颜色 | 普通 `(46,46,50)`；选中 `(67,67,71)`；hover `(61,61,64)`；选中+hover `(73,73,77)` |
| **行是否被激活** | 点击/Enter 后页面切换（上面第一行）+ 该行颜色变 `73` | — |
| **屏幕是否 dim（会污染颜色判据）** | 侧栏行底色整体 ×0.87（普通 `40,40,44`、选中 `62,62,66`） | dim 时先注入输入叫醒再复核 |

正负对照（本轮实测，用于标定判据本身）：

- **阴性**：同一页连续两帧 → 差异 **0 像素**（`/tmp/w_a.png` vs `/tmp/w_b.png`，PNG 字节都相同）。
  所以"帧一样"是真结论，不是抓帧失败。
- **阳性**：`健康 ↔ 键盘` 两页 → MAE 0.016；`色彩管理 ↔ 打印机` → MAE 0.113；`→ 声音` 0.0039–0.0051。

## 2. 环境准备（工单给的命令有两处会失败，已修正）

```sh
bash scripts/device-ctl unlock            # → "already unlocked"（见 §2.1 的坑：这个结论是假的）
bash scripts/device-ctl ps gnome-control-c
bash scripts/device-ctl windows          # → org.gnome.Settings: 设置
```

### 2.1 `device-ctl unlock` 在 greeter 态会误报 "already unlocked"（★父代理复核后已查明边界并加诊断）

`LockedHint=no`，但屏幕实际是 **phosh greeter / 锁屏**（`grim` 出来是"16:50 + 向上滑动以解锁"）。
判据冲突：`gdbus org.gnome.ScreenSaver.GetActive` 在 greeter 会话里连不上（`无法连接：权限不够`），
`loginctl` 侧 `LockedHint=no` ⇒ 现有的 `lock_state()` 只能判 `no`。**本轮没有改 `device-ctl`**（不在工单范围），
只在报告里记账：解锁仍以"能否看到 cc 内容"为准，`ydotool key 57`（Space）能把 greeter 叫过去。


#### ★2.1.1 父代理复核（2026-11-30 18:2x）：这不是 logind 的 bug，而是本机桌面跑在 greeter 会话里

实测证据（`scripts/device-ctl ssh 'loginctl …'`）：

```
$ loginctl list-sessions --no-legend
  4405 1001 xuqianhui1001 seat0 1059334 greeter  tty7 yes -
$ loginctl show-seat seat0 -p ActiveSession      → ActiveSession=4405
$ loginctl show-session 4405 -p Class -p LockedHint -p State
Class=greeter   LockedHint=no   State=active
```

而此刻屏幕是**正常桌面**（`grim` 出的是 app grid，窗口可点）。⇒ 本机 phosh 桌面就跑在 `CLASS=greeter` 的会话里，
**不能用 Class 判锁屏**；`LockedHint` 在锁屏/未锁屏下都给 `no`；`org.gnome.ScreenSaver.GetActive` 在锁屏(greeter 前台)时报
「无法连接：权限不够」、解锁后正常返回 `(false,)`。
结论：**当前没有单一可信信号**，`unlock` 的「already unlocked」在 greeter 态是错的，**别把它当判据**。

处置（本轮已落）：
- `scripts/device-ctl` 新增 **`lock-state`**：打印 `state=<yes|no|unknown>` + 原始 `LockedHint` / `ActClass`，供人/agent 判断；
  `unlock` 的 usage 里明写这条边界与「不确定时用 `lock-state`」。
- 需要硬判据时用语义面：锁屏上有「向上滑动以解锁」节点 ⇒ `device-ctl a11y-dump --grep 解锁`（解锁态实测 0 命中）。
- 真 PIN/人脸仍按 T79 裁决留人工。

### 2.2 起 cc 必须带桌面身份（工单给的那条会直接退出）

```sh
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 \
  gnome-control-center &
# → Running gnome-control-center is only supported under GNOME and Unity, exiting
```

正确配方（从 phosh 子进程的 `/proc/<pid>/environ` 抄 `XDG_CURRENT_DESKTOP`，再补会话总线）：

```sh
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus XDG_CURRENT_DESKTOP=Phosh:GNOME \
  gnome-control-center >/tmp/cc.out 2>&1 &
# → ps -eo comm | grep -cx gnome-control-c = 1；wlrctl toplevel list = org.gnome.Settings: 设置
```

### 2.3 `wlrctl toplevel close` 在 phoc 上无效

```sh
wlrctl toplevel close "设置"   # → rc=1，窗口不动（连试 3 次），toplevel 仍在
```
收尾只能用 `kill -TERM <我起的 cc pid>`（本轮只杀 17:02 由我起的 1064906，没动别人的进程）。

### 2.4 本轮的会话抖动（会影响长序列，但不算被测对象的结论）

17:15 前后与 17:26 前后各出现一次 1–2 分钟的 **"failed to create display / Wayland connection failed"**
（grim/wtype/wlrctl 全部连不上，随后自愈）；期间还有别的 lane 在同一台设备上跑 AT-SPI
（`journalctl` 里 `impl_GetActions: assertion 'ATK_IS_ACTION (user_data)' failed` 刷屏）与
`scripts/device-ctl` 并发改写（`bash -n` 通过但执行时曾报 `行 920: 未预期的记号 ";;"`）。
⇒ 脚本里所有设备动作都带重试；复现验收请在**安静窗口**跑。

## 3. 路线 1：`ydotool` 指针 / 键盘注入——本机有两个硬缺陷（新事实）

### 3.1 `ydotool mousemove --absolute` 不是绝对定位

```sh
./scripts/device-ctl ssh '<as_user> cat /proc/bus/input/devices | grep -A9 "ydotoold virtual device"'
# N: Name="ydotoold virtual device" … H: Handlers=sysrq rfkill kbd mouse1 event7
# B: PROP=0
# B: EV=7            ← 只有 SYN|KEY|REL，**没有 EV_ABS**
# B: REL=147
```

```sh
timeout 4 libinput debug-events &     # root
<as_user> ydotool mousemove --absolute -x 1000 -y 1000
#  event7   POINTER_MOTION   2000.00/2000.00 (+1000.00/+1000.00)   ← 被当成**相对** 1000 px
```

⇒ 工单里"`ydotool mousemove --absolute -x <换算值>`"这条路在本机**不成立**：没有可换算的绝对坐标系，
`PITFALLS #348` 的 `x*65535/1904` 公式在本机不适用（那条是别的机型/版本口径）。

### 3.2 `ydotool click` 是**静默空操作**（本轮最重要的新坑）

```sh
timeout 5 libinput debug-events > /tmp/lie.txt &
<as_user> ydotool click 0x00        # rc=0，stdout 打印 "0 110"
<as_user> ydotool click -r 3 0x00   # rc=0，打印 3 组
<as_user> ydotool key 28:1 28:0     # rc=0
grep -E 'POINTER_BUTTON|KEYBOARD_KEY' /tmp/lie.txt
#  event7   KEYBOARD_KEY   *** (-1) pressed
#  event7   KEYBOARD_KEY   *** (-1) released
#  ← **一条 POINTER_BUTTON 都没有**；`key 28` 也是未知名键码 *** (-1)
```

排除"守护进程陈旧"：另起一个 `ydotoold --socket-path=/tmp/yd.sock`（同一个 1.0.4 二进制）后
同样只有 `KEYBOARD_KEY *** (-1)`、无 `POINTER_BUTTON`（新设备 `event9`）。包版本一致
（`dpkg.log`: `1.0.4-2~bpo13+1` 2026-11-24 安装；两个 daemon 分别 11-29/11-30 起）。

对照：**自己写 uinput 指针**（`/tmp/uiclick`，源码内嵌进探针脚本）→ libinput 立刻认对：

```
-event9   DEVICE_ADDED     elden-virtual-pointer  seat0 default group8  cap:p left scroll-nat
 event9   POINTER_BUTTON   +0.598s  BTN_LEFT (272) pressed, seat count: 1
 event9   POINTER_BUTTON   +0.678s  BTN_LEFT (272) released, seat count: 0
```

⇒ **`#761` / `#799` 里"`ydotool click 0x00` 可用"的旁证在本机不再成立**；凡是"点了没反应"的实验，
先按本节确认点击真的发了 `POINTER_BUTTON`，否则结论就是假阴性。

### 3.3 相对移动的放大倍数不是常数 ⇒ 必须闭环定位

同样"从 (0,0) 往下走 257 logical px"，实测落点差很多：

| 走法 | 相对位移 | 实际落点 | 等效增益 |
|---|---|---|---|
| 26 次 `mousemove -- 0 20`（间隔 0.18 s） | 520 | 侧栏行 y≈771 px（logical 257） | ≈0.49 |
| 1 次 `mousemove -- 0 510` | 510 | 没落到该行（多次试验都偏） | 明显更小 |
| 20 次 `-- 0 20` | 400 | y≈771 px | ≈0.64 |
| 29 次 `-- 0 20` | 580 | y≈1071 px | ≈0.55 |

⇒ **不要写"像素→绝对值"公式**；探针脚本用**闭环**：先在固定竖直栅格上找 hover 命中的行，
再按 ±40 rel 的小步纠偏到目标行（`servo_steps` / `corrections` 会打印出来）。

### 3.4 键盘：Tab 进不了侧栏，但方向键 + Enter 能激活行

```sh
wlrctl toplevel focus "设置"        # phoc 上 rc=1（activate/focus 都不生效）
<as_user> wtype -k Tab   ×12        # 侧栏橙色焦点环像素数恒为 0；内容区焦点环在动
<as_user> wtype -M shift -k Tab ×4  # 帧完全不变
```

⇒ 用 Tab/Shift+Tab **在内容页里绕**，16 次没把焦点移进侧栏（内容页可聚焦控件多，不排除更多次能进）。
但**一旦列表有焦点**，方向键与 Enter 都工作：

| 操作 | 侧栏选中带 | 页面标题 | 说明 |
|---|---|---|---|
| 指针点 `键盘` 行 | `995-1128`（键盘） | 键盘 | 拿列表焦点（顺带切页，无害） |
| `Down` | `1133-1266`（色彩管理） | **仍是「键盘」** | **这就是 T76③ 的"只高亮不切换"** |
| `Down` | `1271-1404`（打印机） | 仍是「键盘」 | 同上 |
| `Return` | `1271-1404` | **打印机** | 行激活成功，焦点环画在「打印机」行上 |

⚠️ 副作用实录（已回滚）：在焦点还在**内容页**时按 `Return`，把 `org.gnome.mutter
workspaces-only-on-primary` 从 `true` 改成 `false`（截图帧 `/tmp/r3s.png` 里单选项从"仅主显示器"跳到
"所有显示器"）。已 `gsettings set … true` 复原并复核 = `true`。**键盘路线必须先确认焦点在侧栏再按 Enter。**

## 4. 路线 2（本工单第 3 条）：键盘导航 —— 各 5 次结果

前置：先点一行拿列表焦点（见 §3.4 的例外说明），再 `Up×30` 把侧栏滚到顶、`Down` 到目标行、`Return`。

| 试验 | 操作 | 侧栏选中带 | 页面标题带签名 | 判定 |
|---|---|---|---|---|
| 1-a | `Up`+`Return` | 1133-1266 色彩管理 | = refA | **切页 ✓** |
| 1-b | `Down`+`Return` | 1271-1404 打印机 | = refB | **切页 ✓** |
| 2-a/b … 5-a/b | 同上 | 同上 | 同上（5 组的 dA/dB 全为 0.00/28.80 对齐） | **5/5 + 5/5 ✓** |

原始帧：`/tmp/kx{1..5}-{a,b}.png`（本轮设备 /tmp，收尾已清理）；脚本化的复跑见 §6。

## 5. 路线 3（本工单第 4 条）：指针点击 —— 各 5 次结果

做法：`ydotool mousemove` 归零 + 20 px/档步进，hover 到目标行 → 用**自建 uinput 指针**发一次
`BTN_LEFT` press/release → 2 s 后抓帧判页面。

| 试验 | 目标行（grim 像素） | servo 步数 | 点击后该行颜色 | 页面 | 判定 |
|---|---|---|---|---|---|
| 1 | 771（健康） | 20 | 73（选中+hover） | 健康 | ✓ |
| 1 | 1071（键盘） | 29 | 73 | 键盘 | ✓ |
| 2 | 771 / 1071 | 20 / 29 | 73 / 73 | 健康 / 键盘 | ✓ / ✓ |
| 3 | 771 / 1071 | 20 / 29 | 73 / 73 | 健康 / 键盘 | ✓ / ✓ |
| 4 | 771 / 1071 | 20 / 29 | 73 / 73 | 健康 / 键盘 | ✓ / ✓ |
| 5 | 771 / 1071 | 20 / 29 | 73 / 73 | 健康 / 键盘 | ✓ / ✓ |

页面判定：10 帧对两个参考帧的标题带 MAE 分别是 `0.00 / 4.02`（或 `0.00 / 28.80`），**逐组对齐、零例外**。
原始帧：`/tmp/pd{1..5}-{a,b}.png`。

**与 #799 的差别**：`#799` 用的是 `uinput-touch`（触摸）。触摸是
`INPUT_PROP_DIRECT` 设备，phoc 走 `wl_pointer` 之外的 touch 路径；本轮证明**换成真指针（`wl_pointer` +
`BTN_LEFT`）就能激活行**，所以 #799 的现象是**注入手段的缺陷**，不是 GTK4 行"不可注入"。

## 6. 交付：`scripts/gtk4-row-probe.sh`（可重复执行，给退码）

```sh
bash scripts/gtk4-row-probe.sh --list-rows                        # 打印行序（离线）
bash scripts/gtk4-row-probe.sh --row 声音                          # 指针路线
bash scripts/gtk4-row-probe.sh --row 声音 --route keyboard         # 键盘路线
bash scripts/gtk4-row-probe.sh --row-y 771                         # 直接给像素行（布局变了时兜底）
bash scripts/gtk4-row-probe.sh --row 声音 --repeat 5               # 重复验收
```

- 输入 = 行名（或像素行）+ 路线；输出 = `page_switch=ok|fail`、`page_mae=`、`servo_steps=`、`bands/row_centers=`、
  截图目录（`out/gtk4-row-probe/<ts>/{t*-focus.png,t*-after.png,dev.sh,uiclick.c,device.log}`）。
- 退码：**0 = 切页成功**，1 = 失败，2 = 用法错，**3 = 前置条件不满足/无法判定**（不盲点）。
- 关键实现点（都是本轮实测逼出来的）：
  1. **行中心不做静态表**：先在固定竖直栅格 `120,250,…,1810` 上找被 hover 的行（栅格法不依赖"相对位移
     放大倍数"），再按 ±40 rel 小步闭环纠偏到目标行 —— 实测侧栏会**增删行**（本轮中途多出 `Wi-Fi` 行），
     静态 y 表必然打偏。
  2. 点击用**内嵌 C 源码现编**的 uinput 指针（`gcc -O2 -o /tmp/gtk4-row-uiclick`），因为 `ydotool click`
     是空操作（§3.2）。
  3. **点击必须在所有指针移动之后**：点击工具销毁 uinput 设备后，实测后续 `ydotool mousemove` 不再生效。
  4. 每帧前 `wtype -M shift -m shift` 保屏不 dim（`ydotool` 的相对移动不重置 phosh idle，`wtype` 会）。
  5. 判据在宿主侧算（python3-PIL 裁标题带算 MAE），阈值 `MAE_THRESHOLD=0.003`（标定见 §1）。

端到端验证（本轮）：

```sh
bash scripts/gtk4-row-probe.sh --row 声音 --route pointer --repeat 1
# row_centers= 250 380 640 770 900 1030 1160 1290 1550 1680 1810
# servo_steps=10 target_y=900 hovered_y=900 corrections=3
# t1 page_mae=0.00394
# page_switch=ok        ← 截图确认页面 = 「声音」

bash scripts/gtk4-row-probe.sh --row 声音 --route keyboard --repeat 1
# focus_row_y=250 focus_k=4 / keyboard_index=4
# t1 page_mae=0.00507
# page_switch=ok        ← 截图确认页面 = 「声音」，焦点环在「声音」行
```

## 7. 对 `#799` 与 `T76③` 的处置建议

### 7.1 `PITFALLS #799` —— 结论收窄，判据升级

- **保留**：`uinput-touch`（触摸）不能激活 `GtkListBox` 行；触摸路径的验收仍需真人。
- **新增**：**真指针点击可以**（5/5）、**键盘方向键+Enter 可以**（5/5）。所以原文"列表行激活不能用注入验收"
  应改成"**不能用触摸注入验收；用真指针或键盘可以，且有机器判据**"。
- 同时新增两条同族事实（建议单独立条目，编号让给主代理）：`ydotool click` 静默空操作、
  `ydotool mousemove --absolute` 实为相对移动（EV=7 无 EV_ABS）。
- 处置：`#799` 正文加一行指向本报告与 `scripts/gtk4-row-probe.sh`；`#761`/`#348` 各加一句
  "本机（elden，2026-11-30）实测不成立，先按 §3.1/§3.2 复核"。

### 7.2 `T76③`（"点太快只高亮不切换"）—— 从"未实测"升级为"机器可测"

- 机制已在设备上**复现**：方向键把选中高亮从「键盘」移到「色彩管理」「打印机」，**页面一直不动**；
  只有 `Return`（= release/activate）才切页。这与 `gtklistbox.c` 的 press→active_row、release→select+activate
  一致；"只高亮不切换"在指针上等价于"press 后 move 超 8 px 阈值 / 在别处 release"。
- 建议把 T76③ 的验收改成两条机器判据（都可脚本化）：
  1. **正例**：`gtk4-row-probe.sh --row <行> --repeat 5` ⇒ 5/5 `page_switch=ok`；
  2. **负例**（复现丢切换）：`Down` 连续两次不按 `Return` ⇒ 帧里选中带移动、标题带 MAE ≈ 0
     （本轮 h2/h3 两帧就是这条，MAE 与同页基线同为 0）。
- 残余人工：**触摸（真手指）**的"点太快"仍只能真人验；100/250/500 ms 三档时间量化也仍需真人节奏
  （注入指针是瞬时点击，无法模拟手指的 dwell/抖动）。

## 8. 设备状态与清理（本轮）

- 起过：我自己的 cc 实例（17:02 起，pid 1064906）→ 收尾 `kill -TERM` 关闭（`wlrctl toplevel close` 在 phoc 无效，§2.3）；
  `wlrctl toplevel list` 收尾为空。
- 回滚：`org.gnome.mutter workspaces-only-on-primary` 曾被我的 `Return` 改成 `false` → 已复原 `true`（复核通过）。
- 设备 /tmp：删掉本轮所有脚本/截图/临时 uinput 工具；`/tmp/yd.sock` 那个临时 `ydotoold`（诊断用）已 kill。
- **未**：装包、改 gsettings 之外的系统配置、改 `scripts/device-ctl`、git commit。
- 报告期内的并发干扰已记在 §2.4。

---

## 7. ★父代理独立复核（2026-11-30 18:0x）：结论成立，但探针有两处**假阴性**，已修

复核方式 = 自己起 cc（用本文件 §2.2 的配方）并跑 `scripts/gtk4-row-probe.sh`，含阴性对照。

| 复跑 | 结果 |
|---|---|
| `--row 声音`（当时已在声音页） | `page_switch=**fail**`，`page_mae=0.00000` —— **像素确实没变，但页面本来就是声音页**（截图确认） |
| `--row 显示器` | `ok`（`row_centers` 命中 770，`servo corrections=3`） |
| `--row 蓝牙 --route keyboard` | `page_switch=**fail**`，但截图确认**已切到蓝牙页** ⇒ 判据区失效 |

**两处假阴性的根因（都已修在脚本里）**：

1. **判据区不含标题**：原 `crop((1000,200,3000,400))`（grim px）实际取的是内容区上部空白，标题在 `y≈152..197`。
   ⇒ 真切换也只有 0 差异。改为整个内容区 `CROP=1550,120,3000,1850`（env 可覆盖），并在注释里写明标定。
2. **目标页 = 当前页**：前后像素天然相同 ⇒ 必然 fail。改为先点一个**不同的行**做「预热」（`PRIME_INDEX`，目标为 0 时用 1），
   保证 `t*-focus` 与目标页不同；`PRIME_INDEX=` 可关。

**修后复核（同一台机、同一会话）**：

| 复跑 | 结果 |
|---|---|
| `--row 蓝牙`（指针） | `ok`，`page_mae=0.06126`，`prime_index=0` |
| 再跑一次 `--row 蓝牙`（已在蓝牙页） | `ok`（预热生效），`0.06126` |
| `--row 显示器 --route keyboard` | `ok`，`page_mae=0.01494` |
| 阴性对照 `MAE_THRESHOLD=0.9 --row 电源` | **fail**（`page_mae=0.03915` 未达 0.9）⇒ 判据会红 |
| 阴性对照 `--row 不存在的行123` | 脚本拒绝（行名不在表里，rc=2） |

⇒ 结论不变（触摸不行 / 指针与键盘行），但**探针的判别力是被阴性对照证过的**，不是「永远 ok」。
本复核不改变 §1–§6 的任何测量，只补两处判据修正与 5 条复跑记录。

---

## ★工单 Q 追加（2026-11-30 18:19–18:41）：连点间隔实测 —— 真指针 60/100/250/500 ms 25/25 不丢第二下，>8 px 拖动才丢

- 新脚本：**`scripts/gtk4-row-tap-interval.sh`**（`--row-a/--row-b/--interval-ms/--repeat`，另有 `--control-drag`
  阳性对照）；新报告：**`archive/20261219-reports-old/gtk4-row-tap-interval-20261130.md`**（判据、25 次逐次原值、局限都在那里）。
- 注入手段换成**自建 uinput 绝对指针**（仿 usb-tablet：`EV_ABS ABS_X/ABS_Y` + `BTN_LEFT`）：
  本机实测**落点确定性**（同一 abs 值重复落同一行带），因此两下点击的间隔可以做准
  （`actual_ms` 与请求值差 ≤1 ms）。这是对本文 §3.3「相对移动放大倍数漂移 ⇒ 必须闭环」的补充：
  闭环仍用于**定位**，但**计时**靠绝对指针，不再需要"先扫再点"的折衷。
- 判据仍用本文 §1 的内容区 MAE（`CROP=1550,120,3000,1850`，阈值 0.003），三态：
  后帧 vs「单独点 B 一次」(`ok_b`) / vs「单独点 A 一次」(`ok_a`) / 都不匹配 (`neither`)；
  另加三张参照帧 `ref_w`（预热行页，证明每次起始状态）、`ref_a`（A 选中 + 指针在 B）、`ref_b`（B 选中+hover）。

结果（A=显示器 idx3 / B=声音 idx4，各档 5 次；原始 `out/gtk4-row-tap-interval/raw-20261130/iv*.log`）：

| 档 | 次数 | 结果 | 后帧 vs ref_b（MAE） | 后帧 vs ref_a（MAE） |
|---|---|---|---|---|
| 100 ms | 5 | **ok_b ×5** | 0.00000 | 0.04812 |
| 250 ms | 5 | **ok_b ×5** | 0.00000 | 0.04812 |
| 500 ms | 5 | **ok_b ×5** | 0.00000 | 0.04812 |
| 60 ms（`--interval-ms 0/20` 的实际下限） | 10 | **ok_b ×10** | 0.00000 | 0.04812 |
| **阳性对照**（第二下 = 按下后移 ≈165 px 再抬） | 1 | **ok_a**（`mae_a=0.00000`） | 0.04812 | 0.00000 |

- ⇒ ① **真指针不丢连点**（最快能测的 60 ms 也不丢）；② 100–500 ms 内**没有边界**；
  ③ 与本文 §4 的机制**一致**：丢激活的条件不是"间隔"，而是 **release 时点不在同一行 / 按下期间移动超
  `gtk-dnd-drag-threshold`=8 px**（阳性对照稳定复现丢，且帧逐像素等于"停在 A"）。
  也就是说，用户在触摸上看到的"点太快只高亮不切换"，机制上是**触摸 dwell 期间的位移/抬点漂移**把
  点击手势 stop 掉，不是连点速率被丢弃。
- 对 T76③ 的处置：本文 §7.2 提的两条机器判据之外，再加一条**可复现的丢激活负例**
  （`--control-drag`），并明确"速率不是变量"。**残余人工不变**：真手指 dwell/抖动（`#760`）、
  宿主 OSK layer（`#755`）、以及"只高亮"的确切视觉（`:active` 闪 / `:hover` 残留 / 未换页的 `:selected`）
  仍只能真人验。
- 设备状态：本轮 11 次脚本运行（含 2 次脚本早期版本报错 rc=2 的运行）各起一个 cc，收尾各自 `kill -TERM` 关闭（11/11 `cc_after_kill=0`），另 1 次复用已有 cc 的复跑证明脚本**不杀别人的 cc**（`cc_started=0`）；`pgrep -c -x gnome-control-c`=0、
  `/tmp/gtk4-row-*`=0、`grep -c elden-virtual /proc/bus/input/devices`=0；未装包、未改 gsettings、未 commit。
