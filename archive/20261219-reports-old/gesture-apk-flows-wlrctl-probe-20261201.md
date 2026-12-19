# wlrctl 现场取证（2026-12-01）：手势项判据的事实来源变了

背景：把 T36a/T36b（左缘滑动返回）写成机判脚本 `scripts/gesture-apk-flows.sh` 时，
判据初版假设 `wlrctl toplevel app_id <ID> fullscreen` 可用（上游 v0.3 的形状）。
上机只读探测（不注射手势、不动用户的 mpv）证明该假设在**本机现装版本**上不成立。

## 1. 探测命令与原始结果

设备 = U1（`192.168.7.1`），经 `scripts/device-ctl` 转发；探测件 = `/tmp/probe*.sh`（scp 后 `sh`）。

| 探测 | 命令（设备端） | 结果 |
| --- | --- | --- |
| 版本 | `wlrctl -v` | `wlrctl v0.2.2` |
| 子命令面 | `wlrctl`（无参，读 usage） | `Usage: wlrctl [options] [keyboard\|pointer\|toplevel] <action>` |
| 选择器 | `wlrctl toplevel app_id X fullscreen` | `Unknown toplevel action: 'app_id'` ← **v0.2.2 无 `app_id`/`title` 选择器** |
| 逐 action | `wlrctl toplevel {list,close,maximize,fullscreen,activate,app_id,title,at}` | `list/close/maximize/fullscreen/activate` 被接受；`app_id/title/at` = Unknown action |
| 当前窗口面 | `wlrctl toplevel list` | rc=0，**0 行**（此刻 0 个 toplevel） |
| 起靶子（root `setsid foot --title=…`） | `foot` 端 | `err: wayland.c:1668: failed to connect to wayland; no compositor running?` |
| 起靶子（`systemd-run --user …`，D13 报告的成法） | `systemd-run --user` | `Failed to connect to user scope bus via local transport: Operation not permitted` |

Wayland 套接字本身在：`/run/user/1001/wayland-0`（phoc pid=1403，uid=1001，`XDG_RUNTIME_DIR=/run/user/1001`，`DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus`，环境里**无** `WAYLAND_DISPLAY`）。
`setpriv … env WAYLAND_DISPLAY=wayland-0 … wlrctl` 直接跑得到 `Assertion 'state.display' failed` ⇒ 与「phoc 在该 root SSH 会话里不可达」相互印证（见 `PITFALLS`/`.pi/memory/failures-display.md` 线：会话归属与 XDG_RUNTIME_DIR/总线可达性）。

## 2. 对判据的三条硬约束（写进生产代码）

1. **不得依赖 `app_id`/`title` 选择器**：v0.2.2 上它 = `Unknown toplevel action`，
   拿它的输出当「全屏基线」永远读不到 ⇒ 判据恒 `absent` ⇒ 项恒 SKIP（假安全）。
   现装版本上**唯一可用的全屏面** = `wlrctl toplevel list` 的**行内容**（形状 ②），
   以及查询本身回裸状态时的行（形状 ①，留给升级后的 v0.3）。
2. **靶子的唯一 id 必须出现在 `wlrctl toplevel list` 的行里**：v0.2.2 只能按行匹配，
   所以 `--title=<id>`（foot）/`--title=<id>`（mpv）是**判据的一部分**，不是装饰。
3. **`toplevel list` 空 = 判据失效，不是「返回成功」**：0 行既不能证明靶子在、
   也不能证明它消失 ⇒ `windows_has` 对空输入一律判未命中，调用方按 SKIP 处理。

## 3. 结论

- `fullscreen_state()` 改成**形状自适应**（裸状态行 / `(states…)` 行都认，读不出 ⇒ `absent`），
  并且**只用自己 id 那一行的括号段**判全屏，避免 `mpv: fullscreen-test.mp4 (activated)` 这类标题谎报。
- 全屏项的**基线判据主来源改为 `wlrctl toplevel list` 里靶子行的 `(fullscreen…)`**；
  `wlrctl toplevel app_id … fullscreen`（v0.3 才有）降级为「有就用、没有不报错」的补充证据。
- 靶子起不来（Wayland/会话总线不可达）⇒ **SKIP 并打印设备端真实报错**，不注射手势。

## 附：2026-12-01 12:50–13:00 上机实跑（父代理）

| 项 | 结果 | 原因 |
|---|---|---|
| `back-swipe-osk` | **SKIP**（不是 FAIL） | **注入到不了部署中的 lisgd**：`/var/log/lisgd-edge-swipe.log` 首行 `node=/dev/input/event4`，该节点是 `NVTCapacitiveTouchScreen` —— `lisgd-edge-swipe` 启动时**按名字解析一次**并固定绑定；`uinput-touch` 每次都新建一个 evdev 节点 ⇒ 手势永远到不了它。实测旁证：靶子 foot 窗口在列表里、手势命令 `rc=0`、lisgd 日志**零触发行**。 |
| `back-swipe-fullscreen` | SKIP | 设备无 `/usr/local/bin/uinput-mpv`（全屏靶子件未装）；即便装了也会撞上同一条 lisgd 绑定问题 |
| `apk-roundtrip` | 未跑 | `out/apk/` 只有 `spic-v1.4.0.apk`（11 219 447 B > 8 MiB 尺寸门） |

**同轮修掉的真缺陷**（都进仓、selftest 101/101）：
① `target_launch` 的 `sh -c` 没有 `cd /tmp` ⇒ 设备 ssh 的 cwd 是 `/root`，`setpriv` 成普通用户后 foot 起不来
（`failed to change working directory to /root: Permission denied`）—— 表现为「靶子窗口没出现在列表里」的假 SKIP；
② `edge_geom` **完全忽略 transform**，恒发「物理左缘」横向滑动，而本机 transform=90 下视觉左缘 = **物理 B**（沿 y 向内）
⇒ 手势即使能被 lisgd 看到也永远不匹配它的手势表；已按 `visual_left_edge()` 选边 + 沿该边法向滑；
③ lisgd 日志含 NUL 字节，`grep` 只输出「匹配到二进制文件」⇒ 需 `grep -a`（否则前置判断永远读不到节点）。

**结论（对「哪些物理项能自动化」的一票）**：**T36 的两处边缘滑动不能靠注入验证**，除非额外起一个「测试用 lisgd」
（`ELDEN_TOUCH_NODE=<虚拟节点>` + 同一手势表）去验证「手势表+方向映射」这一层；否则这一项只能真手指。

## 附二：`apk-roundtrip` 打通（2026-12-01 13:0x）

**PASS 读数**：
```
[PASS] apk-roundtrip  roundtrip 通：com.elden.roundtrip 装后 pm 逐字命中且包数 138→139，
                      卸后查无且包数回 138（=138）；残留 0（三方列表无该包、/data/data 无该包）
[SKIP] apk-gui        装/卸提示窗在 cell 内：wlrctl 与 AT-SPI 都只覆盖宿主侧（#753 同源）⇒ 本机判不了
```
两个真缺陷（都修了）：
1. `--make-apk` 旧实现手搓 AXML + 假 `classes.dex` ⇒ cell 直接拒：
   `INSTALL_PARSE_FAILED_UNEXPECTED_EXCEPTION: Corrupt XML binary file`。
   改为走 **aapt2 + apksigner**（`~/android-dev/sdk/build-tools/36.0.0`、`android.jar`、`~/.android/debug.keystore`，
   路径都可以用 `APK_TOOLCHAIN_DIR` / `APK_PLATFORM_JAR` / `APK_DEBUG_KEYSTORE` 覆盖）⇒ 8 538 B 的可装包。
2. `SSH_TARGET` 曾把 `user@` 前缀剥掉（`${SSH_TARGET#*@}`），而 `apk_install.py --ssh` 是**直接给 ssh 用**的
   ⇒ 实际执行 `ssh 192.168.7.1`（默认用户 xuqianhui）⇒ `Permission denied`。现在保留 `root@host` 原样。
