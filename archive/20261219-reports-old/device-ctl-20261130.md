# device-ctl — 平板统一控制 CLI（工单 B 落地报告）

- 日期：2026-11-30
- 产物（只动了这三个文件）：
  - `scripts/device-ctl`（新建；统一控制 CLI，可执行）
  - `scripts/device-ctl-selftest.sh`（新建；离线自检入口）
  - `archive/20261219-reports-old/device-ctl-20261130.md`（本报告）
- 未 git commit；未改设备分区/配置；未改动其它文件。
- 目标：消灭「只能物理按键」的日常阻塞——点按/滑动/解锁/输入/截图/看进程/进 fastboot 一条命令可达。

## 0. 设计要点（实现契约）

| 项 | 实现 |
|---|---|
| SSH 选项/默认目标 | 复用 `scripts/lib-ssh.sh`（`TAB`/`SSH_OPTS`/`S_TIMEOUT` 单一来源），不另写一套 |
| 设备串行化 | 复用 `scripts/lib-device-lock.sh`：`need_device()` 里 `device_lock_acquire`（fd 9 持锁到进程退出）；`--dry-run`/`--selftest`/`help`/无 `--yes` 的 `boot-bootloader` 不取锁 |
| 远端命令 | 全部经 `rrun()`/`rscp()`，统一 `timeout -k 5 <tmo>` 包住；每条执行的命令写 `out/device-ctl/<ts>/cmd.log` |
| 软路径进 bootloader | 复用 `scripts/lib-soft-bootloader.sh`（`soft_to_bootloader` + 失败文案 `bl_phys_hint`）；该库在**加载时**会用自己的 `$1` 判 `--selftest` 并 `exit`，因此本脚本只在函数里加载它（`load_soft_bl`），不能顶层 source |
| 触摸注入 | 设备端 `/usr/local/bin/uinput-touch`（`tools/uinput-touch.c` 的上机产物）；缺失时远端 `exit 127` → 宿主报错并提示 `--install-uinput`，**不自动装** |
| 键/文本注入 | 桌面用户身份（默认 uid 1001）+ `XDG_RUNTIME_DIR=/run/user/1001`、`WAYLAND_DISPLAY=wayland-0`、`YDOTOOL_SOCKET=/run/user/1001/.ydotool_socket` 下调 `ydotool` |
| 进程匹配 | 远端 `ps -eo comm \| grep -x -- '<pattern>'`；**不用 `-f`**（自匹配） |
| dry-run 纪律 | 只打印、不连设备、不建日志目录（`--selftest` 用 `DEVICE_CTL_OUT` 临时根断言） |
| 退出码 | 0 成功 / 1 执行失败 / 2 用法或未知子命令 / 3 未给 `--yes` |

## 1. 子命令表

| 子命令 | 作用 | 设备端动作 | 锁 | 备注 |
|---|---|---|---|---|
| `help` / `--help` | usage | 无 | 否 | rc=0 |
| `--selftest` | 离线自检（8 项） | 无 | 否 | 覆盖 usage/未知子命令 rc=2、dry-run×3、`boot-bootloader` rc=3、dry-run 不建日志目录 |
| `ssh <cmd...>` | 逃生口，任意远端命令 | 用户给的命令 | 是 | 参数原样交给 ssh（远端 shell 解析） |
| `ps <pattern>` | 精确匹配进程名 | `ps -eo comm \| grep -x -- <pattern>` | 是 | 无匹配 rc=1 并打印提示 |
| `grab [out.png]` | 截图 scp 回来 | `grim`（uid 1001）；首抓失败时先 `ydotool mousemove` 唤醒再抓一次 | 是 | 默认 `out/device-ctl/<ts>/grab.png`；打印路径+字节数 |
| `tap X Y` | 点按 | `uinput-touch tap X Y` | 是 | 缺二进制 → rc=1 + `--install-uinput` 提示 |
| `swipe X1 Y1 X2 Y2 [ms]` | 直线滑动 | `uinput-touch swipe ... <steps>` | 是 | `[ms]` 为轨迹时长，`steps = ms/20`（uinput-touch 每步 20 ms），默认 240 ms→12 步 |
| `arc X1 Y1 X2 Y2 [ms]` | 弧形滑动 | `uinput-touch hold-arc ... 0 <steps>` | 是 | `attach_ms=0`（不等 daemon）；bow 默认 = 25% 弦长（库默认） |
| `key <name\|KEYCODE>` | 单键 | `ydotool key <code>:1 <code>:0` | 是 | space=57（解锁锁屏）、back=158、enter=28、esc=1、tab=15 |
| `type <text>` | 输入文本 | `ydotool type -- <text>` | 是 | 文本单引号转义后传给远端 |
| `wait-ssh [secs]` | 轮询 SSH | 每 2 s 一发 `echo up` | 是 | 默认 30 s |
| `wait-fastboot [secs]` | 轮询 fastboot | 库 `sb_fb_alive`（`fastboot devices`） | 是 | 默认 `SOFT_BL_WAIT`=90 s |
| `boot-bootloader [--yes]` | Linux→bootloader（会重启） | 库 `soft_to_bootloader` | 是 | 无 `--yes` 时只打印并 **rc=3**；失败打物理键文案 |
| `--install-uinput` | 部署触摸注入器 | scp `out/tools/uinput-touch` → `install -m 0755` | 是 | 本地缺二进制则 rc=1 并指向 `tools/uinput-touch-build.sh`（不自动构建） |

## 2. 验收 1：`--selftest`（必须 rc=0）

```
$ bash scripts/device-ctl --selftest; echo rc=$?
[selftest] help PASS (rc=0)
[selftest] no-args-usage PASS (rc=2)
[selftest] unknown-subcommand PASS (rc=2)
[selftest] dry-run-tap PASS (rc=0)
[selftest] dry-run-grab PASS (rc=0)
[selftest] dry-run-boot-bootloader PASS (rc=0)
[selftest] boot-bootloader-needs-yes PASS (rc=3)
[selftest] dry-run-no-logdir PASS
== device-ctl selftest 8/8 PASS ==
rc=0
```

覆盖对照（要求项 → 断言）：
- usage / 未知子命令 rc=2 → `help`(0+含 `usage:`)、`no-args-usage`(2)、`unknown-subcommand`(2)
- `--dry-run` 对 tap/grab/boot-bootloader 各打印命令 → `dry-run-tap`（输出含 `uinput-touch tap 100 200`）、`dry-run-grab`（含 `grim`）、`dry-run-boot-bootloader`（含 `reboot`）
- `boot-bootloader` 无 `--yes` rc=3 → `boot-bootloader-needs-yes`
- 附加：`dry-run-no-logdir`（dry-run 不建日志目录 = 不碰设备）

入口脚本同样跑通：

```
$ bash scripts/device-ctl-selftest.sh -v
[selftest] help PASS (rc=0)
... (同上 8 项) ...
== device-ctl selftest 8/8 PASS ==
rc=0
```

## 3. 验收 2：`--dry-run tap 100 200`

```
$ bash scripts/device-ctl --dry-run tap 100 200; echo rc=$?
[dry-run] ssh -n root@192.168.7.1 'if command -v uinput-touch >/dev/null 2>&1; then uinput-touch tap 100 200; else echo '\''device-ctl: 设备端缺 uinput-touch（/usr/local/bin/uinput-touch）'\'' >&2; exit 127; fi'
rc=0
```

（远端命令里单引号按 `'\''` 转义，这是 ssh 传单参数的正常形态。）

其它 dry-run 采样：

```
$ bash scripts/device-ctl --dry-run swipe 100 200 300 400
[dry-run] ssh ... 'if command -v uinput-touch ...; then uinput-touch swipe 100 200 300 400 12; else ... exit 127; fi'
$ bash scripts/device-ctl --dry-run arc 100 200 300 400 600
[dry-run] ssh ... '... uinput-touch hold-arc 100 200 300 400 0 30 ...'
$ bash scripts/device-ctl --dry-run key space
[dry-run] ssh ... 'setpriv --reuid=1001 ... ydotool key 57:1 57:0'
$ bash scripts/device-ctl --dry-run grab
[dry-run] ssh ... 'setpriv ... bash -c '\''R=$1; grim "$R" || { ydotool mousemove -- 520 520; ydotool mousemove -- 480 480; sleep 1; grim "$R"; }; test -s "$R"'\'' _ /tmp/device-ctl-grab-<pid>.png'
[dry-run] scp root@192.168.7.1:/tmp/device-ctl-grab-<pid>.png <repo>/out/device-ctl/<ts>/grab.png
$ bash scripts/device-ctl --dry-run --install-uinput
[dry-run] scp <repo>/out/tools/uinput-touch root@192.168.7.1:/tmp/uinput-touch-install.<pid>
[dry-run] ssh -n root@192.168.7.1 'install -m 0755 /tmp/uinput-touch-install.<pid> /usr/local/bin/uinput-touch'
$ bash scripts/device-ctl --dry-run boot-bootloader
[dry-run] ssh -n root@192.168.7.1 'sync; systemctl reboot --reboot-argument=bootloader'   # 实际执行前会用 sb_reboot_cmd 探测 systemd 形态
$ bash scripts/device-ctl --dry-run          # 无子命令
（打印 usage）rc=2
```

## 4. 验收 3：实机只读两条（设备可达，已实测）

设备现态：`root@192.168.7.1`，内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`，`grim=/usr/bin/grim`、`ydotool=/usr/bin/ydotool`、`/usr/local/bin/uinput-touch`（777120 B）均在位。

```
$ bash scripts/device-ctl wait-ssh 20; echo rc=$?
[lock] acquired（1 pid=1524397）
ssh up（0s，root@192.168.7.1）
rc=0

$ bash scripts/device-ctl ps phosh; echo rc=$?
[lock] acquired（1 pid=1524430）
phosh
rc=0

$ bash scripts/device-ctl grab /tmp/device-ctl-smoke.png; echo rc=$?
[lock] acquired（1 pid=1524452）
failed to copy output DSI-1
grabbed: /tmp/device-ctl-smoke.png (97067 bytes)
rc=0
$ ls -l /tmp/device-ctl-smoke.png
-rw-r--r-- 1 xuqianhui xuqianhui 97067 Nov 30 16:06 /tmp/device-ctl-smoke.png
$ file /tmp/device-ctl-smoke.png
/tmp/device-ctl-smoke.png: PNG image data, 3040 x 1902, 8-bit/color RGBA, non-interlaced
```

读法：`failed to copy output DSI-1` 是**第一次 grim 打在熄屏态**（见 `scripts/wake-screen.sh` 的判据：熄屏时 DRM DPMS 仍 On，但合成器不出帧）；`grab` 随即用 `ydotool mousemove` 唤醒并重抓成功（97067 B，非全黑粗筛阈 60 KB 以上）。即该行是**预期内的唤醒重试**，不是失败。

补充只读实测（同样全部 rc 符合预期）：

```
$ bash scripts/device-ctl ps no-such-proc-xyz-42; echo rc=$?
[lock] acquired（...）
device-ctl: 无进程精确匹配 'no-such-proc-xyz-42'（rc=1）
rc=1

$ bash scripts/device-ctl ssh 'uname -r; cut -d. -f1 /proc/uptime'; echo rc=$?
[lock] acquired（...）
7.3.6-debug-vk189-suspend-ga6726a2def8f
72232
rc=0
```

日志落盘（`out/` 已被 `.gitignore` 忽略，不入库）：

```
$ cat out/device-ctl/20261130-160634/cmd.log
[2026-11-30 16:06:34] == device-ctl wait-ssh 20 ==
[2026-11-30 16:06:34] ssh -n root@192.168.7.1 :: echo up
[2026-11-30 16:06:34] == device-ctl ps phosh ==
[2026-11-30 16:06:34] ssh -n root@192.168.7.1 :: ps -eo comm | grep -x -- 'phosh'
[2026-11-30 16:06:34] == device-ctl grab /tmp/device-ctl-smoke.png ==
[2026-11-30 16:06:35] ssh -n root@192.168.7.1 :: setpriv --reuid=1001 ... bash -c '...grim...' _ /tmp/device-ctl-grab-1524452.png
[2026-11-30 16:06:36] scp root@192.168.7.1:/tmp/device-ctl-grab-1524452.png /tmp/device-ctl-smoke.png
[2026-11-30 16:06:36] ssh -n root@192.168.7.1 :: rm -f /tmp/device-ctl-grab-1524452.png
```

## 5. 未实测项（诚实列出）

- `tap` / `swipe` / `arc` / `key` / `type` 的**真实注入**：均为有副作用动作（会点 UI、解锁锁屏、往焦点窗口打字），本轮验收只要求只读两条，故只做了 dry-run 与设备端二进制在位确认（`/usr/local/bin/uinput-touch`、`ydotool` 均在）。注入链本身有仓内既有实测背书（`tools/uinput-touch.c` 注释里的 OSK/lisgd 语境、`scripts/wake-screen.sh` 已验证 `ydotool` 注入生效）。
- `boot-bootloader --yes` 的实跑：会重启离开 Linux，本轮不做（验收只要求「无 `--yes` rc=3」）。软路径判据 = PITFALLS #712，实现直接复用 `lib-soft-bootloader.sh` 的既有实测代码。
- `--install-uinput` 的实跑：设备端已是最新（2026-11-30 06:12 部署），无需重装；只验证了 dry-run 与本地缺件报错路径的分支逻辑。
- 缺 `uinput-touch` 时的 127 分支：设备端目前装了就触发不到，只做代码审阅 + 依赖远端 `command -v` 判据。

## 6. 已知限制（哪些动作仍必须人工）

1. **完全关机状态开机 / 深度挂死**：`device-ctl` 只能作用于「Linux 已起来且 SSH 通」或「已在 fastboot」的态；长按电源 10 s、音量下+电源进 fastboot 仍需人手（`boot-bootloader` 失败时打印的正是 `bl_phys_hint` 那份文案）。
2. **LOCK 屏/首次开机解锁**：`key space` 只能发 Space（57）；若锁屏要输 PIN，需 `type <pin>` 先确保输入焦点正确——焦点在锁屏输入框这一步仍是「看一眼屏」的人工确认（`grab` 可以把这一步远程化，但「输错 PIN 计数」后果由人判断）。
3. **熄屏态截图**：`grab` 会先唤醒再抓一次（副作用 = 屏幕亮起）；若唤醒后仍 `failed to copy output DSI-1`（DPU/合成器问题），只能人工看屏（`wake-screen.sh --check` 进一步定位）。
4. **手势语义依赖合成器**：`arc` 走 `hold-arc` 且 `attach_ms=0`；若目标场景需要 lisgd 之类 daemon「先认到新建的 evdev 节点」（`uinput-touch.c` 注释里 attach 等待的原因），需人工确认是否要改成带 attach 的形态。
5. **ydotool 造的是「鼠标+键盘」而非触摸**：phosh 只在「最后一次输入是触摸」时展开 OSK（`uinput-touch.c` 头注释），所以 `type` 不能替代 `tap` 来拉键盘；拉键盘仍用 `tap`。
6. **`wait-fastboot` 的 fastboot 探测**委托库 `sb_fb_alive`（`timeout 6 fastboot devices`，无 `-k`）；本脚本自己的 ssh/scp 调用全部带 `timeout -k 5`。为此段加 `-k` 属于改库，超出本工单允许的三个文件。
7. **多 agent 并发**：所有设备动作串行在 `/tmp/elden-device-root_192_168_7_1_.lock` 上（`LOCK_WAIT` 默认 300 s）；`wait-*` 也持锁（判据 = 统一「设备访问必须经 device-lock」），若另一 agent 长任务持锁，等待类命令会排队。
8. **`ps` 是 `grep -x` 精确匹配**：`ps phosh` 只中 `phosh`，不中 `phosh-xxx`；要模糊匹配请走 `ssh 'ps -eo comm | grep ...'` 逃生口（有意不让 `-f` 语义进来）。

## 7. 复核命令清单（可原样重跑）

```
bash scripts/device-ctl --selftest; echo rc=$?                      # 期望 8/8 PASS、rc=0
bash scripts/device-ctl-selftest.sh -v; echo rc=$?                  # 同上（入口脚本）
bash scripts/device-ctl --dry-run tap 100 200                       # 只打印，不连设备
bash scripts/device-ctl wait-ssh 20                                 # 期望 "ssh up"、rc=0
bash scripts/device-ctl ps phosh                                    # 期望输出 phosh、rc=0
bash scripts/device-ctl grab /tmp/device-ctl-smoke.png; ls -l /tmp/device-ctl-smoke.png
bash scripts/device-ctl boot-bootloader; echo rc=$?                 # 期望 rc=3（确认门），不重启
```

---

## 8. 工单 E：断言类子命令（`windows` / `assert-window` / `unlock` / `assert-color`）

- 日期/轮次：2026-11-30（同一报告续写；上文 §0–§7 为工单 B 原文，未删改）
- 只动了三个文件：`scripts/device-ctl`（扩展）、`scripts/device-ctl-selftest.sh`（入口注释 + `-h` 行号）、本报告（本节）。
- 未 git commit；未改设备分区/配置/包；设备侧只做了只读查询 + 一次正常 `unlock` 判定（未锁屏分支）。
- ⚠ 本节新增子命令后，**上文 §1 的「8 项」与 §7 的「期望 8/8 PASS」已被 26/26 取代**（§7 原文保留作沿革，现数看 §8.3）。

### 8.1 目的：把「看一眼屏」的验收变成 rc

工单 B 的 8 条子命令解决「能不能做一个动作」，本轮的 4 条解决「怎么**不用人看屏**就知道做成了」：

| 子命令 | 参数 | 设备侧动作 | rc 语义 | 锁 |
|---|---|---|---|---|
| `windows` | 无 | `setpriv … wlrctl toplevel list`（每次一行 `app_id: 标题` 原样输出） | 0 有输出；1 wlrctl 缺失（远端 127）/ 执行失败；2 多给参数 | 是 |
| `assert-window <ERE>` | 1 个 ERE | 同上取列表，宿主 `grep -E` | 0 命中（打印命中行）；1 未命中（打印当前列表）/ 0 个 toplevel；2 非 ERE 或多给参数 | 是 |
| `unlock` | 无 | 探针 = `loginctl show-session $(uid 会话…) -p LockedHint` + `gdbus … ScreenSaver.GetActive`；锁定则 `ydotool key 57:1 57:0`，每 1 s 复查 ≤15 s | 0 已解锁（`already unlocked`）或解锁成功（`unlocked（Ns）`）；1 无法判定 / 15 s 内仍锁屏；2 多给参数 | 是 |
| `assert-color X Y R G B [tol]` | 5–6 个非负整数（RGB ≤255，tol 默认 16） | `grim -`（整帧）到本地临时 PNG，宿主 `python3 + PIL` 取 `(X,Y)` 像素 | 0 每通道 `\|Δ\| ≤ tol`；1 越界/取帧失败/超容差（打印实际值）；2 参数不合法 | 是 |

纪律沿用现有约定：全部经 `device_lock_acquire`（fd 9）、全部远端调用包 `timeout -k 5 <tmo>`、每条执行落 `out/device-ctl/<ts>/cmd.log`；`--dry-run` 对 4 条新子命令都只打印命令（不连设备、不建日志目录，selftest 有断言）。

### 8.2 实现决定（都有实测依据）

1. **`assert-color` 不用 `grim -g` 取单像素，改为整帧 + 本地裁像素。**
   设备实测（`grim 1.4.0+ds-2+b2`）：
   - `grim -g 1x1+10+10` / `-g 10x10` / `-g 100x100+200+300` 全部 `invalid geometry`，`-g` 的语法是 slurp 口径 **`X,Y WxH`**（`-g '100,100 1x1'` → rc=0）。
   - 该坐标是 **logical**：`-g '100,100 1x1'` 返回的是 **3×3** PNG（输出被 `Scale: 3.000000` 放大；`-s 1` 才得 1×1），与本机 `Transform: 90` 叠加后，坐标还会和 `grab` 的 PNG（3040×1902，物理）差一层换算。
   - 于是断言坐标口径直接定为**与 `grab` 那张 PNG 同一像素空间**：`grim -` 整帧 → PIL 取 `(X,Y)`。代价 = 每次断言一次整帧传输（实测 325 080 B、约 1 s，与 `grab` 同量级），换来「坐标不用心算 scale/transform」。
   - 交叉核对：`grim -g '100,100 1x1'` 的 3×3 全为 `(40,40,44)`，同一帧 PNG 的 `(300,300)` 也是 `(40,40,44)` ⇒ `物理 = logical × 3` 在本机成立（结论只用于报告，代码不依赖它）。
2. **解码方案 = 宿主 `python3 + PIL`（实测 PIL 13.0.0 在位）。** 未实现 `xxd`/自解 PNG 兜底：缺 PIL 时 `pixel_rgb` 直接退出并打印 `apt install python3-pil`，不会静默把「解不出来」当「颜色不匹配」。
3. **锁屏判定以 `loginctl` 为准，`gdbus` 只当次选。** 设备实测：探针一条命令返回 3 个 `LockedHint=no`（uid 1001 的 3 个会话），而 `gdbus call --session … ScreenSaver.GetActive` 在同样环境下**无输出且 rc=1**（`XDG_RUNTIME_DIR` 已注入）⇒ 若只信 `GetActive` 会得到 `unknown`。故解析优先级 `LockedHint=yes/no` > `GetActive`，两者都没有才报 `unknown`（rc=1，**不盲注入**）。
   `unlock` 不输任何 PIN：本机 `passwd -S xuqianhui1001` = `NP`（§0 结论 4），锁屏 = 翻页，`Space`(57) 即解；PIN/人脸按 T79 裁决留人工。
4. **`assert-color` 不做 grab 那种 mousemove 唤醒。** `grab` 首次 `failed to copy output DSI-1` 后会 `ydotool mousemove` 唤醒再抓；断言场景不能这么做——挪指针会改 hover 像素，等于自己污染被断言的画面。屏熄时直接 rc=1 并提示先 `wake-screen.sh` / `grab` 唤醒（实测见 §8.5 最后一例）。
5. **0 个 toplevel 一律 rc=1。** `wlrctl` 在无窗口时输出为空，此时任何 ERE（含 `.*`）匹到「空行」都会假绿；`assert-window` 显式先判空，避免「窗口都不在却断言成功」。

### 8.3 验收 1：`--selftest`（26/26，必须 rc=0）

```
$ bash scripts/device-ctl --selftest; echo rc=$?
[selftest] help PASS (rc=0)
[selftest] no-args-usage PASS (rc=2)
[selftest] unknown-subcommand PASS (rc=2)
[selftest] dry-run-tap PASS (rc=0)
[selftest] dry-run-grab PASS (rc=0)
[selftest] dry-run-boot-bootloader PASS (rc=0)
[selftest] boot-bootloader-needs-yes PASS (rc=3)
[selftest] dry-run-windows PASS (rc=0)
[selftest] dry-run-assert-window PASS (rc=0)
[selftest] dry-run-unlock PASS (rc=0)
[selftest] dry-run-assert-color PASS (rc=0)
[selftest] dry-run-no-logdir PASS
[selftest] windows-stub PASS (rc=0)
[selftest] assert-window-hit PASS (rc=0)
[selftest] assert-window-miss PASS (rc=1)
[selftest] assert-window-bad-ere PASS (rc=2)
[selftest] assert-window-no-toplevel PASS (rc=1)
[selftest] windows-missing-wlrctl PASS (rc=1)
[selftest] unlock-already-unlocked PASS (rc=0)
[selftest] unlock-unknown-state PASS (rc=1)
[selftest] unlock-locked-then-open PASS (rc=0)
[selftest] unlock-still-locked PASS (rc=1)
[selftest] assert-color-hit PASS (rc=0)
[selftest] assert-color-tolerance-edge PASS (rc=0)
[selftest] assert-color-tolerance-over PASS (rc=1)
[selftest] assert-color-argc PASS (rc=2)
== device-ctl selftest 26/26 PASS ==
rc=0
```

新增 18 条（原有 8 条不变）全部**离线**：`ssh` 被换成 `$tmproot/bin/ssh` 桩（同 `lib-soft-bootloader.sh --selftest` 的打桩法），`DEVICE_LOCK` 指到临时文件，`DEVICE_CTL_OUT` 指到临时根 ⇒ 不碰设备、不碰真锁、不写仓库。

| 要求项 | 对应断言 |
|---|---|
| `windows`（`--dry-run` + 真实桩） | `dry-run-windows`（含 `wlrctl toplevel list`）、`windows-stub`（桩输出 `org.gnome.Settings: 设置`，rc=0）、`windows-missing-wlrctl`（桩 rc=127 → rc=1 + 「缺 wlrctl」） |
| `assert-window` 命中 / 未命中 | `assert-window-hit`（rc=0 且打印命中行）、`assert-window-miss`（rc=1 + 「断言失败」+ 当前列表）、`assert-window-bad-ere`（`[` → rc=2）、`assert-window-no-toplevel`（空输出 → rc=1） |
| `unlock` 已解锁分支（假响应） | `unlock-already-unlocked`（桩 `LockedHint=no` → `already unlocked`/rc=0）、`unlock-unknown-state`（空响应 → rc=1「无法判定」） |
| `unlock` 锁定分支（假响应，计数桩） | `unlock-locked-then-open`（第 1 次探针 `yes` → 注入 → 复查 `no` → `unlocked（0s）`/rc=0）、`unlock-still-locked`（`UNLOCK_WAIT=1` 恒 `yes` → rc=1「仍锁屏」） |
| `assert-color` 容差边界 | `assert-color-hit`（帧像素 `(100,150,200)` vs 同值/tol16）、`assert-color-tolerance-edge`（`\|Δ\|=16`、tol16 → rc=0）、`assert-color-tolerance-over`（`\|Δ\|=17` → rc=1） |
| 未知/多余参数退 2 | `unknown-subcommand`（原有）+ `assert-color-argc`（少给参数 rc=2）+ 手工核对：`windows extra`/`assert-window a b`/`assert-color 1 2 300 4 5`/`assert-color 1 2 3 4 5 x`/`unlock 5` 全 rc=2 |

`assert-color` 的离线用例走 `DEVICE_CTL_PX_PNG=<已知 1×1 PNG>` 这个**测试接缝**（跳过取帧、直接读该 PNG），因此容差边界是对**生产解码路径**（同一 `pixel_rgb`）做的，不是在测另一段逻辑。

### 8.4 验收 2：`--dry-run`（新子命令都只打印）

```
$ bash scripts/device-ctl --dry-run windows; echo rc=$?
[dry-run] ssh -n root@192.168.7.1 'command -v wlrctl >/dev/null 2>&1 || { echo '\''device-ctl: 设备端缺 wlrctl（应有 /usr/bin/wlrctl）'\'' >&2; exit 127; }; setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/run/user/1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 YDOTOOL_SOCKET=/run/user/1001/.ydotool_socket wlrctl toplevel list'
rc=0
```

采样其余三条：

```
$ bash scripts/device-ctl --dry-run assert-window 'phosh|Settings|设置'
[dry-run] ssh -n root@192.168.7.1 '… wlrctl toplevel list'
[dry-run] 本地：printf <上述输出> | grep -E -- 'phosh|Settings|设置'
$ bash scripts/device-ctl --dry-run unlock
[dry-run] ssh -n root@192.168.7.1 'loginctl show-session $(loginctl list-sessions --no-legend 2>/dev/null | awk '\''$2==1001 {print $1}'\'') -p LockedHint 2>/dev/null; setpriv … gdbus call --session --dest org.gnome.ScreenSaver … GetActive 2>/dev/null'
[dry-run] ssh -n root@192.168.7.1 'setpriv … ydotool key 57:1 57:0'
[dry-run] 轮询 ≤15s 复查 LockedHint（每 1 s 一次 ssh）
$ bash scripts/device-ctl --dry-run assert-color 1500 900 34 34 38
[dry-run] ssh -n root@192.168.7.1 'setpriv … grim -'   # stdout 直落 <repo>/out/device-ctl/<ts>/frame.png
[dry-run] 本地 python3+PIL 取 (1500,900) 像素，逐通道 |Δ| ≤ 16
```

### 8.5 验收 3：实机（只读 + 一次解锁判定）

设备现态：`root@192.168.7.1` 可达，内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`，`wlrctl`/`grim`/`loginctl` 均在位（`/usr/bin/…`），`wayland-0` 存在。

```
$ bash scripts/device-ctl windows; echo rc=$?
[lock] acquired（1 pid=2164322）
org.gnome.Settings: 设置
rc=0

$ bash scripts/device-ctl assert-window 'phosh|Settings|设置'; echo rc=$?
[lock] acquired（1 pid=2164361）
org.gnome.Settings: 设置
rc=0

$ bash scripts/device-ctl assert-window 'nosuch-app-id'; echo rc=$?     # 阴性对照
[lock] acquired（1 pid=2136635）
device-ctl: 断言失败：无 toplevel 匹配 /nosuch-app-id/（当前 1 个）
  current: org.gnome.Settings: 设置
rc=1

$ bash scripts/device-ctl unlock; echo rc=$?
[lock] acquired（1 pid=2164385）
already unlocked
rc=0
```

探针原文（同一命令手工跑，证明 `unlock` 判定的输入）：

```
$ ssh … 'loginctl show-session $(loginctl list-sessions --no-legend | awk '$2==1001 {print $1}') -p LockedHint; setpriv … gdbus call --session … GetActive'
LockedHint=no

LockedHint=no

LockedHint=no
（gdbus 那条无输出、rc=1 ⇒ 只靠 GetActive 会判 unknown，见 §8.2-3）
```

`assert-color`（屏亮时实测；参考帧 `grab` → `/tmp/dc-ref.png`，3040×1902，`(1500,900)` = `(34,34,38)`）：

```
$ bash scripts/device-ctl assert-color 1500 900 34 34 38 8; echo rc=$?
[lock] acquired（1 pid=2118655）
pixel (1500,900) = (34,34,38); want (34,34,38); tol 8; |Δ| = (0,0,0)
rc=0

$ bash scripts/device-ctl assert-color 1500 900 50 50 54 16; echo rc=$?   # |Δ|=16 = tol 边界
pixel (1500,900) = (34,34,38); want (50,50,54); tol 16; |Δ| = (16,16,16)
rc=0

$ bash scripts/device-ctl assert-color 1500 900 51 51 55 16; echo rc=$?   # |Δ|=17 越界
pixel (1500,900) = (34,34,38); want (51,51,55); tol 16; |Δ| = (17,17,17)
rc=1
device-ctl: 颜色断言失败（(34,34,38) 超出 (51,51,55) ±16）
```

屏熄（idle 后 `DPMS: Off`）时的行为——不唤醒、直接 rc=1 + 提示（本轮最后一跑正好是这个态）：

```
$ bash scripts/device-ctl assert-color 1500 900 34 34 38 8; echo rc=$?
[lock] acquired（1 pid=2166629）
failed to copy output DSI-1
device-ctl: 远端 grim 取帧失败（屏可能已熄：#464 DPMS Off；先 scripts/wake-screen.sh 或 device-ctl grab 唤醒，再重跑）
rc=1
```

> 副作用声明：为拿到 `assert-color` 的正例，本轮跑过一次 `device-ctl grab /tmp/dc-ref.png`（`grab` 自带 `ydotool mousemove` 唤醒）⇒ 屏被点亮过一次；此后屏又自己 idle 熄掉。未锁屏、未改任何设置。

### 8.6 未实测 / 已知限制（本节新增部分）

1. **`unlock` 的真实「锁定 → 解锁」未在设备上跑**：要造锁屏就得 `loginctl lock-session`，一旦我们的注入失效就把用户挡在锁屏外（只能人手），风险不成比例。真机只验了 `already unlocked` 分支；锁定分支由**计数桩离线覆盖**（`unlock-locked-then-open`：探针先 `yes` 后 `no`，日志可证是三段式 `探针 → ydotool key 57 → 探针`）。注入链本身有 T76 的 `Space` 实测背书（§4「矛盾与缺失证据」条目）。
2. **`unlock` 的成功判据是 `LockedHint`，不是「画面已翻页」**：若屏已熄而锁屏仍在，`loginctl` 状态与 `grim` 画面可能短暂不一致；要做画面级判据请串 `assert-color`/`grab`。
3. **`assert-color` 每断言一次整帧**（约 325 KB）：高帧率轮询不划算；要连拍做差分应走 `grab` + 本地 PIL，不要循环 `assert-color`。
4. **`assert-window` 依赖 wlr-foreign-toplevel**：只看得见 phoc 管理的 toplevel，**看不见 layer-shell 上的 OSK/锁屏页**（#755 同源），也读不到容器内（droidloom cell）的窗口 —— 容器侧仍走 `adb shell uiautomator dump`。
5. **`windows`/`assert-window` 的文本口径**：`app_id: 标题` 由设备侧 `wlrctl` 决定（本地化标题随语言变，如 `设置`）；ERE 里带中文时注意 ssh 传输是 UTF-8 原样（本轮实测命中）。
6. **缺 `python3-pil` 的分支只做了代码审阅**（宿主有 PIL ⇒ 触发不到）：`pixel_rgb` 里 `ImportError` 会 `sys.exit("… apt install python3-pil")`，`assert-color` 捕获后 rc=1 并原样打印。坐标越界分支已实测：
   ```
   $ DEVICE_CTL_PX_PNG=/tmp/fx.png bash scripts/device-ctl assert-color 5 5 1 2 3; echo rc=$?
   device-ctl: 坐标 (5,5) 越界，本次帧 1x1
   rc=1
   ```
7. **`unlock` 不处理「需要 PIN」的将来态**：本机 `passwd -S=NP`；若以后设了 PIN，`unlock` 只会发 Space 然后 15 s 后 rc=1（报「仍锁屏」），按 T79 裁决留人工，不尝试输 PIN。

### 8.7 本节复核命令清单

```
bash scripts/device-ctl --selftest; echo rc=$?                 # 期望 26/26 PASS、rc=0
bash scripts/device-ctl-selftest.sh; echo rc=$?                # 同上（入口脚本）
bash scripts/device-ctl --dry-run windows                      # 只打印
bash scripts/device-ctl --dry-run assert-window '.*'
bash scripts/device-ctl --dry-run unlock
bash scripts/device-ctl --dry-run assert-color 1500 900 34 34 38
bash scripts/device-ctl windows; echo rc=$?                    # 期望一行 "app_id: 标题"、rc=0
bash scripts/device-ctl assert-window 'phosh|Settings|设置'; echo rc=$?
bash scripts/device-ctl assert-window 'nosuch-app-id'; echo rc=$?   # 期望 rc=1（阴性对照）
bash scripts/device-ctl unlock; echo rc=$?                     # 未锁屏 → "already unlocked"、rc=0
bash scripts/device-ctl grab /tmp/ref.png && bash scripts/device-ctl assert-color 1500 900 34 34 38 8
```

## 9. 工单 K：a11y（AT-SPI）三子命令接入

- 日期：2026-11-30
- 只动了：`scripts/device-ctl`（新增 a11y 段 + usage/退出码/环境变量 + `--selftest` 22 条）、
  `scripts/device-ctl-selftest.sh`（只改文件头注释与 `-h` 的 sed 行范围）、本报告（末尾追加）。
- 未 git commit；未跑 `a11y-act … --yes`（下文「未实测」第 1 条）。

### 9.1 目的与接入点

`scripts/atspi-probe.sh` 已能按名字读设备 AT-SPI 树并按名字点动作（默认 dry-run，`--apply` 过白名单）。
本轮把它接进统一入口，好处只有一个：**同一个设备锁、同一套 rc 口径、同一份 `--selftest`**——
验收脚本不必再记两条命令的路径与语义。

三子命令都经 `probe_call()` 走 `scripts/atspi-probe.sh`，实现只有一份（沿用「不造第二个轮子」约定）。

### 9.2 子命令表

| 子命令 | 语义 | 设备侧动作 | 退出码 |
|---|---|---|---|
| `a11y-dump [--grep NAME] [--actions-only] [--app APP]` | 读 a11y 树（`depth\|app\|role\|name\|actions\|extents` 每行一节点） | 只读 | probe 原样：0/2/5（+ 无匹配时 list 仍 0，靠空输出判） |
| `a11y-act <NAME> [--app APP] [--yes]` | 按名字对**第一个**匹配节点发 `DoAction(0)` | 无 `--yes`：**不点**，只读一次树并打印将点击的节点；有 `--yes`：可能真点 | 无 `--yes` ⇒ **3**；有 `--yes` ⇒ probe 原样（3 白名单拒 / 4 无匹配 / 5 bus 不通 / 6 无动作） |
| `assert-a11y <NAME> [--app APP]` | 用 `a11y-dump --grep NAME` 的输出做存在性断言 | 只读 | 命中 0 / 未命中 1 / probe 报错原样（4/5/6） |

参数翻译是显式的（不 `eval`、不拼字符串）：

| 子命令参数 | 下发给 probe 的 argv |
|---|---|
| `a11y-dump --grep X --actions-only --app A` | `--list --grep X --actions-only --app A` |
| `a11y-act X`（无 `--yes`） | `--name X`（probe 自己就是 dry-run，**不带 `--apply`**） |
| `a11y-act X --yes` | `--name X --apply` |
| `assert-a11y X --app A` | 内部调 `a11y-dump --grep X --app A` ⇒ `--list --grep X --app A` |

### 9.3 安全闸（三道，全部有离线用例）

| 闸 | 在哪 | 表现 | 证据 |
|---|---|---|---|
| ① 外层确认门 | `device-ctl`（`YES != 1`） | 只跑 probe 的 dry-run（**不传 `--apply`**），打印将点击的节点 + 重跑命令，`rc=3`（与 `boot-bootloader` 同约定） | `a11y-act-no-yes-rc3` / `a11y-act-no-yes-no-apply`（argv 断言里**不得**出现 `--apply`） |
| ② probe 内白名单 | `scripts/atspi-probe.py` `whitelist_verdict()` | 只放 `app=phosh` 的「点击/click/press」动作；名字或动作名含 `关闭/close/退出/quit` 一律拒；`--apply` 时拒 ⇒ `rc=3` **原样透传** | `a11y-act-yes-rc3-passthrough`；实机：`a11y-act 关闭` 打印 `whitelist: REFUSED — '关闭' names a window-closing/quitting verb` |
| ③ 无动作节点 | `atspi-probe.py` `cmd_action()` | 匹配到但 `GetActions()` 为空 ⇒ `rc=6`（GTK4 行，#799） | 实机：`a11y-act 多任务` 的 probe 行 `rc=6` |

另外两道实现级别的约束：

- **不重复持锁**：`scripts/atspi-probe.sh` 自己经 `scripts/device-lock.sh` 取锁；a11y 子命令**不**调
  `need_device()`（同一 flock 由子进程等会自锁到 `LOCK_WAIT` 超时）。日志目录与 `cmd.log` 由
  `a11y_log_init()` 建，只写日志不取锁。
- **`--dry-run` 不碰设备**：三个子命令的 dry-run 分支都在 `probe_call()` 之前返回，`--selftest` 用
  「桩一次都没被调用」+「临时 `DEVICE_CTL_OUT` 未被创建」两条断言把这件事钉住。

### 9.4 验收 1：`--selftest`（48/48，必须 rc=0）

```
$ bash scripts/device-ctl --selftest; echo rc=$?
...
[selftest] dry-run-a11y-dump PASS (rc=0)
[selftest] dry-run-a11y-act-needs-yes PASS (rc=3)
[selftest] dry-run-assert-a11y PASS (rc=0)
[selftest] a11y-dry-run-no-call PASS (rc=0)
[selftest] a11y-dry-run-no-probe-call PASS
[selftest] a11y-dump-stub PASS (rc=0)
[selftest] a11y-dump-argv-passthrough PASS (argv='--list --grep 设置 --actions-only')
[selftest] a11y-dump-rc-passthrough PASS (rc=5)
[selftest] a11y-act-no-yes-rc3 PASS (rc=3)
[selftest] a11y-act-no-yes-no-apply PASS (argv='--name 设置')
[selftest] a11y-act-yes PASS (rc=0)
[selftest] a11y-act-yes-passes-apply PASS (argv='--name 设置 --apply')
[selftest] a11y-act-yes-rc3-passthrough PASS (rc=3)
[selftest] a11y-act-yes-refused-argv PASS (argv='--name 关闭 --apply')
[selftest] a11y-act-app PASS (rc=0)
[selftest] a11y-act-app-passed PASS (argv='--name 设置 --app phosh --apply')
[selftest] assert-a11y-hit PASS (rc=0)
[selftest] assert-a11y-miss PASS (rc=1)
[selftest] assert-a11y-probe-error PASS (rc=5)
[selftest] a11y-act-argc PASS (rc=2)
[selftest] assert-a11y-argc PASS (rc=2)
[selftest] a11y-dump-bad-opt PASS (rc=2)
== device-ctl selftest 48/48 PASS ==
rc=0
$ bash scripts/device-ctl-selftest.sh; echo rc=$?
== device-ctl selftest 48/48 PASS ==
rc=0
```

基线 26 条 + 本轮 22 条 = 48（要求 ≥34）。全部离线：`scripts/atspi-probe.sh` 换成 `$tmproot/bin/atspi-probe.sh`
桩（把收到的 argv 落盘，于是能断言 `--apply` 到底传没传），`ssh` 用既有桩，`DEVICE_LOCK`/`DEVICE_CTL_OUT` 指到 `mktemp -d`。

### 9.5 验收 2：`--dry-run a11y-act 关闭`

```
$ bash scripts/device-ctl --dry-run a11y-act 关闭; echo rc=$?
[dry-run] /home/xuqianhui/y700-elden/scripts/atspi-probe.sh --name 关闭   # 将点击的节点：去掉 --dry-run 才真读一次树（仍不点击）
device-ctl: a11y-act 会真的向设备发 AT-SPI DoAction(0)（点一下屏上的控件）。
  将执行：/home/xuqianhui/y700-elden/scripts/atspi-probe.sh --name 关闭 --apply
  闸门：probe 内白名单只放 app=phosh 的点击类动作（关闭/close/退出/quit 一律拒，rc=3）
  确认后重跑：/home/xuqianhui/y700-elden/scripts/device-ctl --yes a11y-act 关闭
rc=3
```

### 9.6 验收 3：实机只读（未跑任何 `--yes`）

树规模与工单背景一致（816 节点 / 211 个带动作；随后设备自己换了前台，第二次快照 759 / 193 —— **a11y 树是动态的**）：

```
$ bash scripts/device-ctl a11y-dump --actions-only | head -5
4|phosh|button|关闭|点击|-2147483648,-2147483648,26,26
8|phosh|button|管理隐藏的应用|点击|-2147483648,-2147483648,1,1
8|phosh|button|添加到收藏夹(F)|点击|-2147483648,-2147483648,1,1
8|phosh|button|卸载|点击|-2147483648,-2147483648,1,1
8|phosh|button|隐藏应用程序|点击|-2147483648,-2147483648,1,1
[atspi-probe] out=out/atspi-probe/20261130-170314 rc=0

$ bash scripts/device-ctl assert-a11y 设置; echo rc=$?
[atspi-probe] out=out/atspi-probe/20261130-170303 rc=0
1|gnome-control-center|window|设置|window.close,window.minimize,win.show-help-overlay,window.toggle-maximized,default.activate|0,0,1013,587
7|gnome-control-center|group|设置|-|0,0,253,587
rc=0

$ bash scripts/device-ctl assert-a11y 不存在的控件; echo rc=$?
[atspi-probe] out=out/atspi-probe/20261130-170205 rc=0
device-ctl: 断言失败：a11y 树里无名字含 '不存在的控件' 的节点（probe 空输出）
rc=1
```

白名单与「无动作」两条拒绝路径的实机形态（都是**只读**：这两次都没有 `--apply`）：

```
$ bash scripts/device-ctl a11y-act 关闭          # 屏幕上真有一个 phosh「关闭」按钮
node: app=phosh role=button name=关闭 bus=:1.145 path=/org/a11y/atspi/accessible/18 extents=-2147483648,-2147483648,26,26
actions: 点击
chosen: 点击 (index 0)
whitelist: REFUSED — '关闭' names a window-closing/quitting verb ('关闭')
dry-run: nothing sent (add --apply to fire DoAction 0)
[atspi-probe] out=out/atspi-probe/20261130-170137 rc=0
device-ctl: 上面 node:/actions:/chosen: 三行就是要点击的节点（未发 DoAction）
...（确认门文案）...
rc=3

$ bash scripts/device-ctl a11y-act 多任务            # GTK4 列表行（group，GetActions=[]）
[atspi-probe] out=out/atspi-probe/20261130-170314 rc=6
node: app=gnome-control-center role=group name=多任务 ... extents=0,0,760,587
atspi-probe: node exposes no AT-SPI actions (GTK4 row: PITFALLS #799)
rc=3        # 外层仍是「未确认」，probe 的 6 在 stderr 那行里可见

$ bash scripts/device-ctl a11y-dump --app gnome-control --grep 多任务
7|gnome-control-center|group|多任务|-|0,0,760,587      # 注意第 5 列 = '-'（无动作）
```

### 9.7 a11y-act 能做什么 / 不能做什么

**能**（闸门允许的唯一形态）：`app=phosh` 且选中动作名含「点击/click/press」、节点名与动作名都不含
`关闭/close/退出/quit`。实测这些是真能点的：phosh 的「解锁」按钮（锁屏页）、应用图标/网格项、通知与
菜单里的操作项、快速设置里的开关（凡是 phosh 用 GTK3/St 画的、带 `点击` 动作的控件）。

**不能**（都是实现事实，不是配置问题）：

1. **GTK4 应用的列表行**（`gnome-control-center`、`gnome-text-editor` 等）：行控件 `Action.GetActions()`
   返回 `[]`，probe `rc=6`。这就是 PITFALLS #799 的同一个根因——触摸注入也点不动它们。实测
   `7|gnome-control-center|group|多任务|-|…` 与 `7|…|group|设置|-|…`（第 5 列 `-`）。
   要操作这类界面，只能走到更外层的可动作控件（例如窗口级 `window.close` 这种，但见第 2 条），
   或改用「键盘导航 + 回车」（`device-ctl key tab` / `key enter`）那条注入路线。
2. **非 phosh 应用**：`a11y-act 设置` 命中的是 `gnome-control-center` 的窗口节点，它**第一个**动作是
   `window.close` —— 白名单按 app 拒掉（`app='gnome-control-center' is not 'phosh'`）。
   这条是刻意的：`DoAction(0)` 只发「第 0 个动作」，而 GTK 窗口的第 0 个动作常常是 `window.close`，
   放任它就是「一条命令关窗口」。
3. **嵌套控件/深层行**：probe 默认 `--max-depth 8`；更深的节点看不到（probe 支持 `--max-depth`，但
   `device-ctl` 这一层没透传该参数——需要时直接调 `scripts/atspi-probe.sh`）。
4. **多匹配只点第一个**：`a11y-act` 语义 = 「第一个名字含 NAME 的可动作节点」。软键盘/多个同名按钮时会
   点错对象；要指定请用更长的 `NAME`（子串匹配，大小写不敏感）或加 `--app`。
5. **不是坐标点击**：`DoAction` 走的是应用自己的动作处理，不产生触摸事件；如果某个控件只认触摸
   （无 AT-SPI 动作），这里点不动，仍要回到 `device-ctl tap X Y`。
6. **看不到容器内**（droidloom/Waydroid 的安卓窗口）：AT-SPI 树里没有它们的节点（同 `assert-window`
   的边界，#755 同源）。

### 9.8 未实测 / 已知限制（本节新增）

1. **没有跑过 `a11y-act … --yes`**（工单 K 明确禁止）：因此「`DoAction(0)` 真的让 UI 前进一格」这一步
   在**本轮没有端到端实测**。已有的背书：probe 单独使用时曾实测成功（工单 K 背景：816 节点/211 带动作
   + 按名字点动作）；本轮证明了 argv 里确实带 `--apply`、白名单拒绝时 rc 原样 3。
   下一轮要做这件事，最省事的靶子是**锁屏页的「解锁」按钮**（点了最多就是把屏解开，可逆、无需重登）。
2. **`scripts/atspi-probe.sh` 有一个既有的重定向 bug（不在本工单可改范围，未修）**：
   最后一行 `cat "$OUTDIR/stderr.txt" 2>/dev/null >&2` 的重定向顺序写反了（fd2 先指 `/dev/null`，
   再把 fd1 dup 到 fd2 ⇒ 设备侧 stderr 全进 `/dev/null`）。后果 = probe 的**一切设备侧报错文案**（白名单
   拒因、无匹配、GTK4 无动作）都不显示，只剩一个 rc。
   `device-ctl` 这一层已兜住：`probe_call()` 从 probe 自己打印的 `[atspi-probe] out=<dir> rc=<rc>` 里取回
   目录，把 `<dir>/stderr.txt` 补到 stderr（只补不改 rc；用 `grep -qF -f` 防止上游修好后重复两遍）。
   证据（修 bug 前这两行是不出现的）：
   ```
   $ bash scripts/device-ctl a11y-act 没有这个控件
   [atspi-probe] out=out/atspi-probe/20261130-170110 rc=4
   atspi-probe: no accessible named like '没有这个控件' (app=None) within depth 8
   ...
   ```
   **建议**：另开一条小工单把 `atspi-probe.sh` 那行改成 `cat "$OUTDIR/stderr.txt" >&2`（一行），
   然后删掉 `probe_call()` 里的兜底（有 `grep -qF -f` 守卫，不删也不会重复输出）。
3. **`assert-a11y` 单发可能假阴**：实测有一次 `assert-a11y 设置` 在窗口重映射的瞬间拿到空输出 ⇒ `rc=1`，
   几秒后同一命令 `rc=0`。单发断言天然有竞态；要稳就重试（本轮未加 `--retry`，按「不加投机脚手架」的
   约定留给真正需要的工单）。
4. **`assert-a11y` 命中会打印所有匹配行**：phosh 会把同一个菜单项重复注册在多个 app 子树里，实测
   `assert-a11y 添加到收藏夹` 一次打印 35 行完全相同的内容（tree 里确实有 35 个同名节点）。
   这是「原样输出」的代价；只想要 rc 就 `>/dev/null`，想看要点 `| head`。
5. **`a11y-dump` 的 `--grep` 无命中仍 rc=0**（probe 的 list 语义）：所以 `assert-a11y` 不能只看 rc，
   必须看「输出非空」——本轮就是按这个判的（与 `assert-window` 的「0 个 toplevel 不能证明窗口在」同源）。
6. **`--max-depth`/`--json`/`--bus` 未透传**：`device-ctl` 这层只收敛了日常三件（读/点/断言）。
   需要 JSON 或深度调参时直接 `scripts/atspi-probe.sh`（`probe_call` 的注释里写了它的完整 rc 口径）。
7. **`ATSPI_TIMEOUT`（外层 300 s）与 probe 内部时限的关系**：probe 自己 `LOCAL_TIMEOUT=120 +
  LOCK_WAIT=120`，最坏情况会顶到 240 s；外层给到 300 s 是为了不抢在 probe 自己报超时之前砍它。
   如果设备忙到超过 300 s，`timeout` 杀掉后 rc=124，`device-ctl` 原样返回。

### 9.9 本节复核命令清单

```
bash scripts/device-ctl --selftest; echo rc=$?                 # 期望 48/48 PASS、rc=0
bash scripts/device-ctl-selftest.sh; echo rc=$?                # 同上（入口脚本）
bash scripts/device-ctl --dry-run a11y-dump --grep 设置        # 只打印，不连设备
bash scripts/device-ctl --dry-run a11y-act 关闭; echo rc=$?    # 期望 rc=3（确认门）
bash scripts/device-ctl --dry-run assert-a11y 设置             # 只打印
bash scripts/device-ctl a11y-dump --actions-only | head -5      # 实机：带动作的节点
bash scripts/device-ctl assert-a11y 设置; echo rc=$?            # 实机：命中 0（窗口在时）
bash scripts/device-ctl assert-a11y 设置 --app gnome-control   # 实机：--app 子串过滤（命中同样 rc=0）
bash scripts/device-ctl assert-a11y 不存在的控件; echo rc=$?    # 实机：未命中 1
bash scripts/device-ctl a11y-act 关闭                           # 实机：白名单 REFUSED（不发 DoAction，rc=3）
bash scripts/device-ctl a11y-act 多任务                         # 实机：GTK4 行，probe rc=6（stderr 那行可见）
# 不要跑：bash scripts/device-ctl --yes a11y-act <NAME>        # 会真的点
```

## 9. 判据自证（父代理独立跑，2026-11-30 18:x）

新增断言类子命令必须有**判别力**，不能恒 PASS。按 `criterion-self-proof`（阴性控制 + 阳性对照）在真机上各跑一次：

| 断言 | 阳性（期望命中） | 阴性（期望拒绝） |
|---|---|---|
| `assert-color` | `assert-color 700 296 46 46 50` → `pixel (700,296) = (46,46,50); Δ=(0,0,0)` rc=**0** | `assert-color 700 296 200 136 0` → `Δ=(154,90,50)` rc=**1** |
| `assert-window` | `assert-window 'Settings\|设置\|phosh'` rc=**0** | `assert-window 'nonexistent-xyz-20261130'` rc=**1** |

坐标口径核对：`grab` 出图 **3040×1902**（`Scale 3` + `Transform 90`），`PIL` 取 `(700,296)` = `(46,46,50,255)`，与 `assert-color` 报值一致 ⇒ 两者同一坐标系，不存在「截图与断言各用一套坐标」的漂移。
（注：T75 亮度条那条判据需要先展开快速设置面板才有那个像素，本轮未展开面板，故只做「同图内阳性/阴性对照」，不冒充复现 T75。）

## 10. 工单 V — `put`/`get`：把 #800 变成工具级防呆（2026-11-30 追加）

- 背景：`PITFALLS #800` / `PITFALLS/sessions/632-device-ctl ssh不转发stdin-cat写空文件.md`。
  `device-ctl ssh '<cmd>'` 走 `ssh -n`（**不转发 stdin**）⇒ `cat > f` 读到 EOF，造 **0 字节文件**，
  而 `cat`/`mv`/`chmod` **全 rc=0**；实测把设备上的 `/usr/local/bin/elden-keyboard-settings` 写成空文件（靠 `cp -a` 备份恢复）。
  结论：设备写文件不能靠「命令没报错」判，必须有工具级的字节/sha 闸门。
- 本轮改动（只三个文件）：`scripts/device-ctl`（两个子命令 + 24 条自检）、`scripts/device-ctl-selftest.sh`（入口说明/`-h` 行号）、
  `PITFALLS/sessions/632-*.md`（末尾一行「工具已封装」）。未 git commit，未改其它脚本。

### 10.1 子命令表

| 子命令 | 作用 | 宿主侧步骤 | 设备侧动作 | 锁 | 退出码 |
|---|---|---|---|---|---|
| `put <本地文件> <设备绝对路径> [--mode 755] [--owner root:root]` | 把本地文件**原子**写到设备 | 存在/普通文件/非空校验 → 本地 `sha256sum` → `scp` 上传到 `<dst>.dctl-new` | `sha256sum .dctl-new` →（可选）`chmod`/`chown` → `mv -f .dctl-new <dst>` → `sha256sum <dst>` | 是 | 0 成功；1 scp/校验/落位失败；2 用法错、非绝对路径、源缺失、`--mode`/`--owner` 非法、**源 0 字节** |
| `get <设备绝对路径> <本地路径>` | 把设备文件取回并与设备侧对账 | `mkdir -p`（本地父目录）→ `scp` 下载 → 两侧 `sha256sum` | `sha256sum <remote>` | 是 | 0 成功；1 scp/校验失败；2 用法错/非绝对路径 |

`--dry-run` 对两者都只在**取锁之前**打印将执行的 `scp`/`ssh` 命令（含目标 sha/size），不连设备、不建日志目录。
两侧 sha256 的取法统一为 `sha256sum -- <path> | cut -c1-64`（不嵌 `cut -d' '`，避免远端命令里再套一层引号）。

### 10.2 安全闸（四道，全部可离线断言）

| 闸 | 实现 | 失败表现 |
|---|---|---|
| ① 空源拒绝（#800 源头） | `wc -c` 为 0 ⇒ **在取锁/调 scp 之前** `return 2`，stderr 打 `拒绝 put 0 字节源文件…（PITFALLS #800）` | rc=2，设备上**连 `.dctl-new` 都不会出现** |
| ② sha256 两侧校验 | 上传后设备侧 sha ≠ 本地 sha ⇒ `return 1` 并删 `<dst>.dctl-new`（`dst` 一个字节都不动）；落位后再算一次 `sha256sum <dst>` 复核 | rc=1；`dst` 保持旧内容 |
| ③ 原子 mv | 先写同目录的 `<dst>.dctl-new`，再 `mv -f` 覆盖 ⇒ 覆盖瞬间是原子 rename，不存在「半截文件被读到」的窗口；`chmod`/`chown` 也做在临时名上（一个往返） | `mv` 失败 ⇒ rc=1 并保留 `.dctl-new` 待排查 |
| ④ 清理 | 上传失败 / sha 不平 / `get` 无共享态：`rm -f -- <dst>.dctl-new`（失败路径也清）；成功路径由 `mv` 消掉临时名 | 设备上不留 `.dctl-new` |

`get` 的额外交互：设备侧文件是 **0 字节**时仍 rc=0（内容确实一致），但 stderr 打一行警告——「0 字节是 #800 的典型产物」。

### 10.3 实测输出（原始）

a) 离线自检（48 → **72** 条，新增 24 条）

```
$ bash scripts/device-ctl --selftest; echo rc=$?
...
[selftest] put-empty-src-rc2 PASS (rc=2)
[selftest] put-empty-src-no-call PASS
[selftest] put-dry-run PASS (rc=0)
[selftest] put-dry-run-no-call PASS
[selftest] put-sha-mismatch-rc1 PASS (rc=1)
[selftest] put-sha-mismatch-cleanup PASS
[selftest] put-happy-path PASS (rc=0)
[selftest] put-happy-order PASS (ln: 1 2 3 4)
[selftest] put-mode-owner PASS (rc=0)
[selftest] put-mode-chmod PASS
[selftest] put-owner-chown PASS
[selftest] put-bad-mode PASS (rc=2)
[selftest] put-bad-owner PASS (rc=2)
[selftest] put-argc PASS (rc=2)
[selftest] put-relative-dst PASS (rc=2)
[selftest] put-missing-src PASS (rc=2)
[selftest] put-bad-args-no-call PASS
[selftest] get-happy-path PASS (rc=0)
[selftest] get-parent-mkdir-and-bytes PASS
[selftest] get-scp-download PASS
[selftest] get-sha-mismatch-rc1 PASS (rc=1)
[selftest] get-dry-run PASS (rc=0)
[selftest] get-dry-run-no-call PASS
[selftest] get-argc PASS (rc=2)
== device-ctl selftest 72/72 PASS ==
rc=0
```

b) `--dry-run`（只打印，不连设备）

```
$ bash scripts/device-ctl --dry-run put /etc/hostname /tmp/x
[dry-run] scp /etc/hostname root@192.168.7.1:/tmp/x.dctl-new
[dry-run] ssh -n root@192.168.7.1 'sha256sum -- '\''/tmp/x.dctl-new'\'' | cut -c1-64'
[dry-run] ssh -n root@192.168.7.1 'mv -f -- '\''/tmp/x.dctl-new'\'' '\''/tmp/x'\'''
[dry-run] ssh -n root@192.168.7.1 'sha256sum -- '\''/tmp/x'\'' | cut -c1-64'
[dry-run] put: /tmp/x sha=7f6d9c3936d8f9597f116f788c1402a3c201b452b24c04c63c7ac98e05a98608 size=10
rc=0
```

c) 真机安全验证（**只写 `/tmp`**；源件 = 仓内 `packaging/elden-userland/files/usr/local/bin/elden-keyboard-settings`，12333 B）

```
$ bash scripts/device-ctl put packaging/elden-userland/files/usr/local/bin/elden-keyboard-settings /tmp/put-test --mode 755
[lock] acquired（1 pid=533217）
put: /tmp/put-test sha=7d14d18ff7624e7a15545c148ff8c4da38eb34f1463b4c15884e0e7efb79961c size=12333
rc=0

$ ssh root@192.168.7.1 'sha256sum /tmp/put-test; wc -c /tmp/put-test; ls -l /tmp/put-test; ls -l /tmp/put-test.dctl-new'
7d14d18ff7624e7a15545c148ff8c4da38eb34f1463b4c15884e0e7efb79961c  /tmp/put-test
12333 /tmp/put-test
-rwxr-xr-x 1 root root 12333 11月30日 19:34 /tmp/put-test          # --mode 755 生效
ls: 无法访问 '/tmp/put-test.dctl-new': 没有那个文件或目录           # 临时名已被 mv 消掉

$ sha256sum packaging/elden-userland/files/usr/local/bin/elden-keyboard-settings
7d14d18ff7624e7a15545c148ff8c4da38eb34f1463b4c15884e0e7efb79961c  # 与设备侧逐字符相同

$ bash scripts/device-ctl get /tmp/put-test /tmp/dctl-gettest/a/b/put-test-back
[lock] acquired（1 pid=540573）
get: /tmp/dctl-gettest/a/b/put-test-back sha=7d14d18ff7624e7a15545c148ff8c4da38eb34f1463b4c15884e0e7efb79961c size=12333
rc=0

$ cmp /tmp/dctl-gettest/a/b/put-test-back packaging/elden-userland/files/usr/local/bin/elden-keyboard-settings
cmp: 字节级一致                                                    # get 回来与仓内源件逐字节相同（父目录自动建）

$ ssh root@192.168.7.1 'rm -f /tmp/put-test*'
clean_rc=0
```

d) 阴性对照：0 字节源必须被拒

```
$ : > /tmp/empty; wc -c /tmp/empty
0 /tmp/empty

$ bash scripts/device-ctl put /tmp/empty /tmp/put-test-empty; echo rc=$?
device-ctl: 拒绝 put 0 字节源文件（/tmp/empty）：设备侧会变成空文件（PITFALLS #800）
rc=2

$ ssh root@192.168.7.1 'ls -l /tmp/put-test-empty /tmp/put-test-empty.dctl-new'
ls: 无法访问 '/tmp/put-test-empty': 没有那个文件或目录
ls: 无法访问 '/tmp/put-test-empty.dctl-new': 没有那个文件或目录
gone_rc=2                                                          # 设备上什么都没被创建/覆盖
```

### 10.4 断言判别力自证（变异测试：改坏实现，自检必须变红）

| 变异 | 期望 | 实测 |
|---|---|---|
| 把「源 0 字节」判据改成不可能成立（`-eq 99999`） | `put-empty-src-*` 变红 | `put-empty-src-rc2 FAIL (rc=1 want=2)`；`put-empty-src-no-call FAIL (桩不应被调用：scp … /empty root@…:/tmp/dctl-empty.dctl-new)`；70/72 |
| 把上传后的 sha 比较短路成 `if false` | `put-sha-mismatch-*` 变红 | `put-sha-mismatch-rc1 FAIL (输出缺 'sha256 校验失败')`、`put-sha-mismatch-cleanup FAIL (调用日志缺 'rm -f -- ...')`；70/72 |
| 把 `mv` 提到 sha 校验之前 | `put-happy-order` 变红 | `put-happy-order FAIL (顺序错/缺失：'mv -f …' ln=2，上一条 ln=3)`；71/72 |

三次变异后 `cp` 回原件，`sha256sum scripts/device-ctl` = `f578cd82…27d0f`（与变异前一致），当前全绿 72/72。

### 10.5 与 #800 的关系

- #800 是**认知**层面的坑（「命令 rc=0 ≠ 文件写对了」）；本次把它升级成**工具**层面的闸：
  正确通道不再是「记得用 scp 再手动 sha256sum」，而是 `device-ctl put` 一条命令——空源、sha 不平、非原子覆盖三种翻车形态都在工具里被挡住。
- `put` 内部用的仍是 `ssh -n`，但**只用来跑 `sha256sum`/`chmod`/`chown`/`mv` 这类不吃 stdin 的命令**；文件内容一律走 `scp`（不走 stdin）⇒ 不会碰 `ssh -n` 的那个断面。
- `--help` 与环境小节已写明：`设备写文件不要用 ssh 'cat > 文件'`（stdin 不转发 ⇒ 静默 0 字节，PITFALLS #800），并写明「判据是字节数 + sha256 两侧对齐，不是命令没报错」。
- 已知边界：`put` 不判设备侧「路径父目录是否存在」（`scp` 会报错 ⇒ rc=1，不静默）；`--owner`/`--mode` 只做格式校验，值本身是否存在由设备侧 `chown` 决定（失败 ⇒ rc=1，`dst` 未动）。
