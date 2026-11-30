# device-ctl — 平板统一控制 CLI（工单 B 落地报告）

- 日期：2026-11-30
- 产物（只动了这三个文件）：
  - `scripts/device-ctl`（新建；统一控制 CLI，可执行）
  - `scripts/device-ctl-selftest.sh`（新建；离线自检入口）
  - `reports/device-ctl-20261130.md`（本报告）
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
