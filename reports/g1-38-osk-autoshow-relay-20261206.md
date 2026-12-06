# G1-38 取证（2026-12-06 第二十七轮 lane e）：OSK **自动弹出**断在 phoc→stevia 的 `activate`，不在客户端

> 一次上机（远程解锁 + 真窗口 + Wayland 协议层取证）把「OSK 为什么不自动弹」从
> 三年的现象级描述推到**协议级定位**：客户端**确实**发了 `zwp_text_input_v3.enable()+commit()`，
> 而 compositor 发给 IM（stevia）的**只有** `deactivate()`——`activate()` 一次都没发。
> 手工 `sm.puri.OSK0.SetVisible(true)` 能立刻画出完整键盘 ⇒ 渲染面正常，断点在 phoc 的 input-method relay。
> 另记两条设备侧事实（都推翻旧笔记）：**远程解锁只有 `systemctl restart greetd` + 注入 Space 才有效**；
> **`/dev/uinput` 现在存在**（`CONFIG_INPUT_UINPUT=m`），`device-ctl tap` 可用。

## 1. 怎么解上锁（这条本身是工具缺陷）

`scripts/device-ctl unlock` 在**真锁屏**上报 `already unlocked`（rc=0）——它只看 `LockedHint`/`ScreenSaver.GetActive`，
而本机 greeter/lockscreen 态这两个恒为「未锁」（`PITFALLS #784` 已记过，但 unlock 没照它改）。

可行路径（本轮实测三步）：

| 步 | 命令 | 读数 |
|---|---|---|
| 1 | `systemctl restart greetd` | 回到锁屏（新会话仍以锁屏起始） |
| 2 | `scripts/device-ctl key space`（ydotool 注入 Space） | **解锁成功**（截图从锁屏 → 应用网格） |
| 3 | `systemctl is-active greetd / phoc / phosh` | `active` / `phoc=1` / `phosh=1`，`systemctl --failed` = 0 |

⇒ 结论：**远程解锁可行**，判据 = 截图（grim）或 `phosh lockscreen` 节点消失，**不是** `LockedHint`。
`device-ctl unlock` 的判据应改成这个（本轮没改工具，先落账；见 §5）。

## 2. 断点取证（协议层，两段原始日志）

**(a) 客户端确实在请求输入法**（`WAYLAND_DEBUG=1 zenity --entry`，GTK3）：

```
-> zwp_text_input_manager_v3#49.get_text_input(new id zwp_text_input_v3#57, wl_seat#3)
-> zwp_text_input_v3#57.enable()
-> zwp_text_input_v3#57.set_content_type(4096, 0)
-> zwp_text_input_v3#57.commit()
```

**(b) IM 侧只收到 deactivate**（stevia 以 `WAYLAND_DEBUG=1` 起在独立 user unit 里，再由 zenity 触发）：

```
-> zwp_input_method_manager_v2#41.get_input_method(wl_seat#44, new id zwp_input_method_v2#48)
zwp_input_method_v2#48.deactivate()
zwp_input_method_v2#48.text_change_cause(0)
zwp_input_method_v2#48.done()
```

`activate()` / `commit_string` / `set_preedit` 全无。stevia 的日志同向：`pos-input-method-DEBUG: handle_deactivate`
（以及 `handle_text_change_cause`、`handle_done`），**没有** `handle_activate`；`Visible` 恒 `false`。

**对照（证明渲染面与 D-Bus 判据都正常）**：
`busctl --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b true` ⇒ `Visible=true` 且截图里
是完整 stevia 键盘（QWERTY + 123 + 🌐 + 回车）；`SetVisible false` ⇒ 收起。同一判据两向都动。

## 3. 断点在哪一侧（候选与判据，下一轮定因）

1. **在役 phoc = 自编 0.59 bundle + 本地补丁**（IME popup `0001–0003`、T98 `0001-input-method-activate-on-press`、
   手势两枚）。基线 phoc 的 `src/input-method-relay.c` 里 `handle_text_input_enable` 是**唯一**由客户端触发的
   `activate_osk()` 入口（T98 README 已引行号 269–292）⇒ 若在役件里这条路径被 IME-popup 补丁改写/提前 return，
   症状正是「只有 deactivate、没有 activate」。
   **判据**：在役件 `phoc` 的源码树（`out/phoc-059-rebase-20261203` 或更新）里 `git log -p -- src/input-method-relay.c`
   ＋ 与基线逐行 diff；以及 `strings /usr/bin/phoc | grep -c 'input-method'` 只作旁证。
2. **`mobi.phosh.osk ignore-hw-keyboards = true` + `ydotoold virtual device`**（我们的注入设备在 `/proc/bus/input/devices`
   里注册成**完整键盘**，`EV_KEY` 全表）⇒ phosh/stevia 侧可能整条抑制 OSK。本轮把该键临时置 `false` **未**生效
   （很可能 phosh 启动时读一次；需会话重启后复测）。**判据**：置 false + 重启 greetd + 复跑本节 (b)，看 `activate` 是否出现。
3. **T98 配套件不全**：T98 README 写明「phoc 件 + stevia `13-ime-activate-on-press.patch` 两件缺一不可」，
   而在役 stevia 件 = 2026-11-29 的 11-05 版补丁集（无 13 号）。这只会让「按下重发 activate」失效，
   **不解释** §2(b) 的「首激活也没有 activate」⇒ 单独不够。

## 4. 现状与净值

- 以上把 G1-38 的「未验四类样本（GTK3/Qt/Alt+Tab/候选窗重叠）」重写成**一条链路段**：
  自动弹出 = `client enable → phoc relay activate → stevia show`，现在三段里**第一段已证通、第三段已证通，
  断在第二段**。这比「需真人做四类样本」可判定得多。
- 未做（下一轮，主机侧即可）：候选 1 的源码 diff；候选 2 的会话重启复测；修 `device-ctl unlock` 判据。

## 5. 设备状态与回退（本轮结束时的现态）

- 会话：`greetd active`、`phoc=1`、`phosh=1`、`systemctl --failed` = 0；OSK unit = `mobi.phosh.OSK` **active**、
  `Visible=false`；临时 debug 用的 `stevia-dbg` 单元已 `stop` + `--collect`；测试窗口（zenity / gnome-text-editor）已关。
- gsettings 已复原：`idle-delay=300`、`lock-enabled=true`、`mobi.phosh.osk ignore-hw-keyboards=true`；
  `ydotool` user 服务已 `start`（`/dev/uinput` 在，`device-ctl type` 可用）。
- 本轮**未改**任何系统件/单位文件/sysctl；只临时 stop/start 了 user 单元与三个 gsettings 键（全部复原）。

## 6. 原始材料

`out/device-ctl/20261206-1008*/`（锁屏→解锁→键盘三态截图）、`/tmp/waydbg-zenity.log`（§2a）、
stevia 的 `journalctl --user -u stevia-dbg`（§2b，`--collect` 单元日志随单元销毁，读数已抄在上面）。
