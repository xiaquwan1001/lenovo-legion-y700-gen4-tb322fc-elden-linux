# ATL !383 `setOnDismissListener` dismiss 闭环：arm64 设备侧可测性调研 + 最小上机测试方案（2026-12-26）

- 任务：纯离线调研（**零设备访问、零写设备、零外发、未改任何现有文件**；只新建本报告）。
- 起点：`device/reports/device-tests-atl-gtk-misc-20261226.md` §2（rework jar 在 arm64 headless weston 上
  dialog-path PASS；结论里写「`Builder.setOnDismissListener` 的 listener 在用户点 OK/Cancel 后是否回调未证实 ——
  headless weston 无输入注入」）。
- 本报告要回答：① 那段 headless weston 是怎么起的、能不能注入；② arm64 设备上「只放 /tmp、不写系统」的注入面到底有哪些；
  ③ 是「不可能」还是「可行但需新增小工具 / 需用户物理点击」；④ 给一条可执行的最小上机方案与判据。

## 0. 数字结论（先看这张表）

| 路线 | 到得了哪个合成器 | 设备侧要装/改什么 | 状态 | 关键依据 |
|---|---|---|---|---|
| 现状：`weston --backend=headless` + `uinput-touch`/`ydotool`/`wtype`/`wlrctl` | **到不了** | — | **已证（结构不可行）** | headless 后端不接 libinput、无 seat 输入设备；12-22 实测 `wtype` rc=1；`zwp_virtual_keyboard_manager_v1`/`zwlr_virtual_pointer_manager_v1` 是 wlroots(phoc) 的，weston 不实现（r77 §3.1 列出的是 phoc 的全局） |
| **R1** headless weston + **AT-SPI `DoAction`**（带外通道，不经合成器输入） | 不经合成器 | 0（只 `/tmp` 脚本） | **未证实（可行性待一次只读 dump）** | headless 那轮 ATL 报 `Unable to acquire session bus: Could not connect: Permission denied`（`07-…atl.log`）⇒ 没连上 session bus 所以没注册 a11y；把 `DBUS_SESSION_BUS_ADDRESS` 传进去即可测；设备 a11y 总线在役（`phosh/pms/…atspi-*` 2026-12-23 读数、t80 12-03 上机） |
| **R2** 把后端换成 **`weston --backend=vnc`**（或 rdp）+ 宿主侧 VNC 客户端点一下 | weston 自身（VNC 后端把 RFB 指针事件投进自己的 seat） | 0（宿主侧用现成 `vncviewer`+`Xvfb`+`xdotool`，**宿主三件都在**） | **未证实（模块在包内、未上机）** | `libweston-16-0` 在 sid 包里**含 vnc/rdp 后端**（`gaming/archive/…/g3-steam-screenshot-paths-20261029.md` §2 尾 `dpkg-deb -c` 摘要）；不看物理屏、不用 uinput |
| **R3** 后端换成 **`weston --backend=wayland`（nested）** + phoc 侧注入（`uinput-touch`/`wlrctl pointer`/`wtype`） | nested weston 窗在 phoc 会话里，注入打到 phoc 再到 nested weston | 0（工具都在设备上） | **可行（部件均在本机证过，组合未证）** | nested weston 在设备上跑过（gaming 2026-10/12：`--backend=wayland --width=1280 --height=800`）；`--width/--height` 在这台设备证过；phoc 侧注入面（`uinput-touch` / `ydotoold` / `wlrctl` / `wtype`）在 `device/pitfalls/sessions/348…`、`device/archive/2026-12-21-decisions/input-sim-feasibility-r77-20261211.md` 有实测 |
| **R4** **用户在场物理点**（nested weston 或 phoc 会话里开 ATL 窗） | phoc 会话 | 0 | **可行，但占物理屏 + 需用户解锁** | 设备**不是无头的**（DSI-1 1904×3040 + phoc/sh phosh 会话在线） |
| **R5** headless + `weston-test.so`（weston 自己的输入注入插件）+ 新写客户端 | headless | 需新增小工具（且要先有插件） | **判不可行（已证包内无该 `.so`）** | `weston 16.0.0-1` 包内 `.so` 仅 `systemd-notify/lua-shell/kiosk-shell/ivi-shell/desktop-shell`，`libweston-16-0` 是 backend+renderer+xwayland ⇒ **无 `weston-test.so`** |
| **判「listener 被回调」本身** | 任意 | **需一个 instrumented `api-impl.jar`**（宿主侧 `dx` 打包，`Dialog.dismiss` 的 Runnable 里 2 行 println） | 必须（现 jar 无任何回调期读数） | `Dialog.java:143-157`（`dismiss()` 只 `System.out.println("dismissing the Dialog " + this)`，回调处**无日志**）；`JsResult` 已 first-wins（`JsResult.java` 注释）⇒ 回调副作用被吞，无行为差异可判 |

**一句话**：「headless weston 无输入注入」这句话本身对（headless 后端确实没有输入设备），但它**不等于**「只能人手」——
不写系统、只在 `/tmp` 的前提下还有 **R1（带外 AT-SPI）/ R2（vnc 后端的 RFB 指针）/ R3（nested weston + phoc 注入）** 三条路；
其中 R1 最省（不抢屏、不动物理会话），R2 次之（不看物理屏、但走网络端口），R3/R4 会占物理屏。

## 1. 现状复核：12-26 那次 headless 运行到底长什么样（只看现存证据，未上机）

设备侧脚本：`device/reports/artifacts/device-tests-atl-gtk-misc-20261226/device-run-atl-mr383-v2.sh`（已读全文）：

```sh
runuser -u "$U" -- env XDG_RUNTIME_DIR=/tmp/atl-rt WAYLAND_DISPLAY=atl-test \
    timeout -k 5 160 weston --backend=headless --socket=atl-test --log=$OUT/weston.log &
# ATL 侧（注意 env 只给了 PATH/XDG_RUNTIME_DIR/WAYLAND_DISPLAY/HOME/TMPDIR/ANDROID_APP_DATA_DIR/
#        WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS/ATL_UGLY_ENABLE_WEBVIEW/GSK_RENDERER/LD_LIBRARY_PATH）
runuser -u "$U" -- timeout -k 10 110 env -u DISPLAY PATH=… … "$PREFIX/bin/android-translation-layer" "$APK"
```

`07-atl-rework-mr383-weston.log`（weston 16.0.2）可读事实：
- `Command line: weston --backend=headless --socket=atl-test --log=…`，`Starting with no config file.` ⇒ **无 weston.ini、无 `--width/--height`**；
  输出只有一枚 `Output 'headless' enabled with head(s) headless`；加载了 `headless-backend.so` + `desktop-shell.so`（并拉起 `weston-desktop-shell`/`weston-keyboard`）；
  **全程没有任何输入设备/libinput 行**（headless 后端只建 output，不建 seat 输入源）。
- `07-atl-rework-mr383-atl.log` 可读事实：ATL 是 **GTK4** 客户端（`GSK_RENDERER=cairo`、`Gtk-WARNING`、`Gsk` 系），
  仍有 `- onWindowFocusChanged - yay! (hasFocus: true)`（L117-118）⇒ 合成器**给了键盘焦点**，但那只是焦点，不是可点击的输入源；
  关窗路径上出现 `showing the Dialog android.app.AlertDialog@37d0b48`（L138）→ `- onCreate - Dialog!`（L139）→
  `ATL script dialog: timed out waiting for the JsResult to be handled`（L140，30 s 未点击）。
- 同一份 log 开头：`(android-translation-layer:…): Gtk-WARNING **: Unable to acquire session bus: Could not connect: Permission denied`
  ⇒ **那次 ATL 进程没连上 session bus**（脚本 env 没给 `DBUS_SESSION_BUS_ADDRESS`，`XDG_RUNTIME_DIR` 又指到 `/tmp/atl-rt`）⇒
  GTK4 的 AT-SPI 桥没有注册点，a11y 面在那一轮是「关着」的（**这是 R1 的关键前置，不是不存在的证明**）。
- `atl/runtime/reports/atl-arm64-accelerace-real-apk-20261222.md` §3 记：headless 下 `wtype` 实测 **rc=1**（无 `zwp_virtual_keyboard_manager_v1`）。

## 2. 设备侧已有工具盘点（仓库内可查的读数，未再上机复核）

| 工具/通道 | 作用面 | 落点/路径 | 证据 |
|---|---|---|---|
| `uinput-touch`（`phosh/scripts/tools/uinput-touch.c`，设备在役 `/usr/local/bin/uinput-touch`） | `/dev/uinput` 造 `INPUT_PROP_DIRECT`+`ABS_MT_*` 虚拟触屏 → **libinput** → **phoc**（`wayland-0`） | 只影响 phoc 会话；`tap X Y` 受 `VS_W/VS_H` 与 output transform 影响，小目标不可靠（#608/#769、#849、#895） | `348…`、`849…`、`608…`、r77 §1 |
| `ydotoold`/`ydotool`（`device-ctl key/type`） | uinput 假键盘+鼠标 → phoc；**造 `ID_INPUT_KEYBOARD`**（污染「有无硬件键盘」判定） | socket `$RUN_DIR/.ydotool_socket`（device-ctl 口径） | `348…`、r77 §1.3 |
| `wtype` | `zwp_virtual_keyboard_manager_v1`（wlroots/phoc 全局，**非 libinput**） | 只在 phoc 会话有效；headless weston rc=1 | r77 §3.1；12-22 报告 §3 |
| `wlrctl`（`device-ctl windows/assert-window`） | `zwlr_foreign_toplevel_manager_v1`（phoc） | **只看得到 phoc 的 toplevel**；私有 `atl-test` socket 里的窗看不见；`wlrctl pointer` 有 #846「落点恒 (0,0)」负面记录 vs r77 E6 未跑 ⇒ **未证** | `device-ctl:526-546`、#846、r77 §2.2/§6 |
| `grim` | phoc screencopy | 对 weston **结构不可能**（weston 不实现 `wlr_screencopy`/`ext_image_copy_capture`） | `g3-steam-screenshot-paths-20261029.md` §0 #3 |
| AT-SPI（`phosh/ux/scripts/atspi-probe.py` + `sh` 包装；`device-ctl a11y-dump/a11y-act/a11y-click`） | **带外**（session bus + a11y bus），与合成器无关 | `--list` 只读、无白名单；`--apply` **白名单只放 `phosh`/`phosh-osk-stevia`**（第三方 app 会 rc=3） | `atspi-probe.py:240-330`；t80 12-03 上机；#861 |
| `weston` 16.0.2 | 设备上 `/usr/bin/weston`；模块目录 `/usr/lib/aarch64-linux-gnu/libweston-16/`（**本轮未上机 ls，用 sid 包内容作依据**） | 包内含 `drm/headless/wayland/x11/rdp/vnc/pipewire` 后端 + gl/vulkan renderer + `xwayland.so`；**无 `weston-test.so`、无 `screenshooter.so`** | `g3-steam-screenshot-paths-20261029.md` §2 尾 |
| X11 注入（`xdotool`/XTEST） | 需 X server；**phoc r119 是 `-Dxwayland=disabled`**（会话内无原生 Xwayland） | 设备上可另起 standalone `Xwayland :1`（gaming 2026-12-18 实测）；与本次 ATL 无关（ATL 走 Wayland） | `gaming/steam-x86/docs/STEAM-PROTON.md` §0 |

宿主侧（本机，本轮实测 `which`/`dpkg -l`）：`vncviewer`、`xvncviewer`、`remmina`、`Xvfb`、`xdotool`、`libvncclient.so.1` **全在**；
`vncdotool` 无（python 模块未装）。⇒ R2 的宿主侧不需要装任何新包。

## 3. 三种「不写系统」注入路径的可行性判定

### 3.1 R1：AT-SPI `DoAction`（**首选，不抢物理屏、不要坐标**）

- AT-SPI 是**带外 D-Bus 通道**：ATL 进程只要连上 session bus（`unix:path=/run/user/1001/bus`），GTK4 就会把自己注册到
  a11y 总线；`atspi-probe.py list --app android-translation-layer` 就能读到树 —— **与合成器无关**，
  所以 headless weston 里那枚对话框窗同样在树里。12-26 那轮是 env 没给 bus 地址所以没注册（§1 末）。
- 能做什么：读树（含 `role/name/actions/extents`）→ 若 `OK`/`Cancel` 节点 `actions` 列非 `-`（如 `click`/`点击`），
  发 `DoAction(0)` 即等于点了一次按钮（t80 12-03 在 phosh 上实测 DoAction 真能驱动 UI）；没动作就退 R2/R3。
- 已知边界（**未证实项**）：
  - GTK4 **列表行**是 `group`、`action` 列为 `-`（#799 / t80）；**GTK4 `GtkButton` 是否带 `click` 动作，在本仓没有读数** ——
    ATL 的 `AlertDialog` 按钮是 `android.widget.Button`（`AlertDialog.java:31-37` 用 `Button(themeless)` + `widget` 指针），
    底层是不是 `GtkButton`/带不带 a11y 动作 **必须靠一次 `a11y-dump` 现场判**。
  - `extents` 只在「满屏窗口」时等于屏幕坐标（#861）；GTK4 子节点 `x/y` 为 0 ⇒ **不要走 extents+tap，走 DoAction 或 R2/R3**。
  - 仓内 `--apply` 白名单只放 `phosh` 系（`atspi-probe.py:248-250`）⇒ 打 ATL 需 `/tmp` 侧小脚本（或另立项改白名单，**本任务不作决定**）。

### 3.2 R2：`weston --backend=vnc` + 宿主 VNC 客户端（**不看物理屏、设备零新件**）

- `libweston-16-0` 含 `vnc-backend.so`（包内容依据，**需上机 `ls` 复核**）。`weston --backend=vnc --width=W --height=H`
  自己就是「无物理屏但有输出 + 有输入」的合成器：RFB 的指针事件被后端投进 weston seat（指针/键盘），
  与 headless 的差别只在「后端有没有输入源」，ATL 侧不需要任何改动。
- 宿主侧全现成：`ssh -L 5900:127.0.0.1:5900 root@192.168.7.1` + `Xvfb :99` + `vncviewer` + `xdotool`（都不新装）。
- 未证实项：vnc 后端在 Debian 这一版是否默认要求 TLS（新 weston 有 `--disable-transport-layer-security` 一类开关）、
  后端是否真的挂在 `127.0.0.1`/全接口（**用 `ssh -L` 兜住，不要直连设备端口**）、vnc 后端是否接受指针（按其上游实现应可，**未上机**）。

### 3.3 R3：nested weston（`--backend=wayland`）+ phoc 侧注入（**占物理屏，但部件全在本机证过**）

- 设备上跑过：`weston --backend=wayland --socket=wl-g3 --xwayland --width=1280 --height=800 --idle-time=0`
  （`gaming/steam-x86/scripts/steam/steam-arm64.sh:31`、`gaming/steam-x86/evidence/tablet-20261218/steam-logs/launcher-gui.log:6`）⇒ `--width/--height` 在这台设备可用。
- 注入面在 phoc（`wayland-0`）上：`uinput-touch`（触摸）/`ydotool`（指针+键）/`wlrctl pointer`（未证）—— 打到 nested weston 窗户上，
  nested weston 再转成 `wl_pointer`/`wl_touch` 给 ATL。
- 三个已知风险（都要写进报告边界）：
  1. **weston 16 wayland 后端焦点 enter 崩溃**（`wl_array_copy → notify_keyboard_focus_in → libweston-16` rc=139，`STEAM-PROTON.md` §0.3）；
  2. **坐标标定**（#849 `tap` 逻辑坐标；#895 镜像争议；#848/#861 extents≠屏幕坐标）⇒ 必须用**客户端侧读数**标定
     （ATL 加 `WAYLAND_DEBUG=1`，看 `wl_pointer#N.enter(…, x, y)` / `wl_pointer.button` 落点）；
  3. **占物理屏 + 需会话已解锁、屏未熄**（r77 §3.2 有 `dpms`/`bl_power` 读数口径）。

### 3.4 R4：用户在场物理点击（**设备不是无头的**）

设备有 DSI-1（1904×3040，scale 3，逻辑 1013×634）+ phoc + phosh 会话在线（`gaming/archive/…`、r77 E1 读数）。
所以「headless」只是**上轮为了不抢屏而选的运行方式**，不是设备属性。若走这条，用户只需做三件事（详见 §5）。

### 3.5 顺带否掉的路

- `uinput`/`ydotool`/`wtype`/`wlrctl` 打到 headless weston：**到不了**（§0 第一行）。
- `weston-test.so`（weston 测试套件注入协议）：**设备包里没有**（§0 R5）。
- 让宿主 `xdotool` 去点设备：**设备没有 Xwayland**（phoc 编成 `-Dxwayland=disabled`）⇒ XTEST 面在 phoc 会话里不存在（可另起 standalone Xwayland，但不服务 ATL Wayland 窗）。

## 4. 最小上机测试方案（脚本级步骤 / 判据 / 恢复边界）

> 边界纪律（沿用 12-26 那轮写法）：全部设备命令走 `device/scripts/device-lock.sh`；设备上只写 `/tmp`（含 `/tmp/atl-*` 与 `/tmp` 侧脚本），
> **不装包、不改系统文件、不写分区/GPT/boot、不动 `/opt/atl-arm64` 以外的系统路径**；外发/推分支/评论本方案一律不做。
> `api-impl.jar` 若换成 probe 版，必须在 meta 里绑 sha 并在收尾恢复 stock（`f5f765df…`）并读回校验。

### 4.0 步 0（只读探针，~2 min，任何写之前先跑）

```sh
timeout -k 5 90 device/scripts/device-lock.sh ssh root@192.168.7.1 '
  echo "--- weston 后端模块 ---"; ls -la /usr/lib/aarch64-linux-gnu/libweston-16/ | sed "s/^/  /"
  echo "--- 关键件在不在 ---"; command -v weston wtype ydotool wlrctl grim uinput-touch xdotool python3 gdbus
  echo "--- 现态进程（无残留）---"; ps -eo comm | grep -cx weston; ps -eo comm | grep -cx android-translation
  echo "--- 会话/总线 ---"; ls -l /run/user/1001/wayland-0 /run/user/1001/bus 2>&1; loginctl list-sessions --no-legend
  echo "--- 屏/锁 ---"; cat /sys/class/drm/card0-DSI-1/enabled /sys/class/drm/card0-DSI-1/dpms 2>&1
  echo "--- a11y 总线在役 ---"; runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 \
      DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus busctl --user list 2>&1 | grep -i -E "a11y|org.a11y.Bus"
'
```

判据（三条全绿才进 4.1）：`command -v weston wtype wlrctl grim python3` 有输出；`weston=0, atl=0`；
`org.a11y.Bus` 在 `busctl --user list` 里；`ls …/libweston-16/` 输出里记下 **有没有 `vnc-backend.so` / `rdp-backend.so` / `headless-backend.so` / `wayland-backend.so`**（决定 R2/R3/R1 顺序）。

### 4.1 步 1（R1，首选，零新件 / 不抢屏）：headless weston + AT-SPI

设备侧脚本（POSIX sh，整文件 `scp` 到 `/tmp` 再 `sh`；只改 12-26 脚本两处：**ATL env 补 session bus**、**weston 显式给 `--width/--height`**）：

```sh
# /tmp/device-run-atl-a11y.sh  （骨架同 device-run-atl-mr383-v2.sh，差异处 ★）
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/tmp/atl-rt WAYLAND_DISPLAY=atl-test \
    timeout -k 5 200 weston --backend=headless --socket=atl-test --width=1024 --height=640 --log=$OUT/weston.log &
# …等 /tmp/atl-rt/atl-test 出现（同原脚本 25 次轮询）…
runuser -u xuqianhui1001 -- timeout -k 10 150 env -u DISPLAY \
    XDG_RUNTIME_DIR=/tmp/atl-rt WAYLAND_DISPLAY=atl-test \
    ★ DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus \
    HOME=$H TMPDIR=$TMPD ANDROID_APP_DATA_DIR=$APP \
    WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1 GSK_RENDERER=cairo \
    LD_LIBRARY_PATH=/opt/atl-arm64/lib/aarch64-linux-gnu:/opt/atl-arm64/lib/art:/opt/atl-arm64/lib \
    "$PREFIX/bin/android-translation-layer" "$APK" > "$OUT/atl.log" 2>&1 &
# ATL 起后等 35~45 s（要让 log 出现 "showing the Dialog"），再读树：
python3 /tmp/atspi-probe.py list --app android-translation-layer > $OUT/a11y-tree.txt 2>&1
python3 /tmp/atspi-probe.py list --app android-translation-layer --actions-only > $OUT/a11y-actions.txt 2>&1
```

判据（**先只读，不发动作**）：
- 正向：`$OUT/a11y-tree.txt` 里有 app `android-translation-layer` 的 node，且出现 `role=window name=asafonov.org`
  （与 x86 那次 `xdotool search --name '^asafonov.org$'` 同名）与两个按钮节点（`OK`/`Cancel`）；
- 可行性判定：`a11y-actions.txt` 非空 ⇒ 走 4.1b；空 ⇒ **R1 只当「窗口存在/尺寸」判据，转 4.2（R2）**；
- 阴性对照：同一时刻 `$OUT/atl.log` 必须没有 `Unable to acquire session bus` 且 `dismissing the Dialog`=0（还没点）。

**4.1b（仅当有动作时）**：用 `/tmp` 侧最小脚本对该 `OK` 节点发 `DoAction(0)`（复用 `atspi-probe.py` 的调用形状，
但**不**走仓内白名单；这一条不改仓内文件）。发完看 `atl.log`：
- 期望：`dismissing the Dialog`（`Dialog.java:144` 的 println，**1~2 行**，与 x86 run3 一致）；
- 若同时装的是带异步等待的树（r132+ 家族），还有第二次 `making an AlertDialog$Builder` / `showing the Dialog`（x86 run3 先例，间隔 ≤16 s）；
- 全程 `NoSuchMethodError`/`JNI DETECTED ERROR`/`Fatal signal`/`SIGABRT`/`SIGSEGV` 计数保持 0。

### 4.2 步 2（R2，若步 1 无动作；不看物理屏）：`--backend=vnc` + 宿主点一下

设备侧（`/tmp` 脚本，同上骨架；把 weston 换成 vnc 后端）：

```sh
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/tmp/atl-rt WAYLAND_DISPLAY=atl-test \
    timeout -k 5 240 weston --backend=vnc --socket=atl-test --width=1024 --height=640 --idle-time=0 \
      --port=5900 --log=$OUT/weston.log &        # 若日记报未知选项/TLS，再按报错调（如 --disable-transport-layer-security）
```

宿主侧（本机，不新装）：

```sh
ssh -N -L 5900:127.0.0.1:5900 root@192.168.7.1 &            # 只经隧道，别直连设备端口
Xvfb :99 -screen 0 1200x800x24 & DISPLAY=:99 vncviewer 127.0.0.1:5900 &
# ATL 侧加 WAYLAND_DEBUG=1 取落点读数（标定用）：
#   env … WAYLAND_DEBUG=1 … android-translation-layer … 2> $OUT/wayland-debug.log
DISPLAY=:99 xdotool mousemove <X> <Y> click 1                # 每点一次看 atl.log 是否出现 dismissing the Dialog
```

标定法（不靠人眼、不靠猜）：点一次 → 在 `wayland-debug.log` 里读 `wl_pointer#N.enter(serial, surface, x, y)` 与
`wl_pointer#N.button(serial, time, 272/274, state)` 的 **surface 局部坐标**，与「对话框窗在 VNC 帧缓冲里的位置」做一次仿射标定
（#861/#849 的教训：**先证坐标系再证功能**）。对话框窗位置可从 `wl_surface@N.attach` 的 buffer 尺寸 +
weston desktop-shell 的摆位（headless/nested 下通常居中或 (0,0)）推出，亦可直接做「网格轻扫点」：
在对话框下沿区域按 20 px 步进点，每点后 `grep -c 'dismissing the Dialog' $OUT/atl.log` 一变为 1 即停（步进扫描最坏几百次，~1 min）。

判据：`dismissing the Dialog` ≥1 且 `NoSuchMethodError` 等 0；没有出现 ⇒ 记录读数（`wl_pointer` 有没有 `enter`/`button`），
区分「没到合成器」vs「到了但没落在按钮上」（这不是「不可行」，是标定问题）。

恢复边界：`kill` 掉宿主 `Xvfb`/`vncviewer`/`ssh -L`；设备侧 `kill` weston/ATL（12-26 脚本自己 `timeout` 收尾）；
`/tmp/atl-*`、`/tmp/device-run-*.sh`、`/tmp/atspi-probe.py` 全删；无持久状态。

### 4.3 步 3（R3，若 vnc 后端不在包内或 TLS 走不通）：nested weston + phoc 侧注入

设备侧（**会占物理屏**，先确认 `dpms=On` 与会话解锁；命令沿用 gaming 的 proven 形状）：

```sh
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 \
    timeout -k 5 240 weston --backend=wayland --socket=atl-test --width=1013 --height=634 --idle-time=0 --log=$OUT/weston.log &
# ATL：WAYLAND_DISPLAY=atl-test（XDG_RUNTIME_DIR 同一个 /run/user/1001），其余 env 同 4.1，另加 WAYLAND_DEBUG=1
# 注入（phoc 侧）：device-ctl tap <逻辑坐标>  或  wlrctl pointer move <x> <y> && wlrctl pointer click left
```

判据同上；额外读数：weston.log 里不得出现 `wl_array_copy` 崩溃（见 §3.3 风险 1），若 rc=139 记「wayland 后端不可用」转 R4。

### 4.4 步 4（**必做**，任何一条点击路走通后）：判「listener 真的被回调」

现 jar **没有任何回调期读数**（`Dialog.java:143-157` 只在 `dismiss()` 开头打 `dismissing the Dialog`；
回调 `onDismissListener.onDismiss(Dialog.this)` 无日志；`JsResult` 已 first-wins ⇒ 再多点一次也看不出差别）。
要把它变成可判读数，**只需一个宿主侧重打的 probe jar**（复用 12-26 造 rework jar 的 host x86 `dx` 流程，见
`device/reports/device-tests-atl-gtk-misc-20261226.md` §2.1 的表）：

- 在 `src/api-impl/android/app/AlertDialog.java` 的 `Builder.setOnDismissListener` 里加：
  `System.out.println("Builder.setOnDismissListener -> dialog=" + dialog + " listener=" + onDismissListener);`
- 在 `src/api-impl/android/app/Dialog.java` 的 `dismiss()` 那个 `postDelayed` Runnable 里（`nativeClose` 前/后各一行）：
  `System.out.println("dismiss runnable: onDismissListener=" + onDismissListener);` 与
  `System.out.println("onDismissListener.onDismiss returned");`

预期读数（就是 !383 的直接证据，**目前完全缺失**）：
1. 弹窗阶段：`Builder.setOnDismissListener -> dialog=android.app.AlertDialog@… listener=org.asafonov.accelerace.MyWebChromeClient$…@…`
   ⇒ **listener 非空且已挂到该 Dialog 实例**；
2. 点击后 10 ms 内：`dismiss runnable: onDismissListener=…$…@…`（非 null）+ `onDismissListener.onDismiss returned`
   ⇒ **dismiss 时回调真的被调用并返回**。
3. 若 2 里出现 `onDismissListener=null` ⇒ 直接抓到一个真 bug（!383 转发没生效），这是本次调研最想要能判红能判绿的读数。

边界：probe jar 只用于这次读数，**不投上游、不进 MR 描述**；收尾恢复 stock `f5f765df…` 并读回校验 sha。

### 4.5 收尾（无论走哪条路）

- 恢复：`api-impl.jar` sha 回 `f5f765df9c46a773ca70b9cdc6253c6f2540b6b0724ab040d45bc965b6ad8057`（若换过 probe 版）；
  删 `/tmp/atl-run-*`、`/tmp/device-run-*.sh`、`/tmp/atspi-probe.py`、`/tmp/a11y-*.py`；
- 只读复核：`ps -eo comm | grep -cx weston` = 0、`ps -eo comm | grep -cx android-translation` = 0、`/tmp` 无 `atl|api-impl|mr383|probe` 残留；
- 证据落 `device/reports/artifacts/…/`（`weston.log`/`atl.log`/`a11y-tree.txt`/`a11y-actions.txt`/`wayland-debug.log`/`meta`）。

## 5. 如果只能靠用户在场物理点击：设备不是无头的，用户要做这三件事

- **设备不是无头**：物理屏 DSI-1（1904×3040、scale 3、逻辑 1013×634）+ phoc + phosh 会话都在线；「headless」只是上轮脚本为了**不抢屏**而选的
  `--backend=headless`。⇒ 任何时候改成 4.3（nested weston）或直接把 ATL 跑在 `wayland-0` 上，窗口就出现在用户面前。
  前提读数：`/sys/class/drm/card0-DSI-1/dpms` 为 `On` 且会话未锁（熄屏/锁屏时注入与出帧类判据都会假阴性，#827）。
- 用户需做：① **点亮屏 + 解锁会话**（agent 的 `device-ctl unlock` 口径不可靠，见其 usage 警告）；② 允许 agent 占屏 60~180 s
  （窗口上会出现一个 `asafonov.org` 的 Android 样式对话框，标题即 URL）；③ **用触屏点 `OK` 或 `Cancel` 按钮**一次；
  ④ 其余全自动（agent 读 `atl.log` 的 `dismissing the Dialog`；若要判 listener 回调，同样需要 4.4 的 probe jar）。
- 若用户不在场：不要等，先走 4.1（R1，不抢屏）；R1 无动作再 4.2（R2，也不抢屏）；R3/R4 只在拿到「屏可用」读数后才做。

## 6. 已证实 / 未证实（诚实边界）

**已证实（仓库内证据可核）**
1. 12-26 那轮的 headless weston 是 `weston --backend=headless --socket=atl-test`、无 config、无 `--width/--height`，weston 16.0.2；日志里**没有任何输入设备/seat 行**（`07-…weston.log`）。
2. 那次 ATL 进程**没连上 session bus**（`Unable to acquire session bus … Permission denied`，`07-…atl.log`）⇒ a11y 面当时根本没开，不能当作「a11y 不可行」。
3. headless 下 `wtype` 实测 rc=1；`uinput-touch`/`ydotool` 只对 `libinput` 的 phoc 会话有效（`phosh/scripts/tools/uinput-touch.c`、#348/#608/#849/#895、r77 §1）。
4. `weston 16.0.0-1` + `libweston-16-0` 包内：**有 vnc/rdp/wayland/headless/x11 后端，无 `weston-test.so`、无 `screenshooter.so`**（`g3-steam-screenshot-paths-20261029.md` §2 尾 `dpkg-deb -c` 摘要）。
5. nested weston（`--backend=wayland --width --height`）在这台设备上跑过；phoc r119 **无 Xwayland**（gaming 2026-12-18）。
6. 宿主侧 `vncviewer`/`xvncviewer`/`Xvfb`/`xdotool`/`libvncclient.so.1` 都在（本轮 `which`/`dpkg -l`）。
7. ATL `Dialog.dismiss()` 的调用点与回调处**无日志**；`JsResult` first-wins ⇒ 现在**没有任何运行时读数**能区分「listener 被回调」和「listener 压根没挂上」（`Dialog.java:143-157`、`JsResult.java`）。
8. 12-26 那轮判据里 `setOnDismissListener` 字样=0 是 rework 删 println 的必然结果，**不是**「回调没发生」的证据。

**未证实（需上机读数才能定）**
1. ATL（GTK4）的 `AlertDialog` 按钮在 AT-SPI 树里**有没有 `click` 动作**（决定 R1 能否一步闭环）；ATL 连上 session bus 后 a11y 树是否正确暴露 `asafonov.org` 窗。
2. 设备 `/usr/lib/aarch64-linux-gnu/libweston-16/` 是否有 `vnc-backend.so`；其端口绑定/TLS 默认值；vnc 后端的 RFB 指针是否真投进 ATL 窗口（R2）。
3. nested weston + phoc 侧注入（R3）在 16.0.2 焦点 enter 路径是否崩溃（`wl_array_copy` rc=139，历史只在旋转场景见）。
4. `wlrctl pointer` 到底能不能用（#846 说不能、r77 E6 未跑）；`device-ctl tap` 的 `t==90/t==270` 镜像分支哪支对（r77 §7-② 明写互斥未解）。
5. `setOnDismissListener` 的 listener 在 dismiss 后真的被回调 —— **本报告只给出判法（§4.4 probe jar），仍未上机**。
6. headless/vnc 后端默认输出尺寸（本轮未取现场读数；方案里已改成显式 `--width=1024 --height=640`）。

## 7. 建议的执行顺序（派工用）

1. **步 0**（§4.0 只读探针）→ 拿到 `libweston-16/` 清单 + a11y 总线读数。
2. **R1**（§4.1）：headless + 补 `DBUS_SESSION_BUS_ADDRESS` → `a11y-dump --app android-translation-layer`（只读）；
   有动作 → `/tmp` 侧 DoAction 点 `OK`（判 `dismissing the Dialog`）。
3. 无动作 → **R2**（§4.2）：`--backend=vnc` + `ssh -L` + `Xvfb`/`vncviewer`/`xdotool`，`WAYLAND_DEBUG=1` 标定落点。
4. 两条都不通 → **R3**（§4.3，占屏）或 **R4**（请用户点，§5）。
5. 任一通 → **§4.4 probe jar** 拿 `onDismissListener` 非空 + `onDismissListener.onDismiss returned` 两个读数，才算把
   `device/reports/device-tests-atl-gtk-misc-20261226.md` §6.1 的未证实项清掉。

## 8. 引用（本轮只读证据）

- `device/reports/device-tests-atl-gtk-misc-20261226.md` §2/§6；`device/reports/artifacts/device-tests-atl-gtk-misc-20261226/{device-run-atl-mr383-v2.sh,07-atl-rework-mr383-weston.log,07-atl-rework-mr383-atl.log,01-probe-readonly.txt}`
- `atl/runtime/reports/atl-arm64-accelerace-real-apk-20261222.md` §3/§4；`atl/runtime/reports/researcher-atl-accelerace-gaps-20261222.md` §0/§1.3
- `device/pitfalls/sessions/{348,608,846,849,861,895}*`；`phosh/pitfalls/sessions/594-*`
- `device/archive/2026-12-21-decisions/input-sim-feasibility-r77-20261211.md` §1/§2/§3/§6/§7
- `phosh/archive/20261219-reports-old/t80-atspi-pilot-20261203.md`
- `gaming/steam-x86/docs/STEAM-PROTON.md` §0；`gaming/archive/20261219-reports-old/g3-steam-screenshot-paths-20261029.md` §0/§2
- `phosh/scripts/tools/uinput-touch.c`、`phosh/ux/scripts/atspi-probe.py`、`device/scripts/device-ctl`（`tap`/`windows`/`a11y-*`/`AS_USER`）
- ATL 源快照（宿主 `device/out/atl-webview-dialogs-20261221/src/.../`）：`android/app/Dialog.java:143-157`、`android/webkit/JsResult.java`、`android/webkit/WebView.java:321-361`；
  `atl/external/atl-arm64/baseline-r127/src/api-impl/android/app/AlertDialog.java:39-50`
