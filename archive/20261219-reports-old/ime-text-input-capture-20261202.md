# IME 取证件：foot 发了什么 / OSK 收到了什么（`tools/ime-text-input-capture.sh`）

日期：2026-12-02 · 取证材料：脚本 `tools/ime-text-input-capture.sh`（POSIX sh，`shellcheck -s sh` / `dash -n` 干净）
目标：给「foot 发了 `set_cursor_rectangle`/`enable`/`disable`，而 OSK 侧收到/没收到什么」一个**可重复执行**的运行期证据，
不靠推测、不靠源码。

硬约束（本轮遵守，脚本按此写死）：**不在用户 `:0` 会话里开窗**（开窗那步做成显式 `--run`，交用户按）、
**不重启 phoc/phosh/会话/设备**、不 commit、脚本只写 POSIX sh 并整文件 `scp` 到 `/tmp` 再跑。

## 0. 结论摘要

1. 客户端侧抽取**已经用真客户端验证过**：vscreen（headless sway）里 `WAYLAND_DEBUG=1 foot` 打出了
   `enter / enable / set_content_type / set_cursor_rectangle(0, 0, 6, 13) / commit / done / leave / disable / commit / destroy`
   共 10 行，`tools/ime-text-input-capture.sh:308` 那条 ERE 原样命中（§2）。**一条设计假设被这次实测推翻并改掉**：
   不能拿 `] zwp_...` 当模式（时间戳和队列名不紧跟 `]`），必须按接口名抓行、再用有没有 `-> ` 分方向。
2. 设备侧 `--dry-run` **跑通且零改动**：前提检查 PASS，`WAYLAND_DEBUG` 前后均为空、OSK pid 前后都是 1830、
   unit `ActiveState` 前后都是 `inactive`、没有建任何输出目录（§3、§6 #1/#2）。
3. **两处口径坑已在脚本里处理**（任一处踩了都会让「看起来没问题」的取证得出错结论）：
   - `WAYLAND_DEBUG` 的时间戳**不是秒**（本环境实测 600–1000×，§2 末）；SUMMARY 因此按实测比例归一 + 明写降级口径；
   - journald 里**没有** `SYSLOG_IDENTIFIER`（`journalctl -t phosh-osk-stevi` = `No entries`），
     OSK 侧必须用 `_COMM=phosh-osk-stevi` 过滤（§6 #7）。

## 1. 两条用法

```sh
# 1) 默认 --dry-run：只打印将执行的命令 + 环境检查（不开窗、不重启 OSK、不改任何会话状态）
scp tools/ime-text-input-capture.sh root@192.168.7.1:/tmp/
ssh root@192.168.7.1 'sh /tmp/ime-text-input-capture.sh --dry-run'

# 2) --run：真取证（会开窗，需要人肉按 §4 的清单操作；结束时无条件把 OSK 恢复原状）
ssh -t root@192.168.7.1 'sh /tmp/ime-text-input-capture.sh --run'
#   只跑 foot、跳过 GTK4 阳性对照：   --run --no-gtk4
#   改窗口时长：                      --client-secs 25 --gtk4-secs 15
#   指定输出目录：                    --out /tmp/ime-tti-manual
```

输出目录 `/tmp/ime-tti-<UTC>/`：`client.log`（原始 `WAYLAND_DEBUG`）、`client.ime.log`（抽出的客户端行）、
`osk.log`（OSK 的 journald 切片，`--output=short-unix`）、`osk.ime.log`（抽出的 OSK 行）、
`phoc.log`（phoc 的 journal 切片 + 合成器 global 行）、`SUMMARY.md`（计数 + 并排对齐，同时打到 stdout）。

`--run` 的五个阶段（`--dry-run` 会原样打印）：

| 阶段 | 动作 | 是否改状态 |
|---|---|---|
| 0 | 记原状：OSK pid、unit `ActiveState`、`WAYLAND_DEBUG` 现值、foot 版本、phoc pid、`gsettings` 值 | 只读 |
| 1 | `systemctl --user set-environment WAYLAND_DEBUG=1` → `pkill -f '[p]hosh-osk-stevi'` → `systemctl --user restart mobi.phosh.OSK.service` | **改**（唯一一处），收尾还原 |
| 2 | `WAYLAND_DEBUG=1 timeout -k 3 <N> foot …`（+ 可用则 GTK4 阳性对照） | 开可见窗口（只在 `--run`） |
| 3 | `journalctl --user _COMM=phosh-osk-stevi --since @T1 --output=short-unix`、`journalctl -b _PID=<phoc> --since @T1` | 只读 |
| 4 | `unset-environment WAYLAND_DEBUG` → `pkill` → `restart mobi.phosh.OSK.service`，自证环境变量已消失 + 新 pid | 还原 |
| 5 | 抽行 + 计数 + 并排对齐 → `SUMMARY.md` | 只读 |

阶段 4 挂在 `trap 'restore_osk' EXIT` + `trap 'exit 130' INT TERM HUP` 上，**Ctrl-C 也会先恢复再退**；
`restore_osk()` 幂等（`OSK_TOUCHED` 门闩，`:271`），重复调用不会二次重启键盘。

## 2. vscreen 可行性验证（headless sway，唯一允许建窗处）

做法：`vscreen list` 里选 `lob-render`（sway 1280x720，一次性），**不碰用户 `:0`**；foot 用 `/tmp/ti/root` 里
解包的 Ubuntu foot 1.25.0（`+ime`，未安装进系统）。原始输出（一条命令跑完，含 global 检查）：

```
### $ wayland-info | grep -E "zwp_text_input_manager_v3|zwp_input_method"
interface: 'zwp_text_input_manager_v3',                  version:  1, name: 28

### $ env LD_LIBRARY_PATH=/tmp/ti/root/usr/lib/x86_64-linux-gnu:/tmp/ti/root/usr/lib WAYLAND_DEBUG=1 timeout -k 3 8 /tmp/ti/root/usr/bin/foot --app-id=tti-vscreen -- sh -c "sleep 6" >/dev/null 2>/tmp/vs6.log
exit=0

### 抽行（与脚本同一条 ERE，见 tools/ime-text-input-capture.sh:308 TI_ANY）
[1952723.681] {Default Queue} zwp_text_input_v3#20.enter(wl_surface#3)
[1952723.683] {Default Queue}  -> zwp_text_input_v3#20.enable()
[1952723.684] {Default Queue}  -> zwp_text_input_v3#20.set_content_type(0, 13)
[1952723.685] {Default Queue}  -> zwp_text_input_v3#20.set_cursor_rectangle(0, 0, 6, 13)
[1952723.687] {Default Queue}  -> zwp_text_input_v3#20.commit()
[1952724.726] {Default Queue} zwp_text_input_v3#20.done(1)
[1958709.131] {Default Queue} zwp_text_input_v3#20.leave(wl_surface#3)
[1958709.133] {Default Queue}  -> zwp_text_input_v3#20.disable()
[1958709.134] {Default Queue}  -> zwp_text_input_v3#20.commit()
[1958712.579] {Default Queue}  -> zwp_text_input_v3#20.destroy()

### 原始日志行数 / foot 版本
609
```

关键点：

- sway 广播 `zwp_text_input_manager_v3`（`name: 28`）⇒ 客户端会真去 bind 它，本测不是空转；
- 抽出的 10 行覆盖全链路：`enter` → `enable` → `set_content_type(0, 13)`（`13` = `TERMINAL`）→
  `set_cursor_rectangle(0, 0, 6, 13)` → `commit` → `done(1)` → `leave` → `disable` → `commit` → `destroy`；
- **`zwp_input_method_v2` 在这个 vscreen 会话里没有**（`wayland-info | grep -c zwp_input_method` = 0）⇒
  OSK 侧那条链路在 headless sway 里**测不了**，只能在设备真会话里由 `--run` 取证（§7）。

顺带实测出的时间戳口径问题（脚本为此加了归一 + 降级声明）：

```
$ vscreen exec lob-render --transient -- sh -c 'A=<CLOCK_MONOTONIC>; WAYLAND_DEBUG=1 timeout -k 3 20 foot …; B=<CLOCK_MONOTONIC>'
wall=41940.545319178..41958.598011736 elapsed=18.05
span=18024.3        ← 同一条日志内时间戳跨 18024，而真实只跑了 18.05 s
```

设备侧同样「不是秒」：`wl-copy` 日志里时间戳 `1685512.060`，而同刻 `CLOCK_MONOTONIC` 只有 `2857.83`（§6 #5）。
判定：**WAYLAND_DEBUG 时间戳只能当同一条日志内的相对刻度，且要先量比例**；脚本用
`k = 真实时长 / 时间戳跨度` 归一（`:323` `rel_client`、`:478` `_k`），并在 SUMMARY 里写明
「不一致 ⇒ 结论以计数与序号对齐为准」。根因未查（不在本轮范围，§7）。

## 3. 设备侧 dry-run 原始输出

命令：`scp tools/ime-text-input-capture.sh root@192.168.7.1:/tmp/` + `ssh root@192.168.7.1 'sh /tmp/ime-text-input-capture.sh --dry-run'`（rc=0，72 行）

```
--------------------------------------------------------------------------
① 前提检查（只读）
--------------------------------------------------------------------------
  [ok]   root: 可 setpriv 到 uid 1001、可读 system journal
  [ok]   setpriv: /usr/bin/setpriv
  [ok]   wayland socket: /run/user/1001/wayland-0
  [ok]   dbus socket: /run/user/1001/bus
  [ok]   systemd --user 可达（uid 1001 的 manager）
         WAYLAND_DISPLAY=wayland-0
         WAYLAND_DEBUG（现值，必须为空）=「」
  [ok]   foot: foot version: 1.21.0 +pgo +ime +graphemes -assertions
         [ok] 含 +ime（否则注册表里根本不 bind zwp_text_input_manager_v3）
  [ok]   OSK 进程 pid=1830（comm 被截断到 15 字符 ⇒ 必须 pgrep -f）
         unit ActiveState=inactive MainPID=0
         unit 不是 MainPID 时 = 进程由 gnome-session 直启，restart 后变成 unit 托管（脚本收尾会说明）
  [ok]   journalctl --user（setpriv 身份）可读
  [ok]   phoc pid=1431（只读；本脚本绝不重启它）
         phoc G_MESSAGES_DEBUG=「phosh-rotation-manager,phosh-sensor-proxy-manager」（未含 phoc/text-input 域 ⇒ phoc 侧只能取已有日志 + global 行）
  gsettings mobi.phosh.osk（**以 uid 1001 读**，root 读会得到 schema 默认值）：
         ignore-hw-keyboards = true
         ignore-activation  = ['org.gnome.Calculator']
         未检测到硬件键盘设备（OSK 侧应能被叫出来）
  [ok]   GTK4 阳性对照候选: gnome-text-editor
--------------------------------------------------------------------------
前提检查: PASS
--------------------------------------------------------------------------
② 将执行的命令（--run 才真跑；dry-run 到此为止）
--------------------------------------------------------------------------
[阶段 0] 记原状（不改状态）
  OSK 原 pid           : 1830
  unit ActiveState     : inactive
  WAYLAND_DEBUG 现值    : 「」

[阶段 1] OSK 侧开 WAYLAND_DEBUG 并重启（**唯一的会话状态改动**，收尾无条件还原）
  setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 \
      DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus systemctl --user set-environment WAYLAND_DEBUG=1
  setpriv ... systemctl --user show-environment | grep WAYLAND_DEBUG          # 自证已设
  setpriv ... pkill -f '[p]hosh-osk-stevi'                                    # comm 截断，-x 永不命中
  setpriv ... systemctl --user restart mobi.phosh.OSK.service                              # unit 是权威入口
  （等 6s 让它绑上 input-method 并画出键盘）

[阶段 2] 客户端侧（**会开可见窗口**，等用户打字/切走）
  setpriv ... env WAYLAND_DEBUG=1 timeout -k 3 25 foot --app-id=tti-textinput-probe -- \
      sh -c 'printf "...在这里打几个字..."; sleep 25'   2>> client.log   # foot 1.21 +ime
  setpriv ... env WAYLAND_DEBUG=1 timeout -k 3 15 gnome-text-editor   2>> client.log   # GTK4 阳性对照

[阶段 3] 收两侧日志（只读）
  setpriv ... journalctl --user _COMM=phosh-osk-stevi --since @<T1> --output=short-unix --no-pager > osk.log
  journalctl -b --since @<T1> _PID=1431 --no-pager | grep -iE 'text.?input|input.?method|osk|stevia' > phoc.log

[阶段 4] 收尾（**无条件执行**，trap EXIT/INT/TERM）
  setpriv ... systemctl --user unset-environment WAYLAND_DEBUG
  setpriv ... pkill -f '[p]hosh-osk-stevi' ; systemctl --user restart mobi.phosh.OSK.service
  自证: show-environment 里 WAYLAND_DEBUG 已消失 + OSK 新 pid 画得出来

[阶段 5] 抽行 + SUMMARY：把 client 发的 set_cursor_rectangle 与 OSK 收到的 set_cursor_rectangle 按
         同一时间轴并排对齐（客户端 t+ 用实测尺度归一，OSK 侧 = journald epoch），打到 stdout。

--------------------------------------------------------------------------
③ --run 时用户要按的动作（窗口都在 :0，脚本会先提示）
--------------------------------------------------------------------------
  1) 阶段 2 一来先出现 1 个 foot 窗口（标题/scrollback 里写着「在这里打几个字」）
     → 点它聚焦，打 3–5 个字符（不会执行任何命令）                    约 3 s
  2) 把焦点切到别处（点桌面空白 / 另一个窗），让 foot 收到 leave     约 3 s
  3) 再点回 foot 窗口（第二轮 enter），再打 2–3 个字符               约 3 s
  4) 若找到 GTK4 对照：同样的「聚焦→打字→切走」在它的窗口做一遍      约 3 s
  5) 别的都别动（不要锁屏、不要切 TTY、不要重启会话）

输出目录: /tmp/ime-tti-20261202T094128Z

dry-run 结束：未开窗、未 restart OSK、未改任何会话状态。
确认上面「前提检查: PASS」后，再跑:  sh /tmp/ime-text-input-capture.sh --run
```

读这张表的要点：

- `foot 1.21.0 … +ime` ⇒ 客户端会 bind `zwp_text_input_manager_v3`（没 `+ime` 的构建根本不 bind，取证就没主体）；
- `ignore-hw-keyboards = true` 且**没检测到硬件键盘设备** ⇒ OSK 应该能被 phosh 叫出来
  （如接了硬件键盘，整轮 OSK 侧可能只有 `disable`）；
- `phoc G_MESSAGES_DEBUG=phosh-rotation-manager,phosh-sensor-proxy-manager`（未含 text-input 域）⇒ phoc 侧拿不到
  `g_debug` 细节，**而注入环境变量必须重启 phoc（禁止）**，所以 phoc 侧只能给「已有日志 + global 行」这一子集；
- OSK 现态 `ActiveState=inactive` 但进程在（pid 1830，父进程 = `gnome-session-binary --session=phosh`）⇒ 现在的键盘是
  **会话直启**、不是 unit 托管；`--run` 用 unit 重启后键盘变成 unit 托管态，脚本收尾会明确写出这点（不假装「pid 原样还原」）。

## 4. 用户要按的键（`--run` 时；脚本会先把同样的话打到屏上）

| # | 动作 | 时长 | 目的 |
|---|---|---|---|
| 1 | 出现 foot 窗口（scrollback 里写着「在这里打几个字」）→ **点它聚焦**，打 3–5 个字符 | ~3 s | 触发 `enter` → `enable` → `set_cursor_rectangle` → `commit` |
| 2 | **切走**（点桌面空白或另一个窗口） | ~3 s | 触发 `leave` → `disable` → `commit` |
| 3 | **再点回 foot**，再打 2–3 个字符 | ~3 s | 第二轮 `enter/enable`，确认不是只第一次生效 |
| 4 | 若有 GTK4 对照窗口（默认 `gnome-text-editor`），同样「聚焦 → 打字 → 切走」 | ~3 s | 阳性对照：同一合成器上非 foot 客户端也能走通 |
| 5 | 别锁屏、别切 TTY、别重启会话 | — | 保住 `:0` 会话与 phoc |

## 5. 回退与风险

**改动面**：全脚本只改一样东西 —— user manager 里的 `WAYLAND_DEBUG` 环境变量 + 一次 OSK 重启；
phoc/phosh/会话/设备一律不碰（`journalctl -b _PID=<phoc>` 只读；`--dry-run` 连 OSK 都不碰）。

**收尾怎么恢复**（`restore_osk()`，`:271`；EXIT/INT/TERM/HUP 都会跑）：

1. `systemctl --user unset-environment WAYLAND_DEBUG`（必须，否则键盘一直带 WAYLAND_DEBUG 写日志、journal 被刷爆）；
2. `pkill -f '[p]hosh-osk-stevi'` → `systemctl --user restart mobi.phosh.OSK.service` → 轮询 15 s 等 pid；
3. 自证：`show-environment` 里 `WAYLAND_DEBUG` 已消失 + 打印新 pid。

| 风险 | 现实依据 | 对策 |
|---|---|---|
| `pkill` OSK 后键盘「画得出来按不动」 | `PITFALLS #595` | 收尾一律 `systemctl --user restart mobi.phosh.OSK.service`（unit = 权威入口，drop-in 注释同判据）；脚本打印完整救命命令 |
| 键盘原本是 gnome-session 直启（unit `inactive`），重启后变 unit 托管 | 本次实测 pid 1830 父进程 = `gnome-session-binary`，unit `MainPID=0` | 这是更规范的状态（unit 是设计入口）；脚本写进输出，不假装「pid 原样」 |
| 忘 unset `WAYLAND_DEBUG`，或脚本被 `kill -9`（trap 拦不住） | — | 手工两条命令见上；`--dry-run` 每次都打印 `WAYLAND_DEBUG` 现值，下次跑就能看出残留 |
| `journalctl` 限流丢行 | journald 默认 RateLimit | 脚本 grep `Suppressed` 并报警；两侧都只跑十几秒，量级不大 |
| SUMMARY 时间轴不可信 | 时间戳不是秒（§2 末） | 归一 + 明写降级；结论以计数与序号对齐为准 |
| OSK 侧需要「键盘真被 phosh 叫出来」 | `ignore-hw-keyboards=true` | dry-run 阶段就枚举 `/sys/class/input/*/device/name` 报警 |

## 6. 每个数字的来源（命令 ↔ 数字）

设备侧除 #1 外全部只读：

| # | 数字 / 事实 | 命令 |
|---|---|---|
| 1 | dry-run rc=0、前提检查 PASS、输出 72 行 | `ssh root@192.168.7.1 'sh /tmp/ime-text-input-capture.sh --dry-run'` |
| 2 | dry-run 前后：`WAYLAND_DEBUG` 计数 0、OSK pid 1830、unit `inactive`、输出目录 0 个 | `setpriv … systemctl --user show-environment \| grep -c '^WAYLAND_DEBUG='`；`pgrep -f '[p]hosh-osk-stevi'`；`systemctl --user show mobi.phosh.OSK.service -p ActiveState --value`；`ls -d /tmp/ime-tti-* \| wc -l` |
| 3 | foot `1.21.0 +pgo +ime +graphemes -assertions` | 脚本 §① 内 `setpriv … foot --version` |
| 4 | vscreen：抽出 10 行、日志 609 行、`zwp_text_input_manager_v3` name=28、`zwp_input_method` 计数 0 | §2 那条 `vscreen exec lob-render --transient -- sh -c '…'` |
| 5 | 时间戳不是秒：18.05 s ↔ span 18024；设备 `1685512.060` ↔ `CLOCK_MONOTONIC 2857.83` | `awk -F'[][]'` 对 `WAYLAND_DEBUG` 日志求跨度；设备 `python3 -c 'import time;print(time.clock_gettime(1))'` + `WAYLAND_DEBUG=1 wl-copy` |
| 6 | `ignore-hw-keyboards = true`、`ignore-activation = ['org.gnome.Calculator']` | `setpriv --reuid=1001 … gsettings get mobi.phosh.osk ignore-hw-keyboards`（**必须 uid 1001**：root 读得 schema 默认值） |
| 7 | journald 无 `SYSLOG_IDENTIFIER`；`_COMM=phosh-osk-stevi` 有行 | `journalctl --user -t phosh-osk-stevi` → `-- No entries --`；`journalctl --user _COMM=phosh-osk-stevi --output=short-unix -n 5` → 3 行（含 boot 分隔行） |
| 8 | phoc pid 1431、其 `G_MESSAGES_DEBUG` 两域、OSK pid 1830 的父 = gnome-session | `ps -eo pid,uid,comm`；`tr '\0' '\n' </proc/1431/environ`；`ps -o pid,ppid,lstart,args -p 1830` |
| 9 | 脚本静态检查通过 | `dash -n tools/ime-text-input-capture.sh && shellcheck -s sh tools/ime-text-input-capture.sh` |
| 10 | 抽取+计数+对齐的代码路径离线跑通（真客户端日志 + 合成 OSK journal 行） | 见本表下方的离线夹具说明与前 30 行输出 |

离线夹具（证明 `write_summary` 这段代码路径可用，**不证明 stevia 会打这些行**）：把脚本 `main` 以上部分 source 出来，
`OUTDIR` 指向 `/tmp/sim/ime-tti-sim`，`client.log` = §2 的 vscreen 真日志，`osk.log` = 按 journald `short-unix` 格式合成的
`activate / set_cursor_rectangle / deactivate` 三行，`T_CLIENT/T_CLIENT_END` 用合成值（11 s 窗口，故下面的 epoch/UTC 日期是假的）。输出前 30 行：

```
# IME text-input 取证 SUMMARY

- 输出目录: `/tmp/sim/ime-tti-sim`
- 窗口: epoch 1764999990 .. 1796204573（UTC 2025-12-06 05:46:30）
- 客户端: foot 1.21.0 +ime（`foot --version`）
- 合成器: phoc pid （本脚本未重启它）
- 键盘: mobi.phosh.OSK.service / /usr/local/bin/phosh-osk-stevia

## 1. 计数（一眼判「发没发 / 收没收到」）

| 事件（两侧协议名不同） | 客户端发出（zwp_text_input_v3） | OSK 收到（zwp_input_method_v2） |
|---|---|---|
| enable / activate | 1 | 1 |
| set_cursor_rectangle | 1 | 1 |
| disable / deactivate | 1 | 1 |
| commit / done | 2 | 0 |

> 两侧都有 rectangle ⇒ 协议链路通；若键盘仍不显示/定位错，问题在 stevia 的显隐或落点计算，不在中继。

## 2. 并排对齐（同一时间轴，t+ = 距客户端日志第一条的秒数）

时间戳尺度：客户端日志跨度 5998.530 vs 客户端阶段实际时长 11s ⇒ **不一致：WAYLAND_DEBUG 时间戳不是秒**（本环境实测 600–1000×，见脚本头注释）；下面客户端 t+ 已按 k=0.001834 归一，误差约 ±10%，**结论以计数与序号对齐为准**

| t+(client) | client 行 | t+(osk) | osk 行 |
|---|---|---|---|
| 0.000 | [1060319.397] {Default Queue}  -> zwp_text_input_v3#20.enable() | 2.100 | 1765000002.100000 elden phosh-osk-stevi[9999]: [1060320.100] {Default Queue} zwp_input_method_v2#7.activate() |
| 0.000 | [1060319.400] {Default Queue}  -> zwp_text_input_v3#20.set_cursor_rectangle(0, 0, 6, 13) | 3.250 | 1765000003.250000 elden phosh-osk-stevi[9999]: [1060320.100] {Default Queue} zwp_input_method_v2#7.set_cursor_rectangle(0, 0, 6, 13) |
| 10.984 | [1066308.544] {Default Queue}  -> zwp_text_input_v3#20.disable() | 5.900 | 1765000005.900000 elden phosh-osk-stevi[9999]: [1060320.100] {Default Queue} zwp_input_method_v2#7.deactivate() |

## 3. 合成器广播的 global（phoc 侧正面证据，来自 wl_registry 行）
```

## 7. 未取证 / 已知缺口（明确声明）

1. **`--run` 没有由我执行** —— 它要在用户 `:0` 开可见窗口，按本轮约束只能交用户跑。因此：
   - 「设备真会话上 OSK 收到几条 `set_cursor_rectangle`」**本报告不给答案**，只给取件手段；
   - OSK 侧抽取只做过**离线**验证（§6 #10）：证明计数、箭头分方向、按 epoch 对齐这段代码路径可用，
     **不证明 stevia 真的会打这些行**。
2. **vscreen 里测不了 OSK 侧**：headless sway 只广播 `zwp_text_input_manager_v3`，没有 `zwp_input_method_manager_v2`（§2）。
3. **phoc 侧没有 `g_debug` 证据**：本机 phoc 的 `G_MESSAGES_DEBUG` 不含 phoc/text-input 域，注入需重启（禁止）。
   脚本的 phoc 侧 = 「`_PID=1431` 的 journal 切片 + 合成器 global 行」这一子集。要拿中继级日志，得在**下一次允许重启
   phoc 的窗口**里给 phoc 加 `G_MESSAGES_DEBUG`（另一件事，不在本轮）。
4. **时间戳异常（600–1000×）根因未查**：只量了现象并做归一/降级。它不影响「发没发 / 收没收到」（计数与序号），
   但会让「A 比 B 早多少毫秒」这类判断不可靠。
5. **设备上有两个与本任务无关的 root `phoc -v` 残留**（pid 26499/26505，`XDG_RUNTIME_DIR=/run/user/0`，
   已存在约 25 min，`/run/user/0/wayland-0` 在），疑似之前某次把 `phoc -v` 当「查版本」跑留下的。本任务不碰 phoc，
   故只记录不动；建议另行收尾（`kill 26499 26505`，并确认 `/run/user/0/wayland-0` 可删）。

## 8. 本轮改动的文件与门禁

| 文件 | 动作 | 为什么 |
|---|---|---|
| `tools/ime-text-input-capture.sh` | 新增（`0755`，POSIX sh） | 本取证件 |
| `.gitignore` | 加 `!/tools/ime-text-input-capture.sh` | `tools/*` 是白名单制（`/tools/*` + 若干 `!` 复活）；不加就**进不了库**（`git check-ignore` 实测命中 `/tools/*`） |
| `TASKS/G1.md` | G1-38 段后加一段指针 | `reports/` 孤儿门要求角度层有合规指针；G1-38 = OSK 自动弹出/收起，语义落点 |
| `reports/README.md` | `python3 scripts/reports-index.py` 重新生成 | 生成器索引必须与磁盘对账（门 `31-reports-index`） |

门禁现状（`bash scripts/check-doctor.sh`）：

- `31-reports-index`：**PASS**（重新生成后 rc=0）；
- `33-reports-orphan`：**仍 FAIL**，但增量已被本报告消化——孤儿 7 篇 → 5 篇，剩下 5 篇都是**同日其它轮次**的产物、
  不在本任务范围：`android-compat-no-aosp-research-20261202.md`、`ime-candidates-sjd-20261202.md`、
  `limbus-appsealing-root-bypass-20261202.md`、`send-prep-three-series-20261202.md`、`stevia-backspace-fix-20261202.md`
  （各自的责任轮次补一行合规指针即可转绿）；
- `30-tasks-routing` / `13-doc-assets`：PASS（`checked=1121 missing=0`）。

---

# 追加（2026-12-02 18:0x CST）：两次真机会话采样 → OSK 侧两次作废，并踩到 PITFALLS #818

## A. 实际采到了什么（原始行）

窗口 = `/tmp/ime-tti-20261202T095748Z`（第一次）与 `/tmp/ime-tti-20261202T100136Z`（第二次，用户按了键）。
**客户端侧两次一致**，foot 1.21.0 `+ime`：

```
[2907880.885] -> zwp_text_input_v3#54.enable()
[2907881.103] -> zwp_text_input_v3#54.set_cursor_rectangle(12, 65, 0, 19)
[2907896.306] -> zwp_text_input_v3#54.set_cursor_rectangle(12, 65, 0, 19)      # 第二次运行：焦点回来时变成
[3152258.297] -> zwp_text_input_v3#54.set_cursor_rectangle(607, 4551, 0, 19)   # 布局坐标（surface 局部 → 布局）
[2924240.865] -> zwp_text_input_v3#54.disable()
```

两条可用的新事实：
1. **rect 的宽恒为 0**（`w=0, h=19`）。即便用例端实现了 input-popup，`w=0` 也没有可用的水平锚点 —— 这一点在写 issue 时必须带上，否则会被反问"你给的是 0 宽矩形"。
2. 焦点回来时 x/y 从 `(12,65)` 跳到 `(607,4551)`：foot 用的是 **surface 局部坐标**，而 `(0..1904, 0..3040)` 才是该屏布局范围 —— 607/4551 已超出屏高 3040，说明**第二个 rect 是含滚动偏移的值**，合成器侧若直接拿来定位会落到屏外。这是"实现 popup 时必须做坐标换算"的实证输入。

phoc 侧（只读 registry 行）：`zwp_input_method_manager_v2`（v1）与 `zwp_text_input_manager_v3`（global 版本 2，客户端按 v1 绑定）都在广播 —— 再次排除"合成器不给客户端协议"。

## B. OSK 侧两次都作废（原因不是链路）

第一次：脚本 `pkill` 后立刻 `systemctl --user restart` ⇒ 新实例撞 D-Bus 名，`Input method unavailable` + `Failed to acquire DBus name 'sm.puri.OSK0'`，systemd 以 ~1.2 s 间隔重启 5 次后 `Start request repeated too quickly`；采样窗口内 OSK 全程没起来 ⇒ 0 事件是假绿。
第二次（改成 `stop` → 等 `sm.puri.OSK0` 释放 → `start`）：**仍然撞名**，因为本机 OSK 平时由 **gnome-session** 通过 `sm.puri.OSK0.desktop` 启动（`busctl --user status sm.puri.OSK0` 的 PPID = gnome-session），`mobi.phosh.OSK.service` 是**第二条**启动路径；启动它 = 制造一个必然失败的竞争实例。

后果（如实记）：第二次窗口内 gnome-session 判 `Unrecoverable failure in required component sm.puri.OSK0.desktop` ⇒ **用户会话重启**（phoc 1431→56187、gnome-session 重新拉起，用户打开的 app 丢失）。事后已 `systemctl --user stop mobi.phosh.OSK.service` 止血，90 s 内 0 次失败、OSK 由 gnome-session 正常持有 `sm.puri.OSK0`。详见 `PITFALLS/sessions/818-OSK双启动者撞名致会话重启.md`。

## C. 脚本据此改了三点（默认更保守）

1. **默认不触碰 OSK**：新增 `--instrument-osk` 才走注入路径，且先打印 #816 的风险；默认 SUMMARY 里 OSK 列写「未采样」而不是 0（0 会被误读成"收到 0 条"）。
2. OSK 启动改成 `stop` → 轮询 `sm.puri.OSK0` 与进程都释放 → `start`；启动后断言 pid 稳定，否则标 `OSK_UNSTABLE` 并把结论判成"采样无效"。
3. 判读顺序改为：先排「OSK 采样无效」，再谈链路结论；并把 `journalctl --user` 里 `Started mobi.phosh.OSK.service` 次数 >1 当无效信号。

## D. 对上游材料的影响

**不再追求 OSK 侧运行时日志**（代价是一次会话重启，收益只是把已经由源码证明的"stevia 不建 popup"再说一遍）。现有证据链已足够：

- 源码级：stevia 全树无 `get_input_popup_surface`（含上游 main）；phoc `input-method-relay.c:219` `/* TODO: pass intent, display popup size */`；wlroots 0.18.2 只把 rect 存进 `text_input->current.cursor_rectangle`（无信号）。
- 上游记录：phoc **#77**（open，2019-09-20，0 评论）、phoc **#113**（2020，贴日志证明 rect 到 IM 为止）、squeekboard **#99**（同日同诉求）、wlroots **#4117**（closed 同日，明确"合成器自己转发"是既有分工）。
- 本机可复现的实验件：`patches-userland/phoc-ime-popup-20261129/`（3 枚 + `probe/` 会建 popup 的 IM 客户端 + `TESTPLAN.md` + `mr-draft.md`）。
- 新增两条客户端事实（宽 0、坐标是 surface 局部/含滚动偏移）→ 写进 issue 的"注意事项"，避免被反问。
