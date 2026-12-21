# 2026-12-08「重启卡在只剩一个光标的空白屏 / 关不掉机」取证（r63，只读取证）

- **用户报告**：重启后停在「只剩一个光标的空白状态」，关机也关不掉。
- **取证设备**：`ssh root@192.168.7.1`（USB-NCM，`ssh ... 'true'` rc=0，全程**零写入设备**：未装包、未改 unit、未 stop/start 服务、未重启）。
- **在机身份**：boot 0 = `9de2bb81-91e7-41f1-8e95-ee476a3679f7`，内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`，systemd 262.2，gnome-session-bin 51.0-2，`--failed` = 0。
- **被查的那次 boot**：boot -1 = `b459a9c4-a39a-4ab8-b210-c2ec66d54994`（747 870 行日志，末行 `12:52:43.523`）。
- **判定强度**：卡点 unit 与卡住进程 = **实测证据（两次干净重启复现 + 串口进度条）**；boot -1 当天是否「永久挂死」= **未证明**（日志在 90 s 等待的第 30 s 被物理断电截断）。

---

## §0 结论

### 0.1 卡点 = `session-c1.scope` 的 stop job，不是别的任何东西

| 判定 | 结论 | 证据（原始行，均为 `journalctl -o short-iso-precise`） |
|---|---|---|
| 卡点 job | **`session-c1.scope/stop`** | 串口控制台进度条：`Job session-c1.scope/stop running (1min 29s / 1min 30s)`（`/var/log/elden-serial/ttyACM0.log` 第 420–421 行，boot -3 那次关机） |
| 卡住的对象 | `session-c1.scope` 里**唯一**不响应 SIGTERM 的进程：`/usr/libexec/gnome-session-init-worker phosh`（comm 截断为 `gnome-session-i`） | `12:52`-无关的两次干净重启：<br>`2026-12-07T23:07:47.943405 systemd[1]: session-c12.scope: Stopping timed out. Killing.`<br>`2026-12-07T23:07:47.943786 systemd[1]: session-c12.scope: Killing process 691470 (gnome-session-i) with signal SIGKILL.`<br>`2026-12-08T09:12:52.129150 systemd[1]: session-c1.scope: Stopping timed out. Killing.`<br>`2026-12-08T09:12:52.129465 systemd[1]: session-c1.scope: Killing process 1839 (gnome-session-i) with signal SIGKILL.` |
| 为什么是 90 s | `session-c1.scope` 的 `TimeoutStopUSec=1min 30s`（= systemd 默认 `DefaultTimeoutStopSec=90s`，`/etc/systemd/system.conf` 里**只有注释行，没改过**） | `systemctl show -p TimeoutStopUSec session-c1.scope` → `TimeoutStopUSec=1min 30s`；`grep -n TimeoutStop /etc/systemd/system.conf` → 只有 `#DefaultTimeoutStopSec=90s` |
| boot -1 停在哪 | 同一个 job 的第 **30.19 s**（停 30 s 后物理断电） | `2026-12-08T12:52:13.329520 systemd[1]: Stopping session-c1.scope - Session c1 of User xuqianhui1001...` → 末行 `2026-12-08T12:52:43.523051 audio-share-client-run[1789]: [as-client] cannot connect TCP 192.168.7.9:65530`，中间**没有任何 `Stopping timed out` / `Reached target` 行** |

> **软硬对照**：这个 90 s 停顿**每次**都有，不是偶发。两次干净重启实测
> `session-c1.scope` 停用耗时 **90.233 s**（boot -3：`09:11:21.900` → `09:12:52.133`）与 **90.046 s**
> （boot -4：`23:06:17.899` → `23:07:47.945`），**都是 SIGKILL 掉 `gnome-session-i` 后 3.7 ms / 1.7 ms 内立刻续走**。
> 所以用户看到的「卡死」= 这个 90 s 窗口；boot -1 只是**没等满 90 s 就长按断电**了，
> 而窗口内**屏幕无内容、电源键无反应**，从用户侧看就是「卡住 + 关不掉」。

### 0.2 与 PITFALLS #829 的关系：**同一处收尾停顿，但 #829 点名的原因不成立**

| #829 的说法 | 本次实测 | 判 |
|---|---|---|
| 「这一版吃不下 `systemctl reboot`：关机卡在 `user-runtime-dir@0.service`」 | boot -1 里 `user@0.service` / `user-runtime-dir@0.service` **在 12:12:26 就已经停完**（比重启早 40 min，最后一次 root ssh 会话结束时停的）：<br>`12:12:26.025177 Stopping user@0.service` → `12:12:26.249273 Stopped user-runtime-dir@0.service`（合计 **224 ms**）<br>清理重启也是这样：boot -3 `09:11:22.288` → `09:11:22.828`（**540 ms**）| **不成立**（不是卡点；它连「活动中」都不是） |
| 「droidloom 的 lxcfs / surfaceflinger 收尾」 | `droidloomd.service` 停用 **82 ms**（`12:52:13.413996 Stopping` → `12:52:13.495584 Deactivated`）；`lxc-monitord` **1 ms**（`12:52:13.533`）；`lxc.service` **41 ms**（`12:52:13.468` → `12:52:14.227`）；`lxcfs.service` 47 ms（`12:52:14.267753` → `12:52:14.314802`，`status=1/FAILURE` 只是 `fusermount: failed to unmount /var/lib/lxcfs: Invalid argument`，不影响后续）；cell 的 49 条 `EXT4-fs (loopN): unmounting` **全在 12:52:13 这一秒内**完成 | **不成立**（都不是卡点） |
| 「这一版吃不下 reboot」 | reboot 其实**能吃下**：boot -2/-3/-4 都走到 `Reached target reboot.target` + `systemd-shutdown[1]: Rebooting.`，`CLEAN-STOP` 标记齐全 | **部分成立**：不是吃不下，是每次要付 90 s 静默等待，且等待期的输入全被忽略 |

> 结论：#829 应改成「**每次 reboot 有 90 s 静默窗口，卡在 `session-cN.scope` 等一个不退出的 `gnome-session-init-worker`**」；
> 其点名的 `user-runtime-dir@0` / lxcfs 是**误归因**（本次已逐条量到毫秒级）。

### 0.3 为什么「只剩一个光标的空白屏」

- `phoc` 在关机会话里被停（boot -1：`12:52:13.488221 systemd[1629]: Stopped mobi.phosh.Shell.service`），DRM master 交回 → 面板上没有合成器在出帧；
- 同期 `plymouth-reboot.service` 起来（`12:52:14.306462 systemd[1]: Starting plymouth-reboot.service`），
  `plymouthd` 也确实在跑（`12:52:14.315458 systemd[1]: Received SIGRTMIN+20 from PID 178483 (plymouthd)`），
  但面板上没有出现 splash 内容（用户看到的是空白 + 光标）；
- 现网 plymouth 侧 `plymouth-start.service`/`plymouth-quit.service` 在正常运行期是 `inactive`，主题目录 `/usr/share/plymouth/themes/` 齐（含 `text`/`details`），**panel 上能否出图未取证**（需一次人眼在场）。
- **判定**：屏幕现象 = 上述「phoc 已退 + plymouth 没出图 + fbcon 光标」的组合，属**解释性结论（待目视一次确认）**，不影响 §0.1 的卡点判定。

### 0.4 为什么「关不掉机」：电源键短按在这次配置里本来就不关机

- 现网 logind 配置 `HandlePowerKey` = **`suspend`**（`busctl get-property org.freedesktop.login1 ... HandlePowerKey` → `s "suspend"`；`/etc/systemd/logind.conf` 的 `[Login]` 段无覆盖项）。
- 关机过程中按短按，logind 只记一行、不动作：
  `12:52:28.332414 systemd-logind[1342]: Power key pressed short.`
  `12:52:30.519626 systemd-logind[1342]: Power key pressed short.`
  `12:52:41.703603 systemd-logind[1342]: Power key pressed short.`
  → 三次都在 90 s 窗口内，**之后没有任何 suspend/reboot/poweroff 的后续 job 或日志**。
- **判**：用户「按了没反应」= 设计使然（短按 = suspend，且关机中 suspend 请求被丢弃）；**只有长按（硬件 ~10 s）能断电**，用户最后就是这么做的（12:52:43 日志截断 + 无 `CLEAN-STOP` 标记）。

### 0.5 建议修法（排序见 §4）

- **首选 C1（低风险、改动最小）**：加一个只在关机时执行的 oneshot unit，在 `shutdown.target` 之前把
  `gnome-session-init-worker` **直接 SIGKILL**，让 scope 的 cgroup 立刻空 → 90 s 停顿变 ~0 s。
- 次选 C2：`/etc/systemd/system.conf` 设 `DefaultTimeoutStopSec=15s`（全局兜底，风险见 §4.2）。
- 并行 C3：按「能力缺口默认上游化」把 `gnome-session-init-worker` 收到 SIGTERM 不退出这件事报给 GNOME（§4.3）。

---

## §1 boot -1 关机阶段时序表（12:52:10 → 12:52:43.523 末行）

> 复跑命令（全部只读）：
> ```
> ssh root@192.168.7.1 'journalctl -b -1 --since "2026-12-08 12:52:10" _PID=1 --no-pager -o short-iso-precise'
> ssh root@192.168.7.1 'journalctl -b -1 --since "2026-12-08 12:49:00" --no-pager -q --grep="reboot|logind|Power key"'
> ssh root@192.168.7.1 'journalctl -b -1 -n 80 --no-pager -o short-iso-precise'
> ```

| 时间（+08:00） | PID | 事件（原始行摘） | 判读 |
|---|---|---|---|
| 12:52:13.284701 | logind 1342 | `reboot requested from client PID 1878 ('gnome-session-s') (unit user@1001.service)` | 触发源 = GNOME 会话里的「重启」（`gnome-session-service`），不是 `systemctl` |
| 12:52:13.312808 | logind 1342 | `System is rebooting.`（同秒还有 `The system will reboot now!`） | 进入 shutdown 事务 |
| **12:52:13.329520** | **systemd[1]** | **`Stopping session-c1.scope - Session c1 of User xuqianhui1001...`** | **← 卡点 job 的开始（本 boot 第一条 shutdown 行）** |
| 12:52:13.333–13.547 | systemd[1] | 大批 `Stopping …/Stopped …`（bluetooth/timers/usb-gadget/getty/ssh/NM 相关等，约 100 行） | 与 shutdown.target 冲突的 unit 全部**并行**停 |
| 12:52:13.4 秒内 | kernel | 49 条 `EXT4-fs (loopN): unmounting filesystem 7d1522e1-…` | droidloom cell 的 loop 卸载，**1 秒内做完** |
| 12:52:13.411082 | systemd[1] | `Stopped target graphical.target` | — |
| 12:52:13.413996 → 13.495584 | systemd[1] | `Stopping droidloomd.service` → `droidloomd.service: Deactivated successfully.` | **82 ms**，不是卡点 |
| 12:52:13.446051 / .446516 | systemd[1] | `Stopped target multi-user.target` / `Stopped target getty.target` | — |
| 12:52:13.468162 → 14.227054 | systemd[1] | `Stopping lxc.service` → `Stopped lxc.service` | **41 ms**，不是卡点 |
| 12:52:13.533096 | systemd[1] | `Stopped lxc-monitord.service` | **1 ms** |
| 12:52:14.227054–14.366099 | systemd[1] | `Stopped target nss-lookup.target` → … → `Stopped NetworkManager-wait-online.service` → **`Stopped target network-online.target`（12:52:14.365992）** | **systemd[1] 的最后一条日志** |
| 12:52:14.267753 → 14.314802 | systemd[1] | `Stopping lxcfs.service` → `lxcfs.service: Main process exited, code=exited, status=1/FAILURE` → `Stopped lxcfs.service` | **47 ms**；`fusermount: failed to unmount /var/lib/lxcfs: Invalid argument`（12:52:14.305474）不影响 |
| 12:52:14.306462 | systemd[1] | `Starting plymouth-reboot.service - Show Plymouth Reboot Screen...` | 屏幕进入 splash 阶段（但面板没出图，见 §0.3） |
| 12:52:14.318880 | systemd[1629]（user mgr） | `Stopped droidloom.service - Droidloom Android application runtime.`（`Failed with result 'exit-code'`） | 用户侧 droidloom 运行时已停 |
| 12:52:14.319090–319164 | systemd[1629] | `Closed droidloom-audio.socket` / `-devices.socket` / `-gpu.socket` | socket 收在运行时之后，**毫秒级** |
| 12:52:14.324031 | systemd[1629] | `Started gnome-session-restart-dbus.service - Restart DBus after GNOME Session shutdown.` | GNOME 关机路径正常动作（干净重启里同样出现） |
| 12:52:14.344–347 | dbus 1038 | `Refusing activation, D-Bus is shutting down`（×5，rtkit） | 系统 bus 已在收尾 |
| **12:52:14.352621** | **systemd[1629]** | **`Reached target sound.target - Sound Card.`** | **user manager 的最后一条日志**（干净重启里也是这一行为界，之后同样静默 89 s） |
| 12:52:19.5 / 25.5 / 31.5 / 37.5 / 43.5 | PID 1789 | `audio-share-client-run[1789]: [as-client] cannot connect TCP 192.168.7.9:65530`（每 6 s 一条） | 是 90 s 窗口内**唯一的日志流量**；说明 session scope 里还有进程活着（含这个 python 包装器） |
| 12:52:28.332 / 30.519 / 41.703 | logind 1342 | `Power key pressed short.` ×3 | 用户按键；**无任何后续动作**（短按=suspend，关机中丢弃） |
| **12:52:43.523051** | 1789 | 末行（同上 as-client 重连失败） | **物理断电时刻**；`/root/powerlog.txt` 无对应 `CLEAN-STOP` 行 ⇒ 非用户态干净关机 |

### 1.1 卡点自证的「缺行」清单（都是干净重启里**有**、boot -1 里**没有**的行）

> 口径：**只看系统管理器 `_PID=1`**。不筛 PID 会被大量 **per-ssh 会话的 user manager** 骗到 ——
> 每个 root ssh 登录都会起一个 `user@0.service`（`systemd[5232]`、`systemd[9478]`… 之类高 PID），
> 它自己退出时会打一行 `Reached target shutdown.target - Shutdown.`（boot -1 里共 **25** 条这类行，全部是它们，不是系统关机）。
> 计数复跑：`journalctl -b -1 _PID=1 -q --grep="Reached target shutdown.target|Reached target reboot.target|systemd-shutdown" | wc -l`
> → **boot -1 = 0，boot -3 = 2**。

```
# boot -3（干净）：
09:12:52.129150 systemd[1]: session-c1.scope: Stopping timed out. Killing.
09:12:52.129465 systemd[1]: session-c1.scope: Killing process 1839 (gnome-session-i) with signal SIGKILL.
09:12:52.133238 systemd[1]: Stopped session-c1.scope - Session c1 of User xuqianhui1001.
09:12:52.442176 systemd[1]: Stopped user@1001.service - User Manager for UID 1001.
…
09:12:52.922618 systemd[1]: Reached target shutdown.target - System Shutdown.
09:12:52.922821 systemd[1]: Reached target reboot.target - System Reboot.
09:12:53.050821 systemd-journald[535]: Journal stopped          ← CLEAN-STOP 2026-12-08 09:12:52 存在

# boot -1（本次）：以上 6 类行一条都没有；末行停在 12:52:43.523051，/root/powerlog.txt 里没有 b459a9c4-… 的 CLEAN-STOP
```

### 1.2 按干净 boot 外推 boot -1 的「本该发生」时间点

`12:52:13.329` + **90.0 s** ≈ **`12:53:43.3`** 出现 `session-c1.scope: Stopping timed out. Killing.` → 之后 ~1 s 内
`user@1001` 停 → `shutdown.target` → `reboot.target` → `systemd-shutdown`。
**用户在第 30.19 s（12:52:43）长按断电，正好落在窗口的 33% 处。**

---

## §2 单元配置面（现网实测）

> 复跑：`systemctl show -p Id,ActiveState,TimeoutStopUSec,KillMode,KillSignal,Requires,After,Before,Conflicts <unit>`
> ＋`systemctl cat droidloomd.service` ＋`grep -rn DefaultTimeoutStopSec /etc/systemd/`

### 2.1 关键 unit

| unit | ActiveState（现在） | TimeoutStopUSec | KillMode | 与 shutdown 的关系 | boot -1 实测停用耗时 |
|---|---|---|---|---|---|
| **`session-c1.scope`** | active（phosh 会话） | **1min 30s** | **control-group** | 由 logind 创建，默认依赖含 `Conflicts=shutdown.target` | **>30.19 s（被截断）；干净 boot 90.0–90.2 s** |
| `user@1001.service` | active | **2min** | mixed | `Conflicts=shutdown.target`、`Before=session-c1.scope` | 干净 boot 里在 scope 之后 **~0.3 s** |
| `user-runtime-dir@1001.service` | active(exited) | 1min 30s | control-group | `Conflicts=shutdown.target` | 干净 boot ~20 ms |
| `systemd-user-sessions.service` | active(exited) | 1min 30s | control-group | `Before=session-c1.scope user@1001.service shutdown.target` | 干净 boot 数十 ms |
| `droidloomd.service` | active | **20 s**（自带） | mixed，`OOMPolicy=continue`，`Delegate=memory pids`，`Restart=on-failure` | `Conflicts=shutdown.target`、`Before=shutdown.target` | **82 ms** |
| `droidloom-{audio,devices,gpu}.socket`（**user** unit） | 由 user manager 持有 | 1min 30s（user 默认） | — | `PartOf=droidloom.service`、`RemoveOnStop=true` | 与 `droidloom.service` 同批关闭，毫秒级 |
| `lxc.service` / `lxcfs.service` / `lxc-monitord.service` | active | 各 1min 30s | control-group / **process**（lxcfs） | 各带 `Conflicts=shutdown.target` | 41 ms / 47 ms / 1 ms |
| `gnome-session-restart-dbus.service`（user unit，`Type=notify`，`Slice=-.slice`，`DefaultDependencies=no`） | 关机时才起 | 1min 30s | control-group | `ExecStart=/usr/libexec/gnome-session-ctl --restart-dbus` | 干净 boot 里 `Started` 后就不再变化（常驻到 manager 退出），**不是**卡点（两次干净 boot 同样如此） |

### 2.2 超时口径

```
$ grep -rn "TimeoutStop" /etc/systemd/system.conf /etc/systemd/user.conf
/etc/systemd/system.conf:52:#DefaultTimeoutStopSec=90s      ← 只有注释，未改
/etc/systemd/user.conf:32:#DefaultTimeoutStopSec=90s        ← 只有注释，未改
$ systemctl show -p TimeoutStopUSec session-c1.scope
TimeoutStopUSec=1min 30s
```
⇒ **没有任何本地覆盖**；`session-cN.scope` 的 90 s 就是 systemd 编译默认值。

### 2.3 droidloom 停止路径实际做了什么（回答「是不是停止脚本卡住」）

`systemctl cat droidloomd.service`：**没有 `ExecStop`/`ExecStopPost`**，只有
`Type=simple` + `ExecStart=/usr/bin/droidloomd` + `TimeoutStopSec=20s` + `KillMode=mixed` + `OOMPolicy=continue`
⇒ 停 = systemd 直接 SIGTERM 主进程（+超时 SIGKILL），实测 **82 ms** 完事（`12:52:13.413996` → `12:52:13.495584`）。
用户侧 `droidloom.service`（Android 运行时）走的是 GNOME 会话关机，`12:52:14.318880` 停完（`Failed with result 'exit-code'` 是它在关机时的既有返回值，见 #854 类记录，不阻塞）。
**结论：droidloom / LXC 停止路径不是卡点，不需要「关机前先停 cell」的 hook。**

### 2.4 卡住进程的现场属性（boot 0 同型进程，只读采）

```
$ tr '\0' ' ' < /proc/1794/cmdline ; echo
/usr/libexec/gnome-session-init-worker phosh
$ ps -eo pid,ppid,stat,comm | grep gnome-session
   1794    1717 Sl+  gnome-session-i        ← PPID 1717 = /usr/bin/phoc -v -S -C /usr/share/phosh/phoc.ini -E gnome-session --session=phosh
$ grep -E "^(State|SigIgn|SigCgt)" /proc/1794/status
State:  S (sleeping)          SigIgn: 0000000000001000   SigCgt: 0000000100004003
$ cat /proc/1794/cgroup
0::/user.slice/user-1001.slice/session-c1.scope
$ ls -l /proc/1794/fd/8
8 -> /run/user/1001/gnome-session-leader-fifo
$ strings /usr/libexec/gnome-session-init-worker | grep -i fifo
mkfifo / gnome-session-leader-fifo / Failed to create leader FIFO / Failed to watch systemd session: FD is not a FIFO
$ dpkg -S /usr/libexec/gnome-session-init-worker ; dpkg -V gnome-session-bin
gnome-session-bin: /usr/libexec/gnome-session-init-worker      ← 上游包文件，未被本地改过（dpkg -V 无输出）
```
- `SigCgt` 含 bit14 = **SIGTERM 是「已注册处理器」**（不是 `SigIgn`）⇒ 它**收到了** SIGTERM，但处理器**不会让它退出**；
- 它常驻 `poll()` 并持有 `/run/user/1001/gnome-session-leader-fifo` 的写端；
- 全机只有它一个进程在 scope 里活过 SIGTERM（两次干净 boot 的 `Killing process …` 行各只有一条，且都是它）。
- **上游层机制（未证，只作报告项）**：「退出时不处理 leader FIFO / 不响应 SIGTERM」的假设需要 GNOME 侧复现，见 §4.3。

---

## §3 四次 boot 对比表（重启 vs 关机同不同卡点）

> 复跑：`journalctl --list-boots --no-pager | tail`；逐 boot
> `--grep="System is rebooting|Stopping session-c[0-9]+\.scope|Stopping timed out|Reached target reboot.target|Journal stopped"`；
> 干净判据 = `journalctl -b N -n1` 是 `Journal stopped` **且** `/root/powerlog.txt` 里有该 boot_id 的 `CLEAN-STOP`。

| boot | boot_id | 关机起点（logind） | 结束时间 | 结束前最后事件 | 干净？ | `session-c*` 停用耗时 |
|---|---|---|---|---|---|---|
| **-4** | `0e9da951` | 2026-12-07 23:06:17.882 `System is rebooting` | 23:07:48.802 | `systemd-journald[530]: Journal stopped` + `CLEAN-STOP 2026-12-07 23:07:48` | **干净**（有 `Reached target reboot.target` + `systemd-shutdown: Rebooting.`） | **90.046 s**（SIGKILL `gnome-session-i` 691470 后才动） |
| **-3** | `838755cd` | 2026-12-08 09:11:21.883 `System is rebooting` | 09:12:53.051 | `Journal stopped` + `CLEAN-STOP 2026-12-08 09:12:52` | **干净** | **90.233 s**（SIGKILL `gnome-session-i` 1839） |
| **-2** | `6b2a79d2` | 2026-12-08 09:14:32.821 `System is rebooting` | 09:14:34.031 | `Journal stopped` + `CLEAN-STOP 2026-12-08 09:14:33` | **干净**（全程 **1.21 s**） | 无桌面会话 ⇒ 没有 `session-c*.scope` 停用行（对照：无 phosh 时不卡） |
| **-1** | `b459a9c4` | 2026-12-08 12:52:13.313 `System is rebooting` | 12:52:43.523（截断） | `audio-share-client-run[1789]: cannot connect TCP` | **不干净**（无 `CLEAN-STOP`、无 `shutdown.target`/`reboot.target`/`systemd-shutdown`） | **>30.19 s（截断，处在 90 s 窗口的 33%）** |

**判「重启」与「关机」是否同一个卡点：同一个。**
理由（结构性，不依赖这一次的运气）：
- `session-c1.scope` 的停用是 `Conflicts=shutdown.target` 触发的，**在 `shutdown.target` 之前的公共前置段**；
  `reboot.target` 与 `poweroff.target` 都排在它后面（boot -2/-3/-4 的 `Reached target shutdown.target` → `final.target` → `reboot.target` 顺序为证）。
- 所以**关机（poweroff）会付同一笔 90 s**；本次没有 poweroff 的样本，但路径共享这一点是 unit 依赖定的，不是观测巧合。
  → 记为「结构性推论（强）」，如需实证，见 §5 的人工项（关机一次看串口）。

**附带判据**：`/root/powerlog.txt` 的最后 12 条 `CLEAN-STOP` 里，`12-08 09:12:52` / `09:14:33` / `12-07 23:07:48` 均在位，
**唯独没有 `b459a9c4-…`** ⇒ 客观坐实「boot -1 = 物理断电，不是用户态关机」。

---

## §4 修复候选与验法（按风险从低到高；**验法均不需要重启**）

### 4.1 C1（首选，低风险）：关机时先 SIGKILL 掉 `gnome-session-init-worker`

**改什么**（新增 1 个 unit，不动任何现有 unit）：

```ini
# /etc/systemd/system/elden-session-init-worker-reap.service
[Unit]
Description=Kill the orphaned gnome-session-init-worker before it burns the 90s scope stop timeout
# 生成方式建议与 elden-powerlog 相同（packaging/elden-userland/services.tsv 的 shutdown 类），
# 命名/字段沿用 elden-powerlog.service 的形状（DefaultDependencies=no / Before=shutdown.target / RemainAfterExit=yes）
DefaultDependencies=no
After=local-fs.target
Before=shutdown.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh -c 'pkill -KILL -f "[g]nome-session-init-worker" || true'

[Install]
WantedBy=reboot.target poweroff.target halt.target
```

**为何能解开**：`session-c1.scope` 的 stop job 唯一等的就是 cgroup 清空；`gnome-session-init-worker`
是唯一不退出的成员（§2.4）。提前 SIGKILL 它 ⇒ cgroup 立刻空 ⇒ job 在毫秒级完成，90 s 窗口消失。
它排进 shutdown 事务的时刻与 scope stop 同批（两者都 `Conflicts=shutdown.target`），`pkill` 一条命令约 1–3 ms，稳赢 90 s。

**为何安全**：
- 只在**关机路径**触发（`WantedBy=reboot/poweroff/halt.target`），正常运行期不执行；
- 被杀的进程在关机路径里本来就是「等 90 s 后被 SIGKILL」的同一进程 —— 只是把 SIGKILL 提前，
  **不改变终态**（两次干净重启的终态就是「SIGKILL 它」）；
- 模式用字符组 `[g]nome-session-init-worker` 避免 `pkill -f` 自匹配（PITFALLS 的 pkill-self-match 类问题）；
- 若某天该进程不再出现，`|| true` 让 unit 仍成功，不会把 `shutdown.target` 拖红。

**验法（不重启）**：
1. `pgrep -a -f "[g]nome-session-init-worker"` —— 现网已实测**只命中 1 条**：`1794 /usr/libexec/gnome-session-init-worker phosh`，且不自匹配（同命令在 shell 里跑两次结果一致）。
2. `systemd-analyze verify /etc/systemd/system/elden-session-init-worker-reap.service` —— 语法/依赖检查（r63 未执行：边界禁止写设备）。
3. `systemctl cat` 后跑 `scripts/doctor` 的 unit 门（若已有同类门）。
4. **不需要重启的那一条真验证**：下一次**人工在场**的重启（§5）看串口有没有 `Job session-c1.scope/stop running`。

> 注意（诚实边界）：C1 **无法在不重启的前提下证明有效**——它只在 shutdown 事务里跑。
> 但「它能不能命中目标进程」这一半**已用 `pgrep` 在现网证明**（唯一命中、不自匹配）。

### 4.2 C2（次选，中风险）：全局下调 `DefaultTimeoutStopSec`

**改什么**：`/etc/systemd/system.conf` 里 `DefaultTimeoutStopSec=15s`（现为注释默认 90 s）。

**为何能解开**：`session-cN.scope` 的 `TimeoutStopUSec` 继承该默认 ⇒ 15 s 就到 SIGKILL，最坏把 90 s 压到 15 s。
**为何风险更高**：
- 影响**全部** unit（服务侧的 90 s 兜底也变 15 s）：`droidloomd` 自带 20 s 不受影响，但 fwupd/NetworkManager/`user@1001`
  这类「偶发慢停」会被提前 SIGKILL（丢状态、留脏 mount 的概率上升）；
- 属「掩盖症状」：真正不退出的进程依然不退出。
**验法（不重启）**：`systemctl show -p DefaultTimeoutStopUSec`（改后现查）；`systemd-analyze verify` 不覆盖此键，
故必须 `systemd-analyze` 之外再用一次「重启后 `journalctl -b -1 | grep "Stopping timed out"` 计数 = 0」验收。

### 4.3 C3（并行，零设备风险）：上游化 `gnome-session-init-worker` 的 SIGTERM 行为

**改什么**：向上游（gitlab.gnome.org/GNOME/gnome-session）报「`gnome-session-init-worker` 在会话结束时收到 SIGTERM 不退出，
导致 `session-*.scope` 的 stop job 恒烧满 `TimeoutStopSec`」，按 AGENTS「能力缺口默认上游化」立项；
本机 C1 只作「上游未合入前的临时手段」并列记录。
**为何能解开（上游层）**：修好它，任何用 GNOME 会话的 systemd 系统都不再每关机多付 90 s（不止我们这块板）。
**验法（不需要我们重启）**：在 **QEMU/本机** 用同一 gnome-session 版本起 phosh 会话 → `systemctl --user exit` 或
`systemctl restart user@1000` → 量 `session-cN.scope` 停用耗时；< 2 s 即证上游已修/已规避。
**证据包**：§2.4 的 `/proc/<pid>/status`（SigCgt 含 SIGTERM）+ `fd/8 -> gnome-session-leader-fifo` + 两次 boot 的 `Killing process … (gnome-session-i)` 行。

### 4.4 非候选（说明为什么不做）

- **「关机前先停 droidloom cell」的 hook**：不需要 —— droidloomd/lxc* 全部毫秒级停完（§2.1）。
  若仍想加防御性 hook，形状应是 `droidloomd.service` 的 drop-in：`[Service] TimeoutStopSec=5s`（它已自带 20 s，实测 82 ms，收益≈0）。
- **调 `HandlePowerKey=poweroff`**：会把「短按=suspend」的日常行为改掉，属产品决策，且**不改** 90 s 窗口（关机中短按依旧被丢弃）。仅记为文档/说明项（§5）。

---

## §5 待人工项

| # | 事项 | 为什么必须人 | 验收判据 |
|---|---|---|---|
| H1 | **一次真重启**（或关机），且**串口 reader 开着**（`/var/log/elden-serial/ttyACM0.log`；本次缺口的直接原因：reader 在 `12:35:51` 关闭、`13:50:56` 才重开，**整个关机窗口没有串口记录**） | 重启必须人在场（起不来谁按键）；r63 边界禁止 reboot | ①串口出现/消失 `Job session-c1.scope/stop running`；②`journalctl -b -1 \| grep -c "Stopping timed out"` = 0（C1/C2 生效后）；③`/root/powerlog.txt` 新增该 boot_id 的 `CLEAN-STOP`；④人眼：屏幕空白+光标的持续时间（改前 ~90 s，改后应 <5 s） |
| H2 | **目视确认 splash**：关机/重启时面板到底出不出 plymouth 图 | 只能人眼看 | 「空白+光标」是否消失；若仍空白但总时长 <5 s，可接受 |
| H3 | **确认「关机（poweroff）」走同一笔 90 s**（结构性推论，无 08 号样本） | 需一次在场关机 | 串口同样出现 `Job session-c…/stop running` |
| H4 | **#829 的 PITFALLS 行需要更正**（`user-runtime-dir@0` / lxcfs 是误归因） | r63 边界禁改 `PITFALLS/**` | 由主代理按 §0.2 的表改写该条 |
| H5 | **用户侧操作口径**：短按电源 = `HandlePowerKey=suspend`（日常就是待机），**关机中短按一律无效**；「关不掉机」请长按 ~10 s 硬件断电 | 用户习惯/手册 | 写进 `DEVICE/README.md` 或用户手册（需主代理/用户裁决） |

### 取证缺口（本次没能拿到的东西）

- **串口**：`12:35:51`–`13:50:56` reader 关闭 ⇒ boot -1 的关机没有内核/控制台视图
  （boot -3 那次有，正是它给出了 `Job session-c1.scope/stop running (1min 29s / 1min 30s)` 这条决定性证据）。
- **断电前最后 60 s 的内核态**：pstore/ramoops 不跨复位（`record_size=0`），且日志只到 +30 s。
- **「永久挂死」与「90 s 后自愈」的区分**：boot -1 无 ≥90 s 的观测窗口，无法证明它过了 90 s 仍不动；
  以 `gnome-session-init-worker` 两次都被 SIGKILL 后立即续走的事实看，**倾向「90 s 后自愈」**，但未证。

---

## 附：复跑命令清单（全部只读）

```sh
R='ssh -o BatchMode=yes root@192.168.7.1'
# 1) boot 清单与干净判据
$R 'journalctl --list-boots --no-pager | tail -12; grep -n CLEAN-STOP /root/powerlog.txt | tail -12'
# 2) boot -1 关机时序（PID1 / logind / 末 80 行）
$R 'journalctl -b -1 --since "2026-12-08 12:52:03" _PID=1 --no-pager -o short-iso-precise'
$R 'journalctl -b -1 --since "2026-12-08 12:49:00" --no-pager -q --grep="reboot|logind|Power key"'
$R 'journalctl -b -1 --no-pager -o short-iso-precise -n 80'
# 3) 卡点自证（干净 boot 对照）
$R 'journalctl -b -3 --no-pager -q -o short-iso-precise --grep="session-c[0-9]+\.scope|Stopping timed out|Killing process"'
$R 'journalctl -b -4 --no-pager -q -o short-iso-precise --grep="session-c[0-9]+\.scope|Stopping timed out|Killing process"'
# 4) 单元配置面
$R 'for u in droidloomd.service lxc.service lxcfs.service lxc-monitord.service systemd-user-sessions.service user@1001.service session-c1.scope; do systemctl show -p Id,TimeoutStopUSec,KillMode,Requires,After,Before,Conflicts "$u"; done'
$R 'grep -rn "TimeoutStop" /etc/systemd/system.conf /etc/systemd/user.conf'
$R 'systemctl cat droidloomd.service'
# 5) 卡住进程现场
$R 'pgrep -a -f "[g]nome-session-init-worker"; grep -E "^(State|SigIgn|SigCgt)" /proc/$(pgrep -f "[g]nome-session-init-worker" | head -1)/status'
# 6) 串口（主机侧）
sed 's/\x1b\[[0-9;]*[a-zA-Z]//g; s/\r//g' /var/log/elden-serial/ttyACM0.log | grep "Job .*/stop running"
```

---

## §6 已落修法（L0 复核后执行，2026-12-08 14:30 CST）

**C1 已实施并启用**：新 shutdown 类服务 `elden-reap-session-worker`。

| 面 | 内容 |
|---|---|
| 源（SSOT） | `packaging/elden-userland/services.tsv` 一行（`class=shutdown`，`WantedBy=poweroff.target reboot.target halt.target`） |
| 脚本 | `packaging/elden-userland/files/usr/local/sbin/elden-reap-session-worker.sh`（10 s 宽限 → `pkill -KILL -f '[g]nome-session-init-worker'`；带 `--check` 只报不杀） |
| 渲染 | `python3 tools/render.py` ⇒ `out/units/systemd/elden-reap-session-worker.service`（形状与 `elden-powerlog` 逐字同构：`DefaultDependencies=no` + `Before=shutdown.target` + `WantedBy=…target`） |
| 部署 | `scp` 脚本 → `/usr/local/sbin/`（755）、unit → `/etc/systemd/system/`；`daemon-reload` + `systemctl enable`（`poweroff/target.wants/` 与 `reboot.target.wants/`、`halt.target.wants/` 三处链接已建） |
| 判据（不需要重启的部分） | `systemd-analyze verify` 无告警；`is-enabled` = `enabled`；`/usr/local/sbin/elden-reap-session-worker.sh --check` = **命中 1794**（现网唯一 `gnome-session-init-worker phosh`）且**不杀**；`systemctl show` = `Before=shutdown.target`、`DefaultDependencies=no` |
| 回滚 | `systemctl disable --now elden-reap-session-worker` + 删 `/etc/systemd/system/elden-reap-session-worker.service` 与 `/usr/local/sbin/elden-reap-session-worker.sh` |

**为什么杀它不会丢会话收尾**：日志里 `gnome-session-shutdown.target` 在 `12:52:14` 就已 reached（应用侧
shutdown 已走完），卡的是之后的 scope stop job；且两次干净重启里 SIGKILL 后 2–4 ms 就续走。

**仍未证的一条**（必须人工）：真重启一次，`journalctl -b -1 | grep -c "session-c1.scope: Stopping timed out"` 应为 0，
关机墙钟从 ~90 s 降到 <15 s。**这次重启必须有人在物理现场**（配置没生效时可长按）。

## §7 回访（14:30，用户重启后）：§6 的 C1 **没生效**，真修法是 `DefaultTimeoutStopSec=15s`

- 回归现象：能正常关机了，但 journal 仍 `job session-c1.scope/stop 卡住、耗尽 90 s`。
- 时序原因：`Stopping session-c1.scope` 在 **14:28:57** 就开始等，而我们的 shutdown 服务
  直到 **14:30:28**（scope 被 90 s 超时杀掉之后）才 `Starting` ⇒ `WantedBy=poweroff.target` 太晚。
- 落地：`/etc/systemd/system.conf` → `DefaultTimeoutStopSec=15s`（备份 `systemd.conf.bak-r63-20261208`）。
  证据：4 次 boot 共 694 次停止事件，除 session scope 外最长 **1 s**。
- **端到端验证（无需重启）**：探针服务忽略 SIGTERM，`systemctl stop` 计时 —— 改前 90 s、改后 **15 s**；
  `busctl … DefaultTimeoutStopUSec` = `15000000`；已存在的 `session-c1.scope` 也变为 15 s
  ⇒ 下次关机应从 ~90 s 降到 ~15 s。
- 新坑：值行带行内注释会让 systemd 解析失败并**静默回落 90 s**（`cat-config` 看着对、`busctl` 才知道）。
- 回滚：恢复 `system.conf.bak-r63-20261208` + `systemctl daemon-reexec`。
