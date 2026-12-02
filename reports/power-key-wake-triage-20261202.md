# 「按电源键无法唤醒/点亮屏幕」分层否证报告（2026-12-02）

> **状态：部分复现（失败态复现，触发动作由用户完成，本轮无人在旁按物理键）。**
> 设备此刻就处在「熄屏」态（`dpms=Off`、`bl_power=4`），本轮在**不按物理键**的前提下证明：
> ① 点亮链路本身是好的（一个 D-Bus 请求就能亮）；② 熄屏后**四种输入注入都不能点亮**（键盘/触摸/指针）；
> ③ phosh 0.59 源码里**根本没有**「按电源键→唤醒」这段逻辑；④ 唯一在补这块的本地件 `elden-unblank` 是**一次性的**（本次 boot 只成功过一次）。
> 因此「用户按了键 → 屏不亮」这条**因果链已在代码+日志两级闭合**，但没有一次「用户按物理键时我在看 journal」的现场取证（见 §8 不可判清单）。

---

## 0. 一句话结论

**旧根因（`zwlr_output_power_v1` 每屏只许一个请求者 ⇒ phosh 拿死 proxy）已不在本机运行路径上；现在的根因是
「phosh 0.59 官方件把『点亮』这件事交给了并不存在的调用者」**：
`on_power_button_pressed()` 在**按下**时什么都不做，注释明写 "Press already unblanks since presence status changes due to key press"，
而 phosh 里**没有任何代码**在「用户活动/presence 变 AVAILABLE」时调 `SetActive(false)`（GNOME 侧这份代码在 gnome-shell 的
`screenShield.js`，phosh 没有等价物）。于是熄屏后：按电源键 = 无请求；点亮只能靠外部 `org.gnome.ScreenSaver.SetActive(false)`。
本机唯一的那个外部调用者 `elden-unblank`（今天 21:23 才部署）订阅的 `AddUserActiveWatch` 是**一次性**的
（phosh `idle-manager.c` 在 `resumed` 后 `watch_remove()`），**烧掉一次之后再也不触发** ⇒ 用户看到的就是「第一次能亮，之后怎么按都不亮」。

## 1. 真因候选排序（含排除项）

| # | 候选 | 判定 | 决定性证据（详见 §4） |
|---|---|---|---|
| 1 | **phosh 层：电源键按下不产生唤醒请求**（0.59 官方件；0.46 同代码，见 §4.4） | **命中（主因）** | phosh v0.59.0 `src/screen-saver-manager.c:206-216` 注释+无操作；全树 grep 无 `AddUserActiveWatch` 消费端、`wakeup-outputs` 无发射者 |
| 2 | **本地补偿件 `elden-unblank` 单次失效** | **命中（直接成因，可最小修复）** | `journalctl -b \| grep elden-unblank` 全 boot **只有 1 行** `watch 11 fired`（21:24:31）；phosh `src/idle-manager.c:118-133` 在 resumed 后 `watch_remove` |
| 3 | 内核/面板层（DRM/DPU/DSI/背光不认请求） | **排除** | `SetActive(false)` → `dpms=On`+`bl_power=0`+phoc `Modesetting` 秒级成功；每次按键点亮都有对应 modeset 与 `msm_dsi … timing` 行；dmesg 无 DSI/DPU 错误（只有 0.37 s 的一条 device-link 提示） |
| 4 | 挂起/唤醒层（s2idle/deep、PSCI） | **排除** | 本次 boot `PM: suspend` 条目数 = **0**（从未挂起过）；`mem_sleep = [s2idle] deep`；`systemd-inhibit --list` 里 phosh 持 `handle-power-key block` |
| 5 | 协议层旧根因（`zwlr_output_power_v1` 死 proxy） | **本机不复现（但机制仍在库里，留存风险 R1）** | `droidloom-wayl` 进程数 = **0**；`dpkg -V phoc phosh` 无输出（官方件未被本地补丁动过）；phosh 的 OFF/ON 请求都能打到 phoc（双向都有 modeset 行） |

---

## 2. 方法与纪律

- 全部设备访问走 `scripts/device-ctl ssh '...'`（内部持 device lock，`LOCK_WAIT=900`），单次 <60 s，全部 `timeout -k`。
- **只读** 为主；唯一两次写动作是 **UI 层**：`org.gnome.ScreenSaver.SetActive(false/true)` 与键/触摸注入（`device-ctl key/tap`）——
  均可回退，且本轮结束已把屏幕恢复到「熄屏」基线（`dpms=Off`、`bl_power=4`、ScreenSaver `GetActive=true`，21:41:29 phoc `Turning off`）。
- **未做**：不 kill 用户进程、不 restart greetd/phoc/phosh、不写 `/etc` `/usr`、不改 greetd `config.toml`（因此拿不到 phosh/phoc 的 `g_debug`，见 §8）、不重编、不发 MR、不 commit。
- 源码比对用的是官方 tag 浅克隆（主机侧 `/tmp`）：
  `git clone --depth 1 --branch v0.59.0 https://gitlab.gnome.org/World/Phosh/phosh.git`（`d587ead`）、`…/phoc.git`（`caebbe4`）；
  另取 `v0.46.0` 的 `src/screen-saver-manager.c` 做**同函数比对**（`curl … /raw/v0.46.0/…`）。

---

## 3. 现状快照（L0，2026-12-02 21:32–21:41 CST）

```console
$ scripts/device-ctl ssh 'uname -r; cat /sys/power/mem_sleep; cat /sys/power/state; …'
7.3.6-debug-vk189-suspend-ga6726a2def8f
[s2idle] deep
freeze mem
/sys/class/backlight/aw99706-backlight/brightness=1024
/sys/class/backlight/aw99706-backlight/bl_power=4          # 4 = FB_BLANK_POWERDOWN（亮屏应为 0）
/sys/class/backlight/aw99706-backlight/max_brightness=4095
/sys/class/drm/card0-DSI-1/dpms=Off
/sys/class/drm/card0-DSI-1/enabled=disabled
/sys/class/drm/card0-DSI-1/status=connected
```

进程（`ps -eo comm | grep -cx`，精确匹配）：

| 进程 | 计数 | 读法 |
|---|---|---|
| `phoc` | 1 | 合成器在跑 |
| `phosh` | 1 | shell 在跑 |
| `droidloom-wayl` | **0** | 旧根因里的「先到请求者」**不在场** |
| `phosh-osk-stev` | 0 | OSK 未起（与唤醒无关） |
| `gnome-session-*` | 3 | `gnome-session-binary` + `-c` + `-s`（phosh 是 gnome-session 的组件） |

会话/锁屏（**有歧义，如实记**）：

```console
$ scripts/device-ctl lock-state
state=yes
raw: LockedHint=no
raw:
raw: LockedHint=yes            # loginctl 对同一 uid 的两个会话给了相反值 ⇒ 不能单独作判据
$ gdbus … org.gnome.ScreenSaver.GetActive        → (true,)
$ gdbus … org.gnome.ScreenSaver.GetActiveTime    → (uint32 1150)   # 不是旧根因的「恒 0」
$ gdbus … DisplayConfig.PowerSaveMode            → (<0>,)         # 见下，不能当状态读
```

- `loginctl list-sessions`：`c1 1001 xuqianhui1001 seat0 1285 user tty7 yes`（在座），另有 3 个 root user 会话。
- `org.gnome.Mutter.IdleMonitor.GetIdletime` → `NotSupported`（phosh `idle-manager.c` 里就是空实现，只实现了 watch）。
- **`DisplayConfig.PowerSaveMode` 是「请求通道」不是状态**：phosh `monitor-manager.c:868-887` 只把它当**输入**（0→`POWER_SAVE_MODE_ON`，其它→`OFF`）映射给显示器，
  从不回写；`phosh_shell_enable_power_save()`（`shell.c:2553`）走的是另一条路。**所以读到 0 不代表 phosh 认为屏是亮的**，本条不能用作判据（本轮一度想这么用，已否证）。

软件栈身份（证明「本地补丁已不在运行路径」）：

```console
$ dpkg -l phoc phosh phosh-osk-stevia
ii  phoc               0.59.0-1     arm64
ii  phosh              0.59.0-1+b1  arm64
ii  phosh-osk-stevia   0.59.0-1     arm64
$ sha256sum /usr/bin/phoc
0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882
$ dpkg -V phoc phosh          # 空输出 ⇒ 运行中的二进制 = Debian 原封件，无本地替换
$ dpkg -S /usr/bin/phoc /usr/libexec/phosh
phoc: /usr/bin/phoc
phosh: /usr/libexec/phosh
$ dpkg-divert --list | grep -i phoc      # 空
```

> 注：`strings /usr/bin/phoc | grep "Request to set output power mode"` 命中**不能**当补丁判据——该 `g_debug` 字符串在 phoc 上游
> `src/output.c:2082` 就有；上次套补丁时我们用的正是同一条。判据只能用 `dpkg -V` / `dpkg-divert`。

会话入口（说明为什么拿不到 debug 日志）：

```console
$ cat /etc/greetd/config.toml | tail -4
[initial_session]
command = "/usr/local/sbin/elden-session-user"
$ tail -1 /usr/local/sbin/elden-session-user
exec /usr/bin/phosh-session
$ tail -1 /usr/bin/phosh-session
exec $SYSTEMD_CAT $DBUS_RUN_SESSION "${COMPOSITOR}" -v -S -C "${PHOC_INI}" -E "${PHOSH_SESSION_BIN} --session=phosh"
```

`/usr/share/gnome-session/sessions/phosh.session` 的 `RequiredComponents` 含 `mobi.phosh.Shell;sm.puri.OSK0;…` ⇒ phosh 作为 **gnome-session 组件**启动。
`/etc/elden-soft-render` **不存在**（软合成未开，走 GPU/Mesa 路径）。

---

## 4. 分层否证

### 4.1 L1 面板 / 背光 / DRM：**排除**（点亮链路完好）

正向（请求进去就能亮）：

```console
$ # 基线 21:34:56：dpms=Off  bl=4
$ gdbus … org.gnome.ScreenSaver.SetActive false
()
$ # 21:34:56 当天
== AFTER-OFF-REQ dpms=On bl=0 bright=1024
== T+3          dpms=On bl=0
$ journalctl -b -t phoc --no-pager | tail -1
21:34:56 … phoc[1792]: [backend/drm/drm.c:980] connector DSI-1: Modesetting with 1904x3040 @ 165.000 Hz
```

反向（熄屏链路也完好，且可回滚）：

```console
$ gdbus … org.gnome.ScreenSaver.SetActive true
$ # 2 s 后
== RESTORED dpms=Off bl=4
21:35:06 … phoc[1792]: [backend/drm/drm.c:984] connector DSI-1: Turning off
```

面板/DPU 侧无报错（唯一异常是开机 0.37 s 的一条 device-link 提示，与点亮无关；另有开机瞬间 93 条 `Atomic commit failed: Device or resource busy`，**全部集中在 20:57:57–58**、之后无复发，属启动期竞态，单列）：

```console
$ dmesg | grep -iE "dsi|dpu|atomic" | tail -4
[   10.258235] msm_dsi ae94000.dsi: timing 1904x3040@165Hz clk=1064606 htot=2068 vtot=3120 -> …
[  691.572124] msm_dsi ae94000.dsi: timing …      ← 691 s ≈ 21:09:43 那次点亮
[ 1579.428394] msm_dsi ae94000.dsi: timing …      ← 1579 s ≈ 21:24:31
[ 1647.435062] msm_dsi ae94000.dsi: timing …      ← 1647 s ≈ 21:25:39
$ dmesg | grep -c "Atomic commit failed"   → 0（dmesg 环形缓冲已滚掉）
$ journalctl -b -t phoc | grep -c "Atomic commit failed"   → 93（首末都在 20:57:57–20:57:58）
```

### 4.2 L2 挂起 / 唤醒（s2idle / deep / PSCI）：**排除**

```console
$ dmesg | grep -icE "PM: suspend"      → 0
$ cat /sys/power/mem_sleep             → [s2idle] deep
$ systemd-inhibit --list | grep -i phosh
xuqianhui1001 1001 xuqianhui1001 2196 phosh  handle-power-key  Phosh handling power key  block
$ grep -n HandlePowerKey /etc/systemd/logind.conf.d/50-elden-powerkey.conf
16:HandlePowerKey=suspend
```

`PM: suspend` = 0 ⇒ 本次 boot **根本没有进过挂起**，所以「唤醒路径坏（PSCI/DSI resume）」这一支被排除。
唯一相关的是风险项：`HandlePowerKey=suspend` 只被 phosh 的 block 型 inhibitor 挡住，一旦 phosh 的 inhibit fd 拿不到
（源码里就有 `Failed to get power button inhibit fd: %s` 这条错误），短按会走 suspend，而 `mem_sleep` 里 `deep` 可选 ⇒ `PITFALLS/sessions/14-睡眠挂起.md` #64–#69 的挂死风险（见 §7.4 R2）。

### 4.3 L3 协议层旧根因（每屏一个 power 请求者 ⇒ phosh 死 proxy）：**本机不复现**

旧机制本身还在库里，只是没有触发者：

- 机制（我方 11-14 补丁的 diff 原文，`patches/phoc-output-power-20261114/0001-wlroots-allow-multiple-output-power-clients.patch`）：
  wlroots `types/wlr_output_power_management_v1.c` 对同一 output 的第二个请求者 `zwlr_output_power_v1_send_failed()` + `output_power_destroy()`。
- 该 wlroots 是**静态编进 `/usr/bin/phoc`** 的（`ldd /usr/bin/phoc` 里**没有** `libwlroots*`；二进制里能看到 `types/wlr_output_power_management_v1.c`），
  `dpkg -V phoc` 无输出 ⇒ **这一版是 Debian 原样，没有我们那个放行补丁**。
- 触发条件（第二请求者）当前不成立：`droidloom-wayl` 计数 = 0；`droidloom.service` = `failed`（`systemctl --user list-units`），
  只有 `droidloom-applications.service` 在跑且在刷 `subscription deferred: connect catalog subscription: No such file or directory`。
- 反证「phosh 手里是活 proxy」：phosh 的 OFF/ON 请求**都**打到了 phoc（21:35:06 `Turning off`、21:34:56 `Modesetting`），
  且 `GetActiveTime` = 1150 不是旧根因的「恒 0」。**若 phosh 拿的是死 proxy，这类双向模式切换不可能发生。**

⇒ 旧根因的判据（`wlopm --off` 报 failed + phoc 零行 set-mode）在本机已不适用；且设备上**没有 `wlopm`**（`command -v wlopm` → MISSING），
本轮改用「双向模式切换 + `dpkg -V` + 请求者计数」三重判据替代，结论一致。

### 4.4 L4 phosh 电源键逻辑：**命中（主因）**

源码（官方 v0.59.0，与 trixie 的 v0.46.0 **该函数逐字相同**，所以不是 0.59 的回归，是长期如此的设计）：

```c
/* phosh v0.59.0 src/screen-saver-manager.c:194 */
on_power_button_pressed (GSimpleAction *action, GVariant *param, gpointer data) {
  …
  if (press && self->active == FALSE) { … 只装 1 s 长按计时器 … }

  /* Press already unblanks since presence status changes due to key press so nothing to do here */
  if (press) {                       /* ← 按下：只记状态，什么都不做 */
    state_on_press = self->active;
    return;
  }
  if (self->active != state_on_press) return;   /* 按下期间状态变过（=已经亮了）就结束 */
  if (self->active) return;
  if (self->long_press_id == 0) return;         /* 长按已触发就不动 */
  g_debug ("Power button released, activating screensaver");
  screen_saver_set_active (self, TRUE, self->lock_enabled);   /* ← 松开：只会「熄」，从不「亮」 */
}
```

而 phosh 的 `active` 是**显示器 power mode 的镜像**（`screen-saver-manager.c` `on_primary_monitor_power_mode_changed`：
`active = (mode == PHOSH_MONITOR_POWER_SAVE_MODE_OFF)`，枚举 `src/monitor/monitor.h:104-107`：`OFF=0, ON=1`）。所以「点亮」必须有人显式把
monitor power mode 置 ON，路径只有三条（全树 grep）：

| 触发点 | 代码位置 | 本机是否可用 |
|---|---|---|
| 外部 D-Bus `org.gnome.ScreenSaver.SetActive(false)` | `handle_set_active` → `screen_saver_set_active(FALSE)` → `phosh_shell_enable_power_save(FALSE)` | ✅（本轮实测有效） |
| 锁屏接键 → `show_unlock_page()` → `WAKEUP_OUTPUT` | `src/lockscreen.c:341-346`，经 `lockscreen-manager.c:224-230` 转成 `wakeup-outputs` | ⚠️ 只在**锁屏页收到键**时发生；本机熄屏时停在 overview/app-grid（未锁屏）⇒ 不触发 |
| `PrepareForSleep` resume | `screen-saver-manager.c:on_logind_prepare_for_sleep` | ❌ 本 boot 从未挂起（`PM: suspend`=0） |

**没有第四条第（即「用户活动 → 点亮」）**：`grep -rn "AddUserActiveWatch\|UserActiveWatch\|WatchFired" src/*.c` 只有 `idle-manager.c`
（那是**服务端**实现，不是消费者）；`wakeup-outputs` 信号的发射者在全树里不存在（只在 `lockscreen-manager.c:557` 定义）。
GNOME 侧这份代码在 `gnome-shell/js/ui/screenShield.js`（`_onUserActiveWatchFired` → `SetActive(false)`），phosh 没有 gnome-shell。

现场证据（与代码完全吻合的时间线，见 §5）：21:24:33 熄屏之后用户又按了 **6–7 次**（`Power key pressed short` 到 21:24:41 为止），
`journalctl -b -t phoc` 里**一行 modeset 都没有**；而每次真点亮都必有 `Modesetting` + `msm_dsi … timing`。

### 4.5 L5 本地补偿件 `elden-unblank`：**命中（直接成因）**

它是今天 21:23 才部署的（`/usr/local/bin/elden-unblank`，用户 unit `~/.config/systemd/user/elden-unblank.service`，
`PartOf=mobi.phosh.Shell.target`），自述："GNOME 51 把 idle/screensaver 逻辑搬进了 shell，phosh 没有 shell 侧这份代码 ⇒ 熄屏后没有任何人调 SetActive(false)"。
做法是订阅 `org.gnome.Mutter.IdleMonitor.AddUserActiveWatch`，`WatchFired` 时 `SetActive(false)`。**问题：它只订阅一次、回调后不重新订阅**，
而 phosh 的服务端在 `resumed` 后会把这个 watch 删掉：

```c
/* phosh v0.59.0 src/idle-manager.c:118 */
idle_notification_resumed_cb (…) {
  … emit WatchFired …
  watch_remove (watch);          /* ← 一次性 */
}
```

现场：整个 boot 只有**一次**成功——

```console
$ journalctl -b --no-pager | grep -i elden-unblank
21:23:16 systemd[1507]: Started elden-unblank.service - elden: wake outputs on user activity (phosh has no shell-side unblank).
21:23:16 elden-unblank[25249]: elden-unblank: user-active watch id = 11
21:24:31 elden-unblank[25249]: elden-unblank: watch 11 fired -> SetActive(false)     ← 唯一一次，正好对上这次点亮
```

之后 4 次注入输入全部无效（本轮实测）：

```console
21:38:29  基线 dpms=Off bl=4
          device-ctl key space        → 21:38:29 dpms=Off bl=4（无 Modesetting 行）
21:39:32  device-ctl tap 950 2900     → 21:39:32 dpms=Off bl=4
~21:44    /usr/local/bin/elden-wake   → "唤醒后仍不出帧 ⇒ 不是 idle 熄屏（DPMS/合成器/DPU 需另查）"；dpms=Off
           （打脸它自己 11-26 的注释「唤醒只需给 phoc 一个真实输入事件」——11-26 时还没有 elden-unblank，机制来源待查，§8 U3）
```

顺带一条正向线索：21:38 那次 `Space`（熄屏态）**被 shell 收到了**——21:40 点亮后 `grim` 截图停在 **overview/app-grid**（不是锁屏页），
说明「输入到达客户端」与「没人点亮」是两件事，进一步把矛头从输入链路移到 phosh 的 unblank 逻辑。

另外一个坑：`libinput` 针对 `pmic_pwrkey`(event0) 在点亮瞬间还会报 `client bug: event processing lagging behind by 85ms`（21:24:31），说明按键事件本身是到达合成器的。

---

## 5. 时间线取证（本次 boot，`journalctl -b`，uname `…suspend-ga6726a2def8f`，21:32 时 uptime 34 min）

| 时刻 | 事件 | 出处 |
|---|---|---|
| 20:57:56–58 | greetd/phoc 起会话；93 条 `Atomic commit failed: Device or resource busy` 集中在此时 | `journalctl -b -t phoc` |
| 21:04:59 | `Turning off`（空闲熄屏） | phoc |
| 21:09:43 | `Modesetting` + `phosh: Failed to claim ambient sensor`（每次点亮都会打这条 ALS 申报失败） | phoc/phosh |
| 21:14:44 | `Turning off`（301 s ≈ idle-delay 300 s，**正常空闲熄屏**） | phoc |
| 21:23:16 | `elden-unblank` 启动，拿到 watch id=11 | journal |
| 21:24:31 | logind `Power key pressed short.`；`elden-unblank: watch 11 fired -> SetActive(false)`；phoc `Modesetting`；dmesg `msm_dsi … timing` | 四源同秒 |
| 21:24:32 | 又一次 `Power key pressed short.` | logind |
| 21:24:33 | phoc `Turning off` ⇒ **点亮 2 s 后又熄**（读法见下） | phoc |
| 21:24:34–41 | 再按 6–7 次（`Power key pressed short.` ×6），**零 modeset、屏幕始终不亮** | logind vs phoc |
| 21:25:39 | `Modesetting`（与一个新的注入输入设备 `ydotoold virtual device` 同秒；来源未定性，§8 U2） | phoc/logind |
| 21:26:10 | `Turning off`（31 s 后） | phoc |
| 21:32–21:44 | 本轮取证（§4.1/§4.5 的实验与恢复） | 本报告 |

`21:24:33` 那次「亮 2 s 又熄」的两种读法（都能自洽，日志无法唯一定性，需 g_debug）：
(a) 21:24:32 的**第二次按键**：按下时 `active==FALSE`（已被 elden-unblank 点亮）⇒ 装 1 s 长按计时器；松开早于 1 s ⇒ 走 `Power button released, activating screensaver` ⇒ 熄。
(b) gnome-session presence 变 IDLE ⇒ `on_presence_status_changed` 熄屏（但此时刚活动过，不太可能）。
倾向 (a)：它解释了「连续猛按反而越来越黑」的用户体感。

**可证伪预测（重要）**：因为 `elden-unblank` 的 watch 每次进程启动重置，所以 **「每次重启/单元重启后的第一次按键能点亮，之后再也不亮」**。
本 boot 与之吻合（21:24:31 一次后全灭）；下一轮重启后若仍是这个规律，本报告的 L4+L5 归因即为定论。

---

## 6. 判据表：以后遇到「按电源键不亮」怎么分层

| 层 | 一条命令 | 判定 |
|---|---|---|
| 是否真熄屏 | `cat /sys/class/drm/card0-DSI-1/dpms /sys/class/backlight/aw99706-backlight/bl_power` | `Off` + `4` = 熄屏（别用 `brightness` 判断：`PITFALLS` #372） |
| 点亮链路好不好 | `gdbus … org.gnome.ScreenSaver.SetActive false`（以桌面用户身份） | dpms→`On`、bl_power→`0`、phoc 出 `Modesetting` ⇒ L1/DRM 无罪（**本轮这一条**） |
| 是否挂起 | `dmesg \| grep -c "PM: suspend"`；`cat /sys/power/mem_sleep` | **0 = 从未挂起**，唤醒路径不背锅（s2idle 才有意义；`deep` 见 #64–#69） |
| 请求有没有到合成器（旧根因） | `journalctl -b -t phoc \| grep -cE "Modesetting\|Turning off"`，配合 `ps -eo comm \| grep -cx droidloom-wayl`、`dpkg -V phoc phosh` | 有双向 modeset ⇒ 请求到了；再叠加第二请求者计数与 `dpkg -V` 判「旧根因是否回来」 |
| 请求到了但屏不亮（面板层） | `dmesg \| grep -iE "dsi\|dpu"` + `bl_power` | `bl_power` 仍是 4 或 DSI 报错 ⇒ 面板/背光层 |
| 请求没人发（shell 层，本条根因） | `journalctl -b \| grep -c elden-unblank.*fired`；按键后看有无 modeset | 按键有 logind 行、phoc 零行 ⇒ shell 层（phosh 无 unblank 路径 / workaround 已烧掉） |

---

## 7. 修复建议（**本轮不执行**）

### 7.1 最小改动：把 `elden-unblank` 改成「可重复触发」（不重编、不动 `/etc` `/usr`）

- **改什么**：`/usr/local/bin/elden-unblank` 的 `on_fired` 末尾重新 `AddUserActiveWatch`（并把 watch id 更新到全局），即「一次一条链」的常驻 watch。
  约 +5 行，仍是单进程、纯 D-Bus、只读其它状态。
- **为什么够**：按键/触摸会被 phoc 的 ext-idle-notify 计为活动（21:24:31 的 fire 与按键同秒即为证），
  重新武装后「按电源键 → watch fire → `SetActive(false)` → monitor power mode ON → 屏亮」闭环成立。
- **是否需要重编**：否。改的是 `/usr/local/bin` 的本地件（不属任何 dpkg 包，无需 divert）。
- **回滚**：改前 `cp -a /usr/local/bin/elden-unblank{,.bak-$(date +%s)}`；回滚 = 拷回 + `systemctl --user restart elden-unblank`（或本机等价 `systemctl --user -M xuqianhui1001@.host`）。
- **验证判据（4 条全绿才算过）**：
  1. `journalctl -b | grep -c "elden-unblank.*fired"` 在一次会话内随按键次数递增（≥3 次）；
  2. 每次 fire 后 `dpms=On`、`bl_power=0`、phoc 有 `Modesetting`；
  3. 连续做 3 轮「等自动熄屏（300 s）→ 按一次电源键」都能点亮；
  4. 熄屏态注入触摸（`device-ctl tap`）也能点亮（说明不只按键单点可用）。
- **已知残留**：连按两下时第二下仍会按 `on_power_button_pressed` 的 release 分支熄屏（这是 phosh 的既有行为，属 7.2 的范围）。

### 7.2 中等改动：phosh 打一枚小补丁（需重编，可上游）

- **改什么**：`src/screen-saver-manager.c` `on_power_button_pressed()` 的 `press` 分支里，若 `self->active` 为真则显式
  `screen_saver_set_active (self, FALSE, self->lock_enabled)`（不再依赖不存在的 presence 路径），并把 `state_on_press` 记为更新后的值，
  使「按下点亮、松开不再反向熄屏」。
- **是否需要重编**：是。Debian `phosh 0.59.0-1+b1` 源码重建；装法必须 `dpkg-divert --divert /usr/libexec/phosh.dpkg-dist` + `apt-mark hold phosh`
  （`PITFALLS #654` 的同一套，别只 `install` 覆盖）。
- **回滚**：`.dpkg-dist` 原封件 + `dpkg-divert --remove`；或 `apt-get install --reinstall phosh`。
- **验证判据**：冷起后 ① 按一次亮、② 再按一次熄、③ 熄屏 5 min 后按一次亮、④ `grim` 出帧（不是黑帧）、⑤ `journalctl -b -t phoc` 每次点亮都有 `Modesetting`。

### 7.3 上游化（正解，档次最高）

- **缺口陈述**：phosh 没有 gnome-shell `screenShield` 的等价物——熄屏后除外部 D-Bus 调用外**没有任何 unblank 源**；
  phosh 自己在服务端**实现**了 `AddUserActiveWatch`（`src/idle-manager.c`），却**没有消费者**。
- **形态**：在 phosh 内直接连 `ext-idle-notify` 的 user-active notification（或自订 `IdleMonitor` 的 `WatchFired`），
  收到后若 `screensaver active` 则 `SetActive(false)` 并重新武装；这同时修掉 7.1 里那类「本地补丁」的重复劳动。
- **投递纪律**：按 `AGENTS.md`「上游发信」——先 `scripts/send-approval.sh --request --series <目录>` 生成待发摘要请用户二次核对，
  批准后才 `--approve`；风格走 `.pi/skills/upstream-kernel-style` + `scripts/msg-style-check.py`（写给人看、只写相关内容、通用代码里不出现本机特例）。
  可先开 issue 贴本报告 §4.4 的源码链（issue 评论不在闸内）。
- **不需要**重编本机件即可先立项；落地仍要走 7.2 的 divert+hold。

### 7.4 顺带风险项（建议排进台账，别和本 bug 混）

- **R1（旧根因回流）**：`zwlr_output_power_v1` 的单请求者限制仍在 `/usr/bin/phoc` 内（wlroots 静态编入，`dpkg -V` 干净 = 无我们的放行补丁）。
  `droidloom-wayland`（`/usr/bin/droidloom-wayland`，8.4 MB）一旦作为「先到者」创建 power 对象，phosh 又会拿到死 proxy ⇒ **11-14 的老 bug 原样复发**。
  判据：`ps -eo comm | grep -cx droidloom-wayl` 从 0 变 1 且随后 `GetActiveTime` 恒 0 / 按电源键后 phoc 零行 `Request to set output power mode`（需 g_debug）。
  处置优先级低（droidloom 主线当前未启用），但**必须在启用 droidloom 的那一轮重新验一次电源键**。
- **R2（误挂起）**：`/etc/systemd/logind.conf.d/50-elden-powerkey.conf` 的 `HandlePowerKey=suspend` 只靠 phosh 的 block inhibitor 兜着；
  加上 `mem_sleep` 里有 `deep`，一次 inhibitor 失效就是整机挂死（#64–#69）。建议改成 `HandlePowerKey=ignore`（**本轮不动**，需用户裁决）。
- **R3（启动期 DRM 竞态）**：20:57:57–58 有 93 条 `Atomic commit failed: Device or resource busy`，之后零复发；与本 bug 无因果，但值得单独立项（可能是迁移后 phoc 首帧与 watermarks 的竞态）。

---

## 8. 未决 / 不可判（诚实清单）

- **U1（取证缺口）**：没有一次「用户按物理键 `t0`，我同步 `journalctl -b --since t0`」的现场。本轮为遵守「不远程反复重试物理动作」，
  用代码链 + 历史日志（21:24:34–41 六次按键零 modeset）+ 代理动作（D-Bus/注入）完成归因；**真机一次按键复验仍需用户**（§9）。
- **U2**：21:25:39 那次点亮来源未定性（与 `ydotoold virtual device` 出现同秒；当时无 elden-unblank fire）。候选：新输入设备引起的 shell 侧某条路径 / 某个 root 会话的注入。不影响主结论（它不是电源键路径）。
- **U3**：21:09:43、21:25:39 两次「非 elden-unblank」点亮无法归因，因为**拿不到 `g_debug`**：greetd 的 `Environment=` 不传会话，
  要让 phosh/phoc 吐 debug 得改 `/etc/greetd/config.toml` 的 `command` 或 `/etc/phosh/phoc.ini`——**本轮明令不改配置**，故记为不可判。
  （可发 `SIGUSR2`？phosh 不支持 glib 的 debug-toggle 约定 → 不作尝试。）
- **U4**：`wlopm` 未安装（`MISSING`），旧根因的原始判据无法逐字复跑；用三重替代判据（§4.3）替代。
- **U5**：`loginctl LockedHint` 对 uid 1001 的两个会话给出相反值，锁屏状态本轮**未定性**；但 `ScreenSaver.GetActive=true` 与 `grim` 截图（overview 而非锁屏）说明「屏灭但有会话内容」，与点亮机制无关。

## 9. 需用户执行的动作清单（一次，约 2 分钟）

1. 在设备旁就位；告诉我「现在开始」（或直接计时）。
2. **按一次电源键**（短按），等 3 s，再短按一次；把屏上看到的现象说一句（亮/不亮/亮了一下又灭）。
3. 若亮了一下又灭：再等 10 s，**只按一次**。
4. 以上每步我这边已记录 `t0`，会用 `journalctl -b --since <t0> -t phoc` / `-t phosh` + `dmesg` 取现场；
   **不需要**重试多次，也不要长按（长按会触发 phosh 的长按信号，干扰判读）。

## 10. 证据索引（可复跑）

```sh
# 状态
scripts/device-ctl ssh 'uname -r; cat /sys/power/mem_sleep /sys/power/state;
  cat /sys/class/drm/card0-DSI-1/{dpms,enabled,status};
  cat /sys/class/backlight/aw99706-backlight/{bl_power,brightness,max_brightness}'
scripts/device-ctl ssh 'for p in phoc phosh droidloom-wayl phosh-osk-stev; do
  printf "%s=%s\n" $p "$(ps -eo comm | grep -cx $p)"; done'
scripts/device-ctl lock-state
# 官方件身份
scripts/device-ctl ssh 'dpkg -l phoc phosh; dpkg -V phoc phosh; dpkg -S /usr/bin/phoc; sha256sum /usr/bin/phoc; dpkg-divert --list'
# 会话/点亮动作（以桌面用户身份）
scripts/device-ctl ssh 'P="setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/run/user/1001 \
  XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus"; \
  $P gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver \
  --method org.gnome.ScreenSaver.SetActive false'
# 日志
scripts/device-ctl ssh 'journalctl -b -t phoc --no-pager | tail -40'
scripts/device-ctl ssh 'journalctl -b --no-pager | grep -i elden-unblank'
scripts/device-ctl ssh 'journalctl -b --no-pager | grep -c "Power key pressed short"'
scripts/device-ctl ssh 'dmesg | grep -icE "PM: suspend"; journalctl -b -t phoc | grep -c "Turning off"'
# 源码对照（主机侧）
git clone --depth 1 --branch v0.59.0 https://gitlab.gnome.org/World/Phosh/phosh.git
grep -n "on_power_button_pressed" -A 45 src/screen-saver-manager.c
grep -n "watch_remove" -B 12 src/idle-manager.c
```

**本轮实测计数**：`Power key pressed short` = 49 次（boot 内）；phoc `Turning off` = 6、`Modesetting` = 6；`elden-unblank fired` = **1**；`PM: suspend` = **0**。

---

## 11. 修复落地（2026-12-02 22:02–22:05 CST，用户批准写设备；父代理执行）

修件 = `tools/elden-unblank`（每次 fire 后重新武装）+ `tools/elden-unblank.service`，部署后实测：

```console
# 注入 KEY_POWER（device-ctl key 116）＝ 与物理短按同一条输入路径
systemd-logind: Power key pressed short.
elden-unblank: watch 22 fired -> SetActive(false)
elden-unblank: user-active watch id = 23        # ← 原版没有这一行（一次性）
dpms=On  bl_power=0

# 连按 3 次：dpms Off→On→Off，fires 3→4→5
```

**新事实（本轮首次观测）**：`uinput-touch` 注入触摸**不**触发 user-active（`device-ctl tap` 后 `fires` 不动、屏仍 Off），
而 `KEY_POWER` 注入可以 ⇒ §7.1 里「触摸也能点亮」那条判据**本轮未过**；究竟是注入通道不被计为会话输入，
还是 phoc 的 idle 通知只吃按键类事件，需用户用真手指点屏幕确认。

---

## 12. 用户实测反馈后的追查（2026-12-02 22:1x）：触摸为何点不亮 = phoc 把触摸事件整条丢了

用户实测：**触摸屏幕不能点亮，电源键可以**（22:1x）。顺着这个分工去读 phoc v0.59.0 源码，直接命中：

```c
/* phoc src/seat.c  handle_touch_down() */
if (output && !output->wlr_output->enabled) {
    g_debug ("Touch event ignored since output '%s' is disabled.", output->wlr_output->name);
    return;                                   /* ← 熄屏走这里 */
}
phoc_seat_notify_activity (cursor->seat);      /* ← 于是熄屏时永远不通知 */
```

⇒ 熄屏后触摸事件**既不到 seat 也不触发 `ext-idle-notify` resumed**，所以 §7.1 那种「靠 IdleMonitor 唤醒」的补偿件
对触摸**结构上无效**；电源键走 logind/phoc 的按键路径，另一条路，所以能亮。判据对照（本轮实跑）：

| 动作（熄屏态） | `elden-unblank: watch … fired` | `dpms` |
|---|---|---|
| `device-ctl tap`（uinput 触摸） | 0 条 | 仍 `Off` |
| 真手指触摸（用户） | 0 条 | 仍 `Off` |
| `device-ctl key 116`（`KEY_POWER`） | 立即 1 条 → 重新武装 | `On` |

**处置（不重编 phoc，保持 forky 官方件）**：`tools/elden-unblank` 加**第二活动源**——直接读触摸屏 evdev：

- 设备选择：`/sys/class/input/event*/device/name` 含 `touch`（本机命中 `/dev/input/event4 = NVTCapacitiveTouchScreen`），
  `ELDEN_UNBLANK_EVDEV` 可显式覆盖；每 5 s 热插拔重扫（挂起重枚举/晚注册都能接上）。
- 触发：`EV_KEY`/`EV_ABS` 任一 → 200 ms 去抖 → 若 `ScreenSaver.GetActive` 为真则 `SetActive(false)`。
- 权限：`xuqianhui1001` 在 `input` 组（gid 994），`/dev/input/event*` = 660 root:input，可直接读。

实测（用 ydotoold 的虚拟设备 `event7` 验证代码路径，避开「真实触摸节点不可写」）：

```console
$ ELDEN_UNBLANK_EVDEV=/dev/input/event7 … elden-unblank
elden-unblank: user-active watch id = 51
elden-unblank: 监听 /dev/input/event7
elden-unblank: evdev event7 -> SetActive(false)     # ← 新路径生效
elden-unblank: watch 51 fired -> SetActive(false)   # ← 旧路径同时（键盘也算活动）
dpms=On bl_power=0
```

**正解（上游，不投）**：phoc 把 `phoc_seat_notify_activity()` 提到 disabled 判断之前，或在 disabled 分支里补一次通知。
记为 `PITFALLS #822`，投递待「发信暂停」解除。

**追测（22:1x–22:2x）与最终形态**：evdev 源在本机**空转** —— 用户真手指点过后 `journalctl | grep -c "evdev event4"` 仍 = **0**，
即熄屏期触摸控制器根本不产事件（与「phoc 丢弃」是两层叠加：即使不丢，也没有事件可丢）。
用户裁定「触摸点亮无所谓，电源键能亮就可以」⇒ 撤掉 evdev 源（避免幽灵触摸误亮），`tools/elden-unblank`
回到 **D-Bus 单源 100 行**，最终验收（22:19:44）：熄屏后注入 `KEY_POWER` → `watch 57 fired -> SetActive(false)`
→ `dpms=On bl_power=0`，并重新武装 `watch id = 58`。

**另修一处仓库问题**：`.gitignore` 的 `/tools/*` 让 `tools/elden-unblank{,.service}` 两次提交都没真正进库（`git ls-files` 为空），
已加白名单 `!` 行并入库（`PITFALLS` 之外的一条：**验收要验「件真的在库里」而不只是「命令跑过了」**）。
