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
