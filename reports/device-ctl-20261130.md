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
