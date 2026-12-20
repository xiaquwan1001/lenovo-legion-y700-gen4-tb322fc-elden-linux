# #932 宿主 uinput 虚拟触屏**到不了** droidloom 的 Android（宿主 UI 照旧有反应 ⇒ 自动机会假绿）

**背景（2026-12-14，T134 ⑤「触控手势」单变量做脚本化时撞上）**：想把「触摸手势」这条单变量自动化，
按 atouch 技能（内核 uinput 虚拟触屏）在宿主造一台多点触摸屏 → 由 phoc/libinput 收 → 交给 droidloom →
Android 应用。**实测这条链在 Android 那一跳断了**，而宿主自己的 UI 一切正常，因此只看宿主截图/宿主日志会判成「手势成功」。

**读数（同一时刻、同一份已装 droidloom，2026-12-14 19:0x–19:1x）**

| 检验 | 命令 | 读数 |
|---|---|---|
| 虚拟触屏是否被内核/libinput 认 | `libinput debug-events --device /dev/input/eventN` | `DEVICE_ADDED elden-host-touch … cap:t ntouches 10` + 完整 `TOUCH_DOWN/TOUCH_MOTION/TOUCH_UP` |
| 宿主的**客户端**是否收到（phosh 自己就是客户端） | 用同一设备 swipe/tap | 解锁锁屏、开 phosh 设置、长按出上下文菜单 —— **都成功** |
| Android 是否收到 | 按住 5 s 期间 `adb shell dumpsys input \| grep TouchStatesByDisplay` | **`<no displays touched>`** |
| Android 是否收到（点按版） | tap Android Settings 的 `Storage` 行后 `dumpsys window \| grep mCurrentFocus` | **仍是 `/.Settings`**（adb 注入同一坐标则跳到 `SubSettings`） |
| 换成鼠标（uinput `REL_X/REL_Y` + `BTN_LEFT`）点同一处 | 同上 | **也不动** |

**结论（判据口径）**

- droidloom 的 Android 输入走 **presenter → InputFlinger 的 targeted input socket**（`docs/architecture.md`
  「The presenter writes directly to InputFlinger over a dedicated nonblocking socket」；cell 里没有触摸 evdev，
  见 `/dev/contracts/runtime-layout-v1.md`「The synthetic Host Keyboard and targeted input protocol do not use evdev nodes」），
  **不是**“合成器把触摸直接塞给 Android”。宿主侧新建的虚拟设备只到达合成器与**同一合成器的客户端**这一层；
  到 Android 那一跳需要 droidloom presenter 认这条路（本机实测没通，机制未定位到代码行，按读数记录）。
- ⇒ **纪律：判「Android 收到了触摸」只能用 Android 侧判据**（`dumpsys input` 的 `TouchStatesByDisplay`、
  `dumpsys window` 的 `mCurrentFocus`、或 cell 侧截图变化），**不许用宿主截图/宿主 UI 有反应来推断**。
  同族：`#753`（`adb screencap` 验宿主键盘 = 假绿）、`#761`（`adb input tap` 不给宿主键盘焦点 = 假阴性）。
- ⇒ **能脚本化的触摸注入点 = cell 内 `adb shell input`**（InputFlinger 注入，应用收到真实 MotionEvent；
  用来做「输入派发」这一层单变量是有效的，非空性判据 = 定向点按必须换 `mCurrentFocus`）。
  它**不经过**内核触摸驱动 ⇒ 不能说它等价于「真手指触摸」。
- 与 `#760`（虚拟触屏能点不触手势）合起来的纪律：**合成触屏只适合「点按/聚焦」这一档，且落点要按接收方
  自己的判据核；手势/多指类验收必须真手指**（或按本条改用 cell 内注入并如实标注层次）。

**为什么这次差点误判**：宿主 `grim` 截图里 Android Settings 窗口是真的（droidloom 合成输出），
而触摸没到 Android 时**宿主画面也一帧不变**（因为 Android 没动）——看起来像「手势被忽略」，很容易写成「功能坏了」；
反过来如果碰巧点到宿主自己的窗口，宿主会动，又会被写成「手势有效」。

**指针**：`scripts/t134-reset-repro.sh`（`touch` 模式，非空性 = focus 变化）· `reports/t134-reset-repro-20261214.md` §7 ·
`scripts/host-touch-play.py`（本轮写的宿主注入件，保留为「点按/聚焦」档工具）· 同族 `#753`/`#755`/`#760`/`#761`
