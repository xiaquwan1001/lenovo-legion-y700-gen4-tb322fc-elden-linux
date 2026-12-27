# 人工设备批次 Runbook — 2026-12-26

> 性质：**host-only 整理稿**。本文件由纯主机侧任务产出：**未接触设备、未 git commit/push、未外发**。
> 供后续「必须人在场 / 看屏 / 触摸 / 物理旋转 / 录屏 / 听感」的设备批次逐项执行与验收。
> 状态口径沿用仓内四词：**已上机 / 未上机 / 未证实 / 未解**；本 runbook 不重复已完成的自动设备测试，只收未闭合的人工门。

> **用户裁决（2026-12-26 收尾）**：本批人工设备批次**暂不做（冻结待命）**；runbook 与 taskboard draft 留档，待用户后续开窗口再执行。
>
> **2026-12-27 转机检**：本 runbook 的 7 个实测人工门已全部转为机检/夹具任务（`[human]` 实测项不机判，改由夹具断言判 PASS）：批次 1 → `t-20261226-ef6b1a`（done，F0-F8 PASS）；批次 2 → `t-20261226-ae6c46`；批次 3 → `t-20261226-02d706`（并覆盖重复单 `t-20261226-a044f1`）；批次 4 → `t-20261226-890034`（并覆盖 `t-20261226-a5dace`）；批次 5 → `t-20261226-81570a`；批次 6 → `t-20261226-5bdc8c`；批次 7 → `t-20261226-d259ed`。原 `[human]` 实测任务 `t-20261226-73a9f6` 已 done（附 HIL 未上机说明），其余 8 项已 cancelled 并指向对应夹具任务；L4 人工观感/HIL 仅作抽检标签，不计入机检 PASS 判据。

## 0. 来源与范围

核对的最新报告（2026-12-25/26）：

- `phosh/shell/phosh-2018/reports/phosh-2018-rework-device-20261226.md`（自动 7/7 PASS；物理旋转/真实触摸未上机）
- `phosh/shell/phosh-2018/reports/phosh-2018-physical-rotate-20261226.md`（物理旋转无按钮 + 代码根因未修）
- `phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md`（横屏 + 注入触摸已上机；竖屏/真手指/长按未上机）
- `phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-single-patch-20261224.md`（单枚隔离 + 帧时序已上机；人眼/录屏未证实）
- `phosh/phoc/phoc-838/reports/t136-mr838-split-device-20261226.md`、`t136-mr838-split-risk-20261226.md`（单输出已上机；多输出/热插拔未上机）
- `uefi/reports/uefi-dual-boot-survey-20261225.md`（12-26 晚 p71 真机 GRUB 菜单/启动 PASS；写盘形态未上机）
- `Android/reports/android-aslot-redeploy-20261225.md`、`Android/reports/android-native-consolidated-20261225.md`（a 槽 ZUXOS 已进桌面一次；首启向导/桌面操作无逐项留档）
- `kernel/audio/reports/audioreach-topology-99-device-20261226.md`、`audioreach-topology-99-rework-20261226.md`、`mute-ctrl-ok-rootcause-20261226.md`（AW88461 播放/声学已上机；耳机 HPH / WCD939x RX_CODEC / TX3 直测未上机）
- `phosh/gtk/gtk-10837/reports/gtk-10837-runtime-verification-plan-20261226.md`（仅 host x86_64 对照；arm64/真机运行时未上机，未形成可执行人工门）
- `phosh/pms/pms-418/reports/pms-418-rework-device-20261226.md`（自动功能/恢复已 PASS；仅键盘激活等小项未单测，非人工门）

设备现态以**开工时** `device/scripts/device-ctl who` 为准（截至 2026-12-26 最新设备报告：Linux b 槽、内核
`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`、`/usr/libexec/phosh` stock sha `8f6dc44b…b6a69e`、
`/usr/bin/phosh-osk-stevia` 在役件 sha `13b74d18…fc909`、`/usr/bin/phoc` stock sha `0f2b6bd8…6ec882`）。
**禁止用 12-25 Android a 槽或任何旧读数代替开工现查。**

## 通用纪律（所有批次共用）

- 设备串行：先 `device/scripts/device-lock.sh --status` 为 free；开工前 claim 对应 taskboard `[human]` 任务，整轮经
  `device/scripts/device-ctl`（内部 device-lock）或 `device/scripts/device-lock.sh -w 7200 ...` 串行；同一时刻只开一个批次。
- 判所在系统只用 `device/scripts/device-ctl who`；`adb` 非空 ≠ 本机平板在 Android。fastboot 目标显式 `-s HA2EXB0E`，adb 显式 `-s HA2EXB0E`。
- 所有设备侧脚本只写 POSIX sh、整文件 `device-ctl put` 到 `/tmp` 再 `sh`；进程统计用 `ps -eo comm | grep -cx <comm>`（禁 `pgrep -x`/`pkill -x`）；外部命令一律 `timeout -k`。
- 禁止：`fastboot getvar all | head`、`fastboot fetch`（不支持）、在归档 `.img` 上跑 `fsck.f2fs -l`/`dump.f2fs`、未备份写分区/GPT/boot 槽/固件、`--set-active` 连续调用或中断。
- 每个批次开始前在宿主建证据目录 `…/artifacts/<batch>-<UTC>/`；结束写 `summary.txt`（含人工结论）与恢复读回；若中途失败按各批次「失败停手阈值」停手并恢复基线，**不得用旧产物/旧报告命令绕过**。
- 本任务只新建本报告与 taskboard draft 任务；**未改设备、未改既有报告/脚本、未 git add/commit/push**。

## 批次总表

| # | 批次 / slug | task id | level | 当前状态（来源） |
|---|---|---|---|---|
| 1 | phosh !2018 物理旋转+真实 tap+inhibit 边界（`human-batch:20261226:phosh-2018-physical`） | `t-20261226-73a9f6` | p1 | **未解（代码缺陷）/ 未上机（真实触摸+inhibit 边界）** |
| 2 | stevia !350 竖屏 split+真手指观感/长按候选（`human-batch:20261226:stevia-350-portrait`） | `t-20261226-51ff96` | p1 | **未上机**（横屏+注入触摸已 PASS） |
| 3 | phosh App 网格首滑抖动 人眼/录屏复核（`human-batch:20261226:phosh-ux-jitter`） | `t-20261226-5e74a8` | p2 | **未证实（人眼/录屏）**（帧时序 A/B 已上机） |
| 4 | UEFI/GRUB 写盘形态部署 + 物理按键/看屏（`human-batch:20261226:uefi-grub-menu`） | `t-20261226-0556e6` | p1 | 菜单/启动已真机 PASS；写盘形态与物理按键/看屏未上机 |
| 5 | Android ZUXOS 首启界面/开机向导操作（`human-batch:20261226:android-zuxos-firstboot`） | `t-20261226-1fedf7` | p2 | **未上机（人工向导逐项）/ 已进桌面一次**（12-25） |
| 6 | phoc !838 多输出/外接屏热插拔（`human-batch:20261226:phoc-838-multioutput`） | `t-20261226-2a91df` | p2 | **未上机（条件：需外接屏）** |
| 7 | kernel audio 耳机 HPH 插拔听感+TX3 模拟麦（`human-batch:20261226:kernel-audio-headset`） | `t-20261226-cc8c6a` | p2 | **未上机**（AW88461 播放/声学已 PASS） |

---

## 1. [p1] phosh !2018 物理旋转 + 真实 tap 与锁屏/overview inhibit 边界

- task：`t-20261226-73a9f6`；slug：`phosh-2018-physical`。
- 状态：2026-12-26 重做分支 `b92b97a5` 自动阶段 7/7 PASS；物理旋转**未出现按钮**（用户实操），已静态定位根因
  `on_accelerometer_orientation_changed()` 只调 `match_orientation(self)`、**漏调 `update_rotation_suggestion(self)`**（未修）；
  真实手指 tap 与锁屏/overview/竖屏全屏/maximized/`SENSOR` 档 inhibit 边界**未上机/未证实**。

### 目标
修后重测：物理旋转 → 300 ms 内出现旋转建议按钮 → 真手指点按接受并切 transform；并逐项核对 inhibit 边界与切换瞬间一帧抖动。

### 前置只读检查
1. `device/scripts/device-lock.sh --status` = free；`device/scripts/device-ctl who` 必须 `在线（Linux）`（active `_b`）。
2. 设备侧只读基线（不写）：
   ```sh
   device/scripts/device-ctl ssh 'sha256sum /usr/libexec/phosh; ps -eo comm | grep -cx phosh; systemctl is-active greetd; dpkg-divert --list | grep -c elden-phosh; apt-mark showhold'
   device/scripts/device-ctl ssh 'setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus gsettings get org.gnome.settings-daemon.peripherals.touchscreen orientation-lock'
   ```
   期望 stock phosh sha `8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e`、pids=1、greetd active、
   divert=0、hold 仅既有 `iio-sensor-proxy,libssc-bin,libssc2`；记录 `orientation-lock` 原始值与 `wlr-randr`（基线 `Transform: 270` / `Scale: 3.199219`）。
3. 传感器只读：`device/scripts/device-ctl ssh 'timeout -k 3 8 monitor-sensor'`（只读；确认 `AccelerometerOrientation` 能出 `normal/left-up/right-up/bottom-up`）。

### 设备锁与恢复基线
- 整轮设备操作经 `device-ctl` / `device-lock.sh`；人工操作阶段脚本持续持锁或至少不让其他任务碰设备。
- **恢复基线**：stock `/usr/libexec/phosh` sha `8f6dc44b…b6a69e`；divert=0；hold 无 phosh；pids=1；greetd active；
  `G_MESSAGES_DEBUG` 不在 phosh environ；临时件无残留；`orientation-lock` 回测前值；`Transform: 270`。
  ⚠ 已知坑：旧脚本 cleanup 用 `runuser ... dbus-run-session -- gsettings set` 写不到在线会话总线；收尾必须用**在线会话总线**
  `setpriv --reuid=1001 ... DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus gsettings set ... orientation-lock <原值>` 并读回。
  ⚠ `loginctl lock-session` 在本机返回 `Access denied ... interactive authentication`（人工门，勿绕过/勿依赖）。

### 精确命令 / 脚本入口
**agent 能自动做的部分（构造前置，必须先完成）**：
1. 在源树 `/tmp/phosh-2018-rework-20261226`（对应草稿补丁 `phosh/shell/phosh-2018/drafts/phosh-2018-rework-20261226/patches/0002-rotation-manager-Add-a-sensor-suggest-mode.patch`）
   修 `src/rotation-manager.c`：`on_accelerometer_orientation_changed()` 补调 `update_rotation_suggestion(self)`，并检查 `set_mode`/`blank`/`inhibit` 路径是否也需喂入。
2. 重建 + 自动回归：
   ```sh
   NAME=phosh-2018-rework bash phosh/scripts/build-phosh-fork-tests.sh /tmp/phosh-2018-rework-20261226
   device/scripts/device-lock.sh -w 7200 bash -c 'bash phosh/shell/phosh-2018/scripts/phosh-2018-rework-device-test.sh'
   ```
   记录新件路径/sha256（脚本里 `BIN/BIN_SHA` 需同步）。自动 7/7 通过后再进入人工段；**不要用带缺陷的 `d59c020d…` 件直接做人工物理旋转**。
3. 部署与监视：按 `phosh-2018-rework-device-test.sh` 的部署/置档/fixture 路径（`phosh/scripts/phosh-install.sh --install`、gdb 置
   `mode=SENSOR_SUGGEST(2)` / `orientation-locked=0` / `suggestion-inhibited=0`、`io.elden.P1FullscreenTest` 全屏夹具、
   journal 实时打印）。`phosh/shell/phosh-2018/scripts/phosh-2018-physical-test.sh` 是旧 P0 脚本（`BIN` 仍钉旧 `563876e6`），
   若复用必须把 `BIN/BIN_SHA` 改成修后重做件，并修其 cleanup 在线总线写回。
4. 自动采集 `state`（gdb `SUGG orient` / `BUTTON transform` / `claimed`/`inhibited`）、journal 计数、截图、收尾恢复 stock 并逐项读回。

**必须人做的部分**：
1. 解锁/保持桌面（`device-ctl unlock` 或按屏；`lock-state` 有已知 greeter 假阴性）；确认屏上无锁屏遮挡、`orientation-lock` 为关闭。
2. 真实物理旋转：竖直 `normal`、`left-up`、`right-up`、`bottom-up` 每个方向 ≥2 次（慢转+快转各一次）；观察建议按钮是否在左上出现/5 s 消失；
   每个方向至少真手指点按一次按钮。记录方向是否滞后/抖动翻转（旧报告 §6.3 偶发未归因）。
3. inhibit 边界（每项各做一次并口述现象，agent 同步读 journal/state）：
   - **锁屏**：物理电源键熄屏/亮屏到锁屏（不要用 `loginctl lock-session`），旋转机身 → 不应出现建议按钮；
   - **overview**：桌面按 `Super`（或 `device-ctl key 125`）进 overview → 旋转 → 不应出现建议按钮；
   - **竖屏全屏**：`wlr-randr --output DSI-1 --transform 0` + 全屏 app 前台 → 旋转 → 应 `inhibited=1`、无按钮；关闭 app 后恢复；
   - **maximized app**：普通窗口最大化 → 旋转 → 观察是否应抑制/无按钮（按设计口径记录实际）；
   - **SENSOR 档**：gdb `set-mode 1`（普通自动旋转档）→ 旋转 → 应自动旋转而非建议按钮；切回 mode 2 复位；
   - **切换瞬间**：桌面 ↔ app 切换时人眼看是否出现一帧按钮闪现/布局抖动。
4. 结束时口头给出每项「通过/失败 + 现象」，agent 落盘 `summary.txt`。

### 屏上操作步骤（速查）
上滑解锁 → 保持桌面（横屏 270）→ 按 §「必须人做」2 的顺序转机身并点按钮 → 依次做锁屏/overview/竖屏全屏/maximized/SENSOR 档边界 →
回报现象；全程不要打开「自动旋转/旋屏锁定」开关（打开会 release accelerometer，无建议）。

### 通过判据
- 物理旋转：`AccelerometerOrientation` 变化后 ≤300 ms，journal/state 出现 `SUGG orient=right-up|left-up|bottom-up` 与
  `BUTTON transform=1|2|3`；5 s 无操作清回 `SUGG orient=(null)`、`BUTTON transform=0`；`normal` 按设计不产生建议；
  每个方向 ≥2 次一致。
- 真实 tap：`Rotation suggestion N accepted` + 屏幕 transform 切换（`wlr-randr` 读回对应 90/180/270）+ 按钮隐藏。
- inhibit：全屏/overview/锁屏等按设计抑制（`inhibited=1`/`claimed=0` 或按实现口径），关闭/退出后恢复 `claimed=1 inhibited=0`、无 stale claim/release 泄漏；
  无 `critical`/`assertion`；`ps -eo comm | grep -cx phosh` 恒 1；无崩溃/core。
- 无 `failed_claim`/`stale` 计数 >0；恢复 stock 全部读回通过。

### 失败停手阈值
- 任一方向连续 2 次物理旋转仍无 `SUGG`/无按钮 → **停**，保存 journal + 传感器读数 + 屏录/照片，记「未解」，不无限重试。
- 按钮出现但真手指 tap 无 `accepted` 或 transform 不切/切错、按钮位置不可点/遮挡 → 停，记「未解」。
- phosh 进程 ≠1 / 崩溃 / `critical` 或 `assertion` >0 / claim-release 泄漏 / greetd 异常 → 立即停，恢复 stock 并记录。
- 启动失败/黑屏/卡死 >30 s → 物理断电/重启回 b 槽 Linux，勿叠做。

### 证据落盘路径
`phosh/reports/artifacts/phosh-2018-physical-20261226-<UTC>/`（或更新 `phosh/reports/artifacts/phosh-2018-rework-device-20261226/` 下新子目录）：
`rotation-journal.txt`、`summary.txt`、`state-*.txt`、`screenshots/`（grim + 人工照片/录屏文件说明）、`restore-verification.log`；
结论回写 `phosh/shell/phosh-2018/reports/phosh-2018-physical-rotate-20261226.md` 或新建同日报告。

---

## 2. [p1] stevia !350 竖屏 split + 真手指观感 / 长按候选

- task：`t-20261226-51ff96`；slug：`stevia-350-portrait`。
- 状态：横屏 split 几何 + 9 键注入流 + 功能键 + spacer 不可按 + 恢复测前件已上机 PASS；
  **未上机**：竖屏（transform 0/90/180）split 几何与拇指可达性、真手指落点观感、长按字符候选弹窗、`key-drag` 开启时跨键滑动。

### 目标
在竖屏与横屏下用真手指复核 split 双簇/双 space 几何与手感，验证长按字符候选弹窗；不扩到自动/自动切宽布局设计。
被测件固定为 rework 候选 sha `42acc13bd20643d5f5c94ae127582cd183171fb79e05a450c8afc2eeb59a3ff4`
（证据目录 `phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/bin/phosh-osk-stevia.r350-1e2295d`，分支 `1e2295d`）。

### 前置只读检查
```sh
device/scripts/device-lock.sh --status
device/scripts/device-ctl who
device/scripts/device-ctl ssh 'sha256sum /usr/bin/phosh-osk-stevia; dpkg -V phosh-osk-stevia; dpkg-divert --list | grep -c phosh-osk; apt-mark showhold; systemctl --user -M xuqianhui1001@.host is-active mobi.phosh.OSK; ps -eo comm | grep -cx phosh-osk-stevi'
device/scripts/device-ctl ssh 'setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 wlr-randr; setpriv --reuid=1001 ... gsettings get org.gnome.desktop.input-sources sources; gsettings get org.gnome.desktop.a11y.applications screen-keyboard-enabled 2>/dev/null'
```
期望在役 stevia sha `13b74d18fac4bbea222f15818aafdfd3e4551ae9e222335d4828acac853fc909`（测前在役件，非包原件；
`dpkg -V` 既有 `??5??????`；包原件在设备 `/usr/local/src/phosh-osk-stevia.orig-0.59.0` sha `23b83b5b…2e73`），OSK active，pids=1；
基线横屏 `Transform: 270 / Scale: 3.199219`（逻辑 950.23×595.15）。记录 `osk-features`（基线 `['key-indicator']`）。

### 设备锁与恢复基线
- 全程经 `device-ctl`/`device-lock.sh`；设备侧脚本 POSIX sh、`put /tmp` 再 `sh`。
- **恢复基线 = 测前在役件** sha `13b74d18…fc909`（设备备份 `/root/bak-stevia-pre-r350-20261226` 与宿主
  `phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/backup/phosh-osk-stevia.pre-13b74d18`）；OSK active PIDs=1；
  布局回常规 `English (US)`；Transform 270 / Scale 3.199219；`/tmp` 无残留；`failed=0`、critical=0、assertion=0。
  注：`loginctl lock-session` 报 `Access denied ... interactive authentication`（已记人工门），不要用；恢复后屏幕保持桌面态属正常。

### 精确命令 / 脚本入口
**agent 能自动做的部分**：
```sh
# 1) 备份与部署（被测件 sha 42acc13b…）
device/scripts/device-ctl put phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/bin/phosh-osk-stevia.r350-1e2295d /tmp/stevia-r350 --mode 755
device/scripts/device-ctl ssh 'install -m755 /tmp/stevia-r350 /usr/bin/phosh-osk-stevia; sha256sum /usr/bin/phosh-osk-stevia; rm -f /tmp/stevia-r350; systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK'
# 2) 解锁/打开输入靶子（可选）：device-ctl swipe 475 570 475 150 400；靶子可放 /tmp/elden-osk-flow-target
# 3) 旋转到竖屏（0=原生 1904x3040；90/180 逐个测）；横屏回 270：
device/scripts/device-ctl ssh 'setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 wlr-randr --output DSI-1 --transform 0'
# 4) 每个方向先 device-ctl grab 截屏（逻辑坐标不得盲点）；先用已知横屏坐标：
#    OSK 菜单键 逻辑(150,543) → 菜单第 2 项 `English (US) (Split)` 逻辑(225,342)
#    （竖屏坐标随 transform 变化，先 grab 量取再 tap，禁止沿用横屏坐标）
# 5) 采集时 journalctl -b _COMM=phosh-osk-stevi 计数 critical/assertion；截屏/录屏；结束恢复。
# 恢复：
device/scripts/device-ctl put phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/backup/phosh-osk-stevia.pre-13b74d18 /tmp/stevia-restore --mode 755
device/scripts/device-ctl ssh 'install -m755 /tmp/stevia-restore /usr/bin/phosh-osk-stevia; sha256sum /usr/bin/phosh-osk-stevia; rm -f /tmp/stevia-restore; systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK'
# 读回：sha=13b74d18…fc909、OSK active、failed=0、Transform 270、/tmp 无残留、布局回 English (US)
```
**必须人做的部分**：
1. 真手指在竖屏/横屏 split 上输入一段测试串（至少覆盖左右簇各 4 键、左右 space、shift、backspace、123、enter、逗号/句点）；
   报告落点是否准、拇指舒适度、中央空档/中缝宽度（41.7% 逻辑宽）是否误触或够不到。
2. 长按字符候选：长按字母键（如 `a/e/o`）看候选弹窗是否出现、位置是否被屏幕边裁切、选择候选是否插入正确字符；对双簇各测一次。
3. 滑动：同键内滑动是否出字；跨键滑动（当前 `osk-features=['key-indicator']`，预期取消）；若试点 `key-drag` 开启须单独记。
4. 视觉：竖屏 4 行是否完整显示不被 dock/边缘裁切、键距合理；口述「可用/不可用 + 具体问题」。

### 屏上操作步骤（速查）
解锁 → 菜单键切 `English (US) (Split)` → 切竖屏 transform 0（再试 90/180）→ 真手指双拇指输入 → 长按字母选候选 →
截图/录屏（人工手机拍屏可作观感证据）→ 切回横屏 270 → 由 agent 恢复测前件。

### 通过判据
- 竖屏（0/90/180）split 双簇、双 space 完整可见、无裁切/重叠/溢出屏；双拇指可达（人工判定 + 截图几何量测辅助）。
- 真手指 9 键/功能键/space 输出与预期逐字一致（可用靶子文本或简单文本 app 读回）；长按弹候选且选字正确。
- 无 `critical`/`assertion`、OSK PID 稳定且 `ps -eo comm | grep -cx phosh-osk-stevi`=1、`failed`=0、无 core。
- 恢复后 sha `13b74d18…fc909`、active、Transform 270、布局回 `English (US)`、`/tmp` 无残留。

### 失败停手阈值
- split 在任一竖屏 transform 下无法选中/菜单消失/布局退化（如键重叠、space 消失）→ 停，留截图+日志，记未解。
- 长按候选不弹、弹窗被裁切到无法选择、或选字错 → 停，记未解（不要连点试）。
- 出现 critical/assertion/OSK crash/PID 变化/输入卡死 → 立即停并恢复测前件。
- 若 os-features 与报告不一致或设备在役件 sha 不是 `13b74d18…` → 先停对账，不部署。

### 证据落盘路径
`phosh/stevia/reports/artifacts/stevia-350-human-portrait-20261226-<UTC>/`：
`logs/`（pre-state/deploy/geometry/journal/restore）、`screenshots/`（竖屏各 transform + 长按候选 + 人工录屏文件索引）、
`summary.txt`（含人工手感/观感结论）；回写 `phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md` §6 或新建报告。

---

## 3. [p2] phosh App 网格首滑抖动 — 人眼 / 录屏复核

- task：`t-20261226-5e74a8`；slug：`phosh-ux-jitter`。
- 状态：帧时序 A/B 已上机（单枚隔离 n=3/臂）：基线 max gap 中位 242.4 ms（66.7–363.6），仅 !2007 84.8 ms（18.2–90.9），
  仅 #607 24.2 ms（24.2–187.9），组合 24.2 ms（18.2–36.4）；**人眼观感/录屏复核未证实**；设备无 `wf-recorder`/`kooha`。
- 候选件：`device/out/phosh-059-jitter-ab/phosh-0.59.0-bothfixes` sha `fd6806bd…0cf3c2`；
  单枚件 `phosh-0.59.0-2007only`（`4d83c16d…`）/`phosh-0.59.0-607only`（`be751c9c…`）；原 stock `phosh-0.59.0-orig` sha `8f6dc44b…b6a69e`。

### 目标
人眼（及外部录屏）确认：基线是否可见「开始时抽搐/上下抖动」，bothfixes 是否消除且无观感回归；不重复已完成的 vblank 自动读数。

### 前置只读检查
```sh
device/scripts/device-lock.sh --status
device/scripts/device-ctl who
ls -l device/out/phosh-059-jitter-ab/   # bothfixes/orig 存在并核 sha256
device/scripts/device-ctl ssh 'sha256sum /usr/libexec/phosh; dpkg-query -W phosh phoc; dpkg-divert --list | grep -c phosh; apt-mark showhold; strings /usr/libexec/phosh | grep -c phosh-btn-preloaded-icon; ps -eo comm | grep -cx phosh; ps -eo comm | grep -cx phoc'
```
期望 stock sha `8f6dc44b…`、phosh `0.59.0-1+b1`、phoc `0.59.0-1`、divert=0、hold 无 phosh、strings 计数 0、phosh/poc=1。
设备状态：Linux b 槽；DSI-1 `1904x3040@165Hz`、Transform 270、Scale 3.199219。

### 设备锁与恢复基线
- 整轮经 `device-lock.sh -w 7200` / `device-ctl`；每个 A/B 轮次间用
  `device-ctl ssh 'loginctl terminate-user xuqianhui1001; systemctl restart greetd'` 干净重建会话（报告实测：仅 `restart greetd`
  连续多轮会残留 `gnome-session-init-worker` ⇒ 新会话卡住不拉 phosh）。
- 恢复基线：`/usr/libexec/phosh` = `8f6dc44b…b6a69e`（orig 件），无 `.dpkg-dist`/divert/hold、strings `phosh-btn-preloaded-icon`=0、
  phosh=1/phoc=1、无残留 `/tmp`；结束照报告 §5 读回。

### 精确命令 / 脚本入口
**agent 能自动做的部分**：
```sh
# 基线轮（stock 在役，若已是 stock 跳过部署）：
# 重建干净会话 → 等 phoc=1/phosh=1 连续 3 s → 上滑解锁 → 等桌面窗口稳定 3 s → Super 进 overview
device/scripts/device-ctl ssh 'loginctl terminate-user xuqianhui1001; systemctl restart greetd'
device/scripts/device-ctl swipe 475 520 475 150 300
device/scripts/device-ctl key 125            # Super 进 overview app grid
sleep 2.5; device/scripts/device-ctl grab /tmp/.../before.png
# 候选轮部署 bothfixes（写前记录原 sha；不设 divert）
device/scripts/device-ctl put device/out/phosh-059-jitter-ab/phosh-0.59.0-bothfixes /usr/libexec/phosh --mode 755
device/scripts/device-ctl ssh 'sha256sum /usr/libexec/phosh'
# 同方式重建会话/解锁/进 overview；结束后恢复 orig：
device/scripts/device-ctl put device/out/phosh-059-jitter-ab/phosh-0.59.0-orig /usr/libexec/phosh --mode 755
device/scripts/device-ctl ssh 'loginctl terminate-user xuqianhui1001; systemctl restart greetd'
# 可选辅助：phosh/ux/scripts/ux-capture.sh run <scene> --allow-input（帧采样，不替代人眼）
# 可选辅助：drm_vblank_event trace（见 ux-app-grid-jitter-single-patch-20261224.md §2）
```
**必须人做的部分**：
1. 在 overview app grid 就绪后，**第一次**用手指轻滑/快速上下滑动图标网格（上下各一次），观察最初 0–1 s 是否出现抽搐/上下抖动；
   每臂做 3 轮（每轮需 agent 先重建会话保持「首滑」语义），记录「明显 / 轻微 / 无」与出现时机。
2. 如条件允许，用**外部手机/相机拍屏录屏**覆盖首滑 0–1 s（设备自带无录屏链路）；文件名/时长写进 `summary.txt`。
3. A/B 顺序：先 stock 基线 3 轮 → bothfixes 3 轮；如时间允许，补 2007only 与 607only 各 1 轮看观感。
4. 观察是否有回归：图标缺图/错位、网格卡住、滑动后行变化正常；结束时口述「是否可判已修复」。

### 屏上操作步骤（速查）
解锁 → 按 `Super` 进 overview → 等图标网格完全出现（agent 确认桌面/窗口稳定）→ 首次上下轻滑 → 观察并录屏 →
`loginctl terminate-user` + restart greetd 重建 → 换候选件重复 → 恢复 stock。

### 通过判据
- 基线：人工至少 1/3 轮看到首滑抖动/抽搐（与帧时序基线大间隙方向一致）；记录现象描述。
- bothfixes：3/3 轮首滑 0–1 s 无可见抽搐/上下抖动；图标/布局/滑动结果无回归；`phosh`/`phoc` 进程稳定无 CRITICAL/崩溃。
- 恢复：stock sha `8f6dc44b…`、strings 计数 0、无 divert/hold、pids=1、无残留。

### 失败停手阈值
- bothfixes 仍可见抖动/抽搐（即使 vblank 指标收敛）→ 停，记「人眼未通过/因果未定」，不写「已修复」。
- 基线 3 轮人眼均完全不可见抖动 → 停，记「人眼未复现」，保留自动读数作为唯一证据，不扩大测试。
- 部署后 phosh 起不来 / greetd 卡住 >60 s / 崩溃 / 需重启两次仍无会话 → 停，恢复 orig 并读回。
- 出现布局回归（图标空白/错位）→ 停，恢复 stock 并留截图。

### 证据落盘路径
`phosh/reports/artifacts/ux-app-grid-jitter-human-20261226-<UTC>/`：
`summary.txt`（逐轮人工评分+备注）、`screenshots/before-*.png`、`recording-*.mp4`（外部录屏放置或说明路径）、`deploy-restore.log`；
结论回写 `phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-single-patch-20261224.md` 追加节或新建 `...-human-20261226.md`。

---

## 4. [p1] UEFI/GRUB 双系统菜单视觉交互

- task：`t-20261226-0556e6`；slug：`uefi-grub-menu`。
- 状态（12-26 晚）：菜单/启动已真机 PASS（`uefi/reports/uefi-logfs-selfblind-fix-20261226.md` §5.0）；**写盘形态（`recovery_b`/BCB）与物理按键/看屏未上机**；
  Android a 菜单臂（方案 G，U1–U5）**未上机/未证实**，首轮不进默认菜单。
- 前置硬件/风险认知：进 fastboot 物理键 = **音量下 + 电源**；GRUB 菜单键 = **音量上/下移动、电源键确认**；Mu UEFI p69 有
  PrePi 3×25 s 台阶停留（~75 s 属正常，勿判死机）；Linux 关机慢（#954，~91 s），软重启/回 fastboot 预算 ≥180–240 s；
  `--set-active` 单发+读回、禁连续/中断。

### 目标
在 P0 主机备料、用户逐步批准 P1/P2 写盘的前提下，**人工在场完成 P3 视觉交互**：看 Mu UEFI 信标/台阶 → 看 GRUB 菜单 →
钥匙按键选 Linux 项 → 看屏并拍照 → 验证启动后 cmdline 唯一令牌/无 `broken padding`、清 BCB 回归 ABL 直启。
（P4 路线 2 GRUB 直接起 Android a 为单独实验，需用户另行裁定，不纳入本批次默认。）

### 前置只读检查
```sh
device/scripts/device-lock.sh --status
device/scripts/device-ctl who           # 截至 12-26 报告为 Linux b 槽；不得沿用 12-25 a 槽口径
SERIAL=HA2EXB0E device/scripts/slot-switch.sh status 2>/dev/null || true
# Linux 侧只读：
device/scripts/device-ctl ssh 'uname -r; qbootctl -a 2>/dev/null || true; sha256sum /dev/disk/by-partlabel/boot_b 2>/dev/null; dd if=/dev/disk/by-partlabel/misc bs=4096 count=1 2>/dev/null | sha256sum; xxd -l 4 /dev/disk/by-partlabel/dtbo_b 2>/dev/null; blkid /dev/sda17; ls -la /boot'
# 主机资产只读复核（未改）：
sha256sum device/out/uefi-bslot-20261121/esp4k.img device/out/uefi-20261104R21-hostdiag-r1.img 2>/dev/null || true
ls -l device/backup/HA2EXB0E-16+512/redeploy-20261224/pre/{recovery_b,vendor_boot_b,misc}.img 2>/dev/null || true
```
期望基线（见 survey §5.2）：`boot_b` sha `d7265948…e46b41`；`misc` 头 4K `ad7facb2…`（全 0）；`dtbo_b` 首 4B != `d7b7ab1e`；
`recovery_b` sha `dfaf3dde…`（TWRP 备份）、`vendor_boot_b` sha `9202b2f4…`（空 ESP 备份）；`/boot` 空；`blkid /dev/sda17` LABEL=`linux`；
`current-slot`（在 fastboot 时）先读回记录。

### 设备锁与恢复基线
- 整轮设备锁持有，所有写盘步骤**逐条经用户批准**；一次设备窗口只推进一个写面；任何读回不符立即停，不叠做、不自动重试。
- **恢复基线**：`misc` 头 4K 全 0（`ad7facb2…`）、`recovery_b` / `vendor_boot_b` 回 `pre/` 备份 sha、`linux17:/boot` 恢复写前状态（初始空）、
  active 槽放回用户要求一侧（Linux b；去 Android a 走单发 `--set-active=a` + 读回）、`boot_b` 全程不动 sha `d7265948…`、`/sys/firmware/efi` 不存在。
  写前必须补 dump：LUN4/LUN0 GPT 双表（12-25 10:02 lun4 非最终态）、`boot_b`、`vbmeta_b`、`dtbo_b`、`dtbo_a`、`recovery_b`、`vendor_boot_b`、`misc` 头 4K、
  存 `device/backup/HA2EXB0E-16+512/uefi-deploy-20261225/` 并记 SHA256SUMS。历史回滚路径见 survey §4.6。

### 精确命令 / 脚本入口
**agent 能自动做的部分（P0 主机备料 + 请求批准）**：
```sh
# P0-1 UEFI payload 复核（首选 p69；备选 pc2）
REPACK_BASE=$PWD/device/out/uefi-20261104R21-hostdiag-r1.img \
  bash uefi/mu-silicium/scripts/uefi-r21-p7-ladder.sh --gen p69 --mkimg-only --outdir /tmp/uefi-p69-check
# 期望 p69 sha 38202e12…4fcc；备选 pc2 sha 271117f1…98d4
# P0-2 ESP 底座：device/out/uefi-bslot-20261121/esp4k.img sha af97b799…；内含过期 grub/grub.cfg（用 linux17），需更新
# P0-3 从当前 boot_b 解出 Image/initrd.img/elden.dtb；grub.cfg 用 search --no-floppy --label linux、root=LABEL=linux、
#      elden_root=LABEL=linux androidboot.slot_suffix=_b elden_bootmenu=grub elden_grub_token=20261225；另写 /boot/grub/grub.cfg
# P0-4 QEMU 预检：device/scripts/qemu-full-chain-smoke.sh（仅验 GRUB→EFI-stub→Image→initrd/init，不等于设备 BDS/ESP 绿）
# P1-2 单发切槽（用户批准后）：timeout -k 5 30 fastboot -s HA2EXB0E --set-active=b ; 读回 current-slot=b / slot-unbootable:b=no / slot-successful:b=yes
# P1-4 新 dump LUN4/LUN0 GPT 双表与关键分区备份；校验 sha 基线（见 survey §5.2）
# P2-2/P2-3 单条写（用户批准后）：
#   timeout -k 5 600 fastboot -s HA2EXB0E flash vendor_boot_b <新 ESP 或 esp4k.img>
#   timeout -k 5 600 fastboot -s HA2EXB0E flash recovery_b /tmp/uefi-p69-check/uefi-preamble69-r1.img
#   回 Linux 后逐字节读回 sha（vendor_boot_b 整分区 / recovery_b bs=4096 count=16405 = 38202e12…）
# P2-5 写 linux17:/boot/{Image,initrd.img,elden.dtb} 与 /boot/grub/grub.cfg；同步 ESP 过期 cfg；只读校验
# P3-1 写 BCB（用户批准后）：4KiB 件 sha 8698abf4…（buf[0:13]="boot-recovery" 其余 0）
#   dd if=/tmp/bcb-4k.bin of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync；读回头 4K sha
# 清 BCB：dd if=/dev/zero of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync；读到 ad7facb2…
```
**必须人做的部分（P3 视觉交互 + 物理按键）**：
1. 在 P3-2 `sync; reboot` 前确认人已在设备旁；启动后**看屏并拍照**：
   - Mu UEFI 输出/信标与 3×25 s 台阶停留（约 75 s 属设计，不要提前断电）；
   - 随后应出现 GRUB 菜单（gfxterm）；**不是**直接回 Android、不是直接进 fastboot、不是无屏黑屏。
2. 用**音量上/下移动高亮，电源键确认**选默认 Linux 项（或等 timeout 默认项）；拍菜单屏确认可读、可移动、可确认。
3. 启动后看屏确认进入 Linux（或由 agent 读 SSH/日志）；记录画面时序与异常（花屏/黑屏/重启循环）。
4. 失败时人工物理兜底：长按电源 10 s 断电 → 音量下 + 电源进 fastboot（或清 BCB 后 normal boot）；拍照/录屏保全现场。
5. 清 BCB 后配合做一次「日常路径回归」重启，确认看屏直接进 Linux（不经过菜单）。

### 屏上操作步骤（速查）
确认照片机就绪 → agent 写 BCB → 普通重启 → 看 Mu UEFI 台阶（等）→ GRUB 菜单出现拍照 → 音量上下移动、电源确认选 Linux →
看内核/桌面启动 → agent 验证 cmdline 令牌与健康 → agent 清 BCB → 重启看屏确认 ABL 直启 Linux。

### 通过判据
- 屏幕出现 Mu UEFI 输出/信标（p69 约 75 s 台阶），随后出现 GRUB 菜单；菜单可读、音量键可移动、电源键可确认。
- `/proc/cmdline` 出现 grub.cfg 唯一令牌（如 `elden_bootmenu=grub` / `elden_grub_token=20261225`，非 ABL 直启 cmdline）；
  `uname -r` = vk212；root 挂载 `LABEL=linux`；`boot_id` 变化；SSH 通；dmesg 无 `broken padding`/`no cpio magic`；
  ramoops 因 DTB disabled 不注册（不写坏 initrd）。
- 清 BCB 后普通重启 `/proc/cmdline` 无 GRUB 令牌、含 ABL `androidboot.slot_suffix=_b`；`boot_b` sha 仍 `d7265948…`；
  `qbootctl -a`=b、`slot-unbootable:b`=no；`misc` 头 4K 回 `ad7facb2…`；`dtbo_b`/`dtbo_a` 未变。
- 所有写盘步骤读回 sha 与写入件一致；每次操作有日志+照片落盘。

### 失败停手阈值
- 正常重启 240 s 内无 Mu 画面/无 GRUB 菜单（黑屏/直接回 Android/落 fastboot）→ **停**，不连发重试；长按电源 10 s → 音量下+电源进 fastboot →
  清 BCB（4K 零）回 Linux，检查槽属性/备份，必要时按 survey §4.6 回滚 `recovery_b`/`vendor_boot_b`。
- GRUB 菜单出现但 Linux 项失败（黑屏、`broken padding`/`no cpio magic`、无令牌、自动回落 Android/fastboot）→ 停，清 BCB、拍照留证、回滚。
- 任一 `fastboot --set-active` 报错/中断/读回不符、`ValidateSlotGuids`、slot retry/unbootable 异常 → 停，**不重复 `--set-active`**；
  物理断电，按 survey §4.6 用本轮新备份的 LUN4 双表恢复（需另行批准）。
- 任一写后读回 sha 不符 → 立即停，不继续下一步写；按 §4.6 回滚对应对。
- 电池/温度/掉电异常或 USB 消失（`qdl reset` 报错）→ 停手请用户物理断电。

### 证据落盘路径
`uefi/reports/artifacts/uefi-grub-human-20261226-<UTC>/`：`screen-photos/mu-*.jpg`、`screen-photos/grub-menu-*.jpg`、`screen-photos/after-*.jpg`、
`logs/{baseline,dump,write,readback,cmdline,boot_id,qbootctl,misc,restore}.txt`、`screen-notes.md`（人工时序/现象/判定）、`summary.txt`；
结论回写 `uefi/reports/uefi-grub-menu-human-20261226.md`（或 concat 到 survey 后续报告）。

---

## 5. [p2] Android ZUXOS 首启界面 / 开机向导操作

- task：`t-20261226-1fedf7`；slug：`android-zuxos-firstboot`。
- 状态：12-25 修复 super LP extents + `Factory data reset` 后 a 槽**已进桌面一次**（`sys.boot_completed=1`、slot `_a`、指纹
  `ZUXOS_1.5.10.259_260611_PRC`、`ro.boot.veritymode=disabled`、SELinux Enforcing；`system_a` build.prop 已回原厂、`vendor_a` 3 debug 块暂留）；
  首启向导/桌面逐项操作未在仓内留档；12-26 设备报告显示设备已回 Linux b 槽。

### 目标
人工看屏完成一次 ZUXOS a 槽首启/开机向导交互（语言、Wi‑Fi/跳过、协议、跳过登录进桌面）与设置/桌面基本操作（重点：开发人员选项不再崩），
验证首启时限内不被打断、桌面可达；结束回 b 槽 Linux 并核对 `boot_b`/`misc`/`linux17` 未伤。

### 前置只读检查
```sh
device/scripts/device-lock.sh --status
device/scripts/device-ctl who                    # 确定当前在 Linux b 还是 Android a
adb devices                                       # 只认 HA2EXB0E；别把其他手机当平板
SERIAL=HA2EXB0E device/scripts/slot-switch.sh status 2>/dev/null || true
# 若已在 Android：只读核对现状
adb -s HA2EXB0E shell 'getprop sys.boot_completed; getprop ro.boot.slot_suffix; getprop ro.build.fingerprint; getprop ro.debuggable; getprop ro.boot.veritymode; getenforce'
# 若在 Linux：确认 b 槽基线后再切
device/scripts/device-ctl ssh 'qbootctl -a 2>/dev/null; sha256sum /dev/disk/by-partlabel/boot_b 2>/dev/null; dd if=/dev/disk/by-partlabel/misc bs=4096 count=1 2>/dev/null | sha256sum; uname -r'
```
期望基线：`boot_b` sha `d7265948…e46b41`；`misc` 头 4K `ad7facb2…`；Linux 内核 vk212/`g0c176e8fd5eb`；当前 active 槽以现查为准
（12-26 报告为 `_b`；若已是 `_a` 直接走 Android 步骤）。**禁止**连续调用 `--set-active`；写前确认已备份（redefine 前次 `pre/` 在盘）。

### 设备锁与恢复基线
- 目标设备显式 `HA2EXB0E`；整轮经 `device-lock.sh`/`device-ctl`/`slot-switch.sh`（`slot-switch.sh` 自身持锁并拆单条 fastboot 命令）。
- **恢复基线 = Linux b 槽**（用户当前日用系统）：结束从 Android 侧 `adb -s HA2EXB0E reboot bootloader` → **单发**
  `fastboot -s HA2EXB0E --set-active=b` + 读回 `current-slot=b`/`slot-unbootable:b=no`/`slot-successful:b=yes` → `fastboot -s HA2EXB0E reboot`
  → 等 SSH 回、`uname -r` vk212、`qbootctl -a`=`_b`（或 `slot-switch.sh b --reboot` 并给 `SER=HA2EXB0E`）。核对 `boot_b` sha `d7265948…`、
  `misc` 头 4K 仍为 `ad7facb2…`、`linux17` 未写。
- ⚠ 首次启动/恢复出厂后 Lenovo logo 停留 **~72 s 属正常，不要打断**；中断 = 扣 retry（7 次自标 UNBOOTABLE），主机等待预算 ≥180 s。
- ⚠ 不做任何 super/LP extent 写入（已修复状态）；不刷 `-w`/原厂线刷（会吞 linux17）；`fsck.f2fs -l` 禁对归档 img 运行。

### 精确命令 / 脚本入口
**agent 能自动做的部分（切槽 + 只看读数 + 恢复）**：
```sh
# 切到 Android a（当前若在 Linux；单发读回）：
SER=HA2EXB0E device/scripts/slot-switch.sh a --reboot
# 若脚本在 Linux 侧软进 bootloader 慢（~91 s 关机 + 枚举），按提示等，或手动：
#   device/scripts/device-ctl boot-bootloader --yes；fastboot devices 只认 HA2EXB0E；
#   timeout -k 5 30 fastboot -s HA2EXB0E --set-active=a；fastboot -s HA2EXB0E getvar current-slot（必为 a）
#   timeout -k 30 fastboot -s HA2EXB0E reboot
# Android 上线后只读采集（人工向导前后）：
#   adb -s HA2EXB0E wait-for-device；adb -s HA2EXB0E shell getprop sys.boot_completed / ro.boot.slot_suffix / ro.build.fingerprint
#   adb -s HA2EXB0E shell 'dumpsys window | grep -E "mCurrentFocus|mFocusedApp"'；adb -s HA2EXB0E exec-out screencap -p > boot.png
# 人工操作后复核：设置→开发人员选项不崩；adb logcat -d -b crash 无 Settings RuntimeException
# 回 b 槽（单发+读回+重启；slot-switch.sh 会置 boot_b successful）：
SER=HA2EXB0E device/scripts/slot-switch.sh b --reboot
# 读回：uname -r=vk212、qbootctl -a=_b、boot_b sha d7265948…、misc 头 4K ad7facb2…、linux17 未写
```
**必须人做的部分**：
1. 看屏守护首启：设备重启后盯 Lenovo logo/ZUXOS 动画/首启向导，**~72 s logo 不打断**；若出现「Can't load Android system / data may be corrupt」
   recovery 画面，停手记录（不自行 Try again/Factory reset，回报用户裁定）。
2. 首启向导操作：选择语言（简体中文/默认）→ 连接或跳过 Wi‑Fi（注意本机 USTC 校园网/热点选项）→ 同意协议 → 跳过登录/完成设置进入桌面
   （若已过向导则改为验证桌面图标/launcher 正常、无占位/ANR）。
3. 桌面与设置操作：
   - 打开「设置」→「关于平板」确认指纹 `ZUXOS_1.5.10.259_260611_PRC`；
   - 打开「设置」→「开发人员选项」确认**不再崩溃退出**（12-25 修复项）；返回设置首页；
   - 滑一下桌面/打开一个预装 app（如设置/图库/浏览器）确认界面可点、无黑屏/卡死；检查屏幕触摸/旋转（可横竖各一次）。
4. 记录向导每一屏是否正常、有无异常弹窗/无网络提示/AI 服务提示（历史归档 `Android/archive/android-slim-v2-20261119.md` §2 H3 提过 AI 路径异常，若出现记下屏幕文字）。
5. 操作完毕后回报「首启向导完成 / 开发人员选项正常 / 其他现象」，由 agent 切回 b 槽并读回。

### 屏上操作步骤（速查）
agent 单发切 a + 重启 → 看屏等首启/向导（logo 72 s 勿动）→ 逐屏点按完成向导进桌面 → 打开设置→关于/开发人员选项 →
打开一个 app/滑桌面 → 口述结果 → agent 单发切 b + 重启 → 看屏确认 Linux 桌面/SSH 回归。

### 通过判据
- `sys.boot_completed=1`、`ro.boot.slot_suffix=_a`、指纹 `Lenovo/TB322FC_PRC/...:ZUXOS_1.5.10.259_260611_PRC:user/release-keys`、
  `ro.boot.veritymode=disabled`、SELinux `Enforcing`、`ro.debuggable=0`/`ro.force.debuggable=0`、adb 在线（uid shell）。
- 人工完成向导操作并进入桌面（无卡 logo/无 recovery/无黑屏）；设置→开发人员选项打开不崩；`adb logcat -d -b crash` 无 Settings
  `RuntimeException`；桌面基本触摸/app 操作正常；首启过程无打断/无重复重启。
- 回 b 槽后：`boot_b` sha `d7265948…e46b41`、`misc` 头 4K `ad7facb2…`、`qbootctl -a=_b`、`uname -r` vk212、SSH 上线、`linux17` 未写。

### 失败停手阈值
- 首启 logo >180 s 无变化、屏幕黑屏/反复重启/recovery «data may be corrupt» → 停手，不 Try again/不 wipe，保留日志+照片回报。
- 首启向导崩溃/循环、无法进入桌面、桌面占位/黑屏 → 停手记录。
- 开发人员选项仍崩溃或出现新的 Settings crash → 停手，`adb logcat -d -b crash` 落盘，不继续点。
- 任何切槽命令报错/读回不符/中间中断 → 停，**不重复 `--set-active`**；按 `slot-switch.sh` 提示与历史恢复路径处理，必要时用户物理断电。
- 发现 `boot_b` sha 变化/misc 非预期/`linux17` 被破坏迹象 → 立即停并上报（不得继续写）。

### 证据落盘路径
`Android/reports/artifacts/android-zuxos-firstboot-human-20261226-<UTC>/`（或 `device/reports/artifacts/...`，与既有 Android 报告同侧）：
`logs/{precheck,slot-switch,android-props,logcat-crash,settings-check,restore}.log`、`screenshots/{boot,wizard-*,desktop,about,developer-options}.png`
（adb screencap + 人工手机照片/录屏说明）、`summary.txt`（人工向导步骤/现象/结论）；回写 `Android/reports/android-aslot-redeploy-20261225.md` §6 或新建报告。

---

## 6. [p2] phoc !838 多输出 / 外接屏热插拔人工复核（条件批次）

- task：`t-20261226-2a91df`；slug：`phoc-838-multioutput`。
- 状态：单 DSI-1 已上机（纯 0001 与 0001+0002b 干净锁屏 11 转无 Timeout，OSK 工况 3 条 Timeout/assertion 见报告 §0-6）；
  **未上机**：多输出/热插拔（R2 `g_return_if_fail(output)`、R5 per-output 解耦、R6 output 销毁）。本机单 DSI-1 无外接屏，
  本批次**条件性**：需可用 USB‑C/DP 外接显示硬件与人工插拔；无外接屏则保持「未上机」不执行。

### 目标
验证 phoc !838 `0001+0002b` 在多输出/热插拔下：A 输出布局事务超时不拖 B 输出、外接屏开关/拔插无 critical/UAF、两个输出可分别旋转且画面正常。
被测件：chroot 现成 `build-phoc-838-0001-0002b-r126/build/src/phoc`（patchelf 后 sha `bd29f397…103d`）与同树
`libwlroots-0.20.so`；部署需 `phosh/scripts/phoc-059-rebase-install.sh --install <phoc> <libwlroots>` + 新 gschema（`hide-cursor-timeout` 键）+
`glib-compile-schemas`（缺则 greetd 空转，报告 §0-2）；纯 0001 件 sha `9db96256…c80` 可选对照。

### 前置只读检查
```sh
device/scripts/device-lock.sh --status
device/scripts/device-ctl who
device/scripts/device-ctl ssh 'sha256sum /usr/bin/phoc; dpkg -V phoc; dpkg-divert --list | grep -c phoc; apt-mark showhold; ls /opt/elden-phoc-059 2>/dev/null; systemctl is-active greetd; ps -eo comm | grep -cx phoc; ps -eo comm | grep -cx phosh; setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 wlr-randr'
```
期望 stock `/usr/bin/phoc` sha `0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882`（= 12-26 r126 恢复后读数）、
`dpkg -V phoc` rc=0、无 divert/hold（仅 `iio-sensor-proxy,libssc-bin,libssc2`）、greetd active、phoc=1/phosh=1；
基线 `wlr-randr` 只见 DSI-1。确认外接屏/转接硬件实际可用（人工确认）。

### 设备锁与恢复基线
- 整轮持锁；部署/重启/恢复经 device-ctl，设备侧 POSIX sh 落 `/tmp` 执行。
- 恢复基线：stock `/usr/bin/phoc` sha `0f2b6bd8…6ec882`、无 `.dpkg-dist`/divert/无 phoc hold、`/opt/elden-phoc-059` 不存在、
  gschema 两件回测前 sha（r126 报告：`mobi.phosh.phoc.gschema.xml` `5bbd6e52…`、`gschemas.compiled` `7dbf4e55…`）、
  `/usr/local/sbin/elden-session-user` sha `015fbb3b…`、gsettings 背景三键回 emerald、`Transform=270`、greetd active、phoc=1/phosh=1、
  `/tmp`、`/root` 无残留；外接屏拔掉回单屏。

### 精确命令 / 脚本入口
**agent 能自动做的部分**：
```sh
# 证据/部署参考：phosh/phoc/reports/artifacts/phoc-838-split-device-20261226/（run.sh、probe/、device-scripts/）
# 1) 备份 stock phoc + gschema 两件（主机 + 设备 /root/）
# 2) 部署 main schema（含 hide-cursor-timeout）→ glib-compile-schemas → gsettings list-keys 确认
# 3) phosh/scripts/phoc-059-rebase-install.sh --install /tmp/r126-phoc /tmp/r126-libwlroots-0.20.so
# 4) systemctl restart greetd；等 phoc=1/phosh=1、failed=0
# 5) 采集：wlr-randr 列输出；journalctl -b _COMM=phoc critical/assertion/Timeout；dmesg hangcheck/GPU reset；截图
# 6) 恢复：gschema 两件还原 → phoc-059-rebase-install.sh --uninstall → gsettings 还原 → 删临时件 → wlr-randr 270 → 重启 greetd → 读回
```
**必须人做的部分**：
1. 物理接入 USB‑C/DP 外接屏（必要时 charger/转接）；看外接屏是否点亮/显示桌面，主屏保持显示；
   口述两屏画面是否正常（分辨率/方向/无花屏）。
2. agent 列出输出后，人工依次对两个输出做旋转（可由 agent 用 `wlr-randr --output <name> --transform ...` 驱动，人工看屏确认）；
   观察旋转是否卡顿/黑屏/两屏错位，记录外接屏品牌/接口/分辨率（供报告）。
3. 热插拔：在输出显示/旋转过程中由人物理拔掉外接屏（等待几秒）再插回，重复 ≥2 次；看屏确认主屏无冻结/无闪烁卡死、
   插回后外接屏恢复；记录每次现象。
4. 可选：外接屏在前台运行终端/全屏 app 时拔插，观察是否崩溃/退出登录；完成后人工拔掉外接屏交还 agent 恢复。

### 屏上操作步骤（速查）
插外接屏 → 看两屏 → 分别旋转两输出（人工看）→ 拔掉外接屏（主屏应无异常）→ 插回（应恢复）→ 重复 2 次 → 拔掉 → agent 恢复 stock。

### 通过判据
- `wlr-randr` 在接屏后列出 ≥2 输出（含外接屏）；两输出各自旋转对应 transform 生效且画面正确；
- 外接屏热插拔/旋转期间 journal `_COMM=phoc` 无 `critical`/`assertion`/`g_return_if_fail(output)`/UAF；`phoc=1`/`phosh=1` 稳定；
  dmesg 无 `hangcheck detected gpu lockup`/`GPU reset`；无 core；主屏无冻结；
- 恢复后全部读回校验通过（stock sha、gschema、gsettings、phoc/phosh=1、failed=0）。

### 失败停手阈值
- 接入外接屏无任何输出枚举/主屏黑屏/会话掉线 → 停，记录硬件接线/型号，不反复重启；拔掉外接屏恢复单屏。
- 任一输出旋转或拔插时 phoc 崩溃/退出登录/UAF/critical/assertion/hangcheck → 停，留 journal/dmesg/core 信息，恢复 stock。
- `g_return_if_fail(output)` 断言出现或 slot 无关异常 → 记 R2 复现证据，停手。
- 无外接屏硬件可用 → 不执行，批次结论写「未上机（缺外设）」。

### 证据落盘路径
`phosh/phoc/reports/artifacts/phoc-838-multioutput-human-20261226-<UTC>/`：
`logs/{pre,deploy,journal,dmesg,wlr-randr-plug,restore}.txt`、`screenshots/{plugged,rot-a,rot-b,unplug,replug}.png`（含人工手机拍的实物屏照片索引）、
`summary.txt`（硬件型号/接口/人工现象）；回写 `t136-mr838-split-device-20261226.md` 追加或新报告。

---

## 7. [p2] kernel audio 耳机 HPH 真实插拔听感 + TX3 模拟麦复核

- task：`t-20261226-cc8c6a`；slug：`kernel-audio-headset`。
- 状态：audioreach-topology #99 新 tplg（13268 B sha `779a4465…`）已通过 rootfs + `snd-sc8280xp` unbind/bind 上机：
  2 PCM / 129 控件 / 无 MM2；裸 ALSA 6/6 rc=0；AW88461 寄存器与 v4 PASS 一致；声学（sink vol 0.55）`acoustic_ok=1`（+15.9 dB）；
  默认 vol 0.18 不足判（+0.9 dB）；`mute_ctrl_ok=0` 已由 `mute-ctrl-ok-rootcause-20261226.md` 离线定位为脚本宽带 RMS 口径缺陷（纯音 1 kHz 实际消失）。
  **未上机**：WCD939x 耳机 HPH / RX_CODEC 路由、TX3 模拟麦直接 `arecord` 采集、`mute` 判据 §5-A/B/C 只读核对；boot initramfs 持久生效需写 boot 槽，不在本批次。

### 目标
人工物理插入 3.5 mm 耳机听 1 kHz 纯音，确认耳机通路真实出声且路由正确（非外放串音）；agent 同时完成 TX3 模拟麦直测与
mute 判据只读复核（§5-A/B/C）并恢复 stock tplg。

### 前置只读检查
```sh
device/scripts/device-lock.sh --status
device/scripts/device-ctl who
device/scripts/device-ctl ssh 'uname -r; sha256sum /lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin; ls -l /lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin; amixer -c 0 controls | wc -l; amixer -c 0 controls | grep -iE "HPH|Playback|Headset|ADC|DMIC" | head -40; cat /proc/asound/cards; systemctl --user -M xuqianhui1001@.host is-active pipewire wireplumber 2>/dev/null || true; ps -eo comm | grep -cx wireplumber; ps -eo comm | grep -cx pipewire'
```
期望 stock tplg sha `c6fffdbc…73eb42`（18236 B）、card0 `Lenovo-Y700-Gen4`、3 PCM / 130 控件、PipeWire/wireplumber active；
记录当前默认 sink 音量（基线 0.18）与 `amixer -c 0 cget numid=1/2/58`（供 mute 只读前后对比）。
耳机插入只读旁证：`dmesg | grep -i -E 'Headset Jack|wcd939x|jack'`；确认有 3.5 mm 耳机（带麦可测耳麦）。

### 设备锁与恢复基线
- 整轮持锁；设备侧脚本 POSIX sh 落 `/tmp` 执行；写前备份 tplg 到 `/root/art99-backup-20261226/` 与宿主证据目录；
- 恢复基线：`/lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin` = stock sha `c6fffdbc…73eb42`（18236 B）；
  card0 回 3 PCM / 130 控件；`aw88461` 两片绑定正常、PipeWire 全 active、`failed`=0、无残留 aplay/pw-play/pw-record；
  `/tmp/art99*`、`/tmp/elden-apv-*`、`/dev/shm/apv-*` 清空；外接耳机拔出；sink 音量回 0.18 且未静音；设备回 Linux b 槽。
- 注意：**不改 boot 镜像 initramfs**（写 boot 槽禁止）；新 tplg 仅 rootfs + card unbind/bind 生效；重启后仍回 stock 加载。

### 精确命令 / 脚本入口
**agent 能自动做的部分**：
```sh
# 证据/脚本：kernel/audio/reports/artifacts/audioreach-topology-99-device-20261226/
#   dev-probe.sh / dev-deploy.sh / dev-card-reload.sh / dev-bare-alsa.sh / dev-restore.sh（POSIX sh，put /tmp 再 sh）
# 部署新 tplg（13268 B sha 779a4465…）→ 停 uid-1001 PipeWire → echo sound > .../snd-sc8280xp/unbind → bind
# 裸 ALSA 播放 4 s 1 kHz：audio-alsa-init.sh playback（写 mixer 400）→ timeout -k 5 12 aplay -D hw:0,0 /tmp/tone1k.wav
# 读 AW88461 寄存器（aw88461-i2c.py）与 dmesg（无 component load failed/aw88461 error/underrun/fault）
# TX3 模拟麦直测（本轮补）：arecord -D hw:0,2（或 UCM 对应 capture PCM）采 3–5 s，audio-metrics.py 看 rms/band_frac；
#   （capture PCM 编号以 /proc/asound/cards 与 arecord -l 现查为准，不照抄）
# mute 判据 §5-A/B/C（离线报告给的最小只读序列）：
#   AS='setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/home/xuqianhui1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus'
#   $AS wpctl get-volume @DEFAULT_SINK@; $AS pactl get-sink-mute @DEFAULT_SINK@
#   amixer -c 0 cget numid=1; amixer -c 0 cget numid=2; amixer -c 0 cget numid=58
#   $AS wpctl set-mute @DEFAULT_SINK@ 1 → 再读 numid=1/2/58 逐值不变；恢复 unmute
#   （§5-B/§5-C 完整命令见 kernel/audio/reports/mute-ctrl-ok-rootcause-20261226.md §5）
# 恢复 stock：dev-restore.sh → sha 读回 c6fffdbc…；可选 sync; reboot 回 stock 加载；清理临时件
```
**必须人做的部分**：
1. 在设备旁把 3.5 mm 耳机**物理插入**（再拔出、再插入各一次）；告诉 agent 插入时刻以便读 jack/dmesg。
2. 听感判定（最核心人工判据）：
   - 由 agent 播放 1 kHz 纯音（sink 音量可设 0.55，设备扬声器与耳机都能听到），人工确认**声音是否从耳机出来**、
     是否同时从外放串出（若耳机无声/只有外放出声 = HPH 路由未通）；左右声道是否都有声；
   - 拔出耳机后确认声音回到外放（或在停止播放后拔）；有无爆音/杂音/断续（与 AW88461 正常底噪区分）。
3. 戴耳机麦克风（若为耳麦）：对麦克风说话/敲击，配合 agent 的 capture 读数确认耳机麦（AMIC2/jack mic）是否采集到；
   若耳机无麦则只测听感并记录。
4. 视觉/触摸辅助：在桌面用音量调节/播放器或直接由 agent 播放均可；若耳机插入时屏幕出现耳机图标/通知，记录。
5. 结束后拔出耳机交还 agent 恢复。

### 屏上操作步骤（速查）
插耳机 → 口头确认已插 → agent 放 1 kHz → 听耳机/外放并回报 → 拔耳机 → 插回 → agent 录耳机麦 → 拔耳机 → agent 恢复 stock 与清理。

### 通过判据
- 插入耳机后 jack 被内核识别（dmesg `Lenovo-Y700-Gen4 Headset Jack` 或 WCD939x HPH 控件/状态可读），无 `aw88461`/`underrun`/`amplifier fault`/`component load failed` 报错；
- 人工确认 1 kHz 从耳机出声且外放不串音（左右有声；音量合理）；拔出后路由恢复；
- TX3 模拟麦直测 `arecord` 有非静音录音读数（rms/带宽落盘）；耳机麦（若存在）采集正常或记录无麦；
- mute 只读复核：`wpctl set-mute` 前后 `numid=1/2/58` 逐值不变（或记录实际差异），恢复 unmute；
- 恢复后 tplg sha `c6fffdbc…73eb42`、3 PCM/130 控件、PipeWire active、`failed=0`、无残留件/进程。

### 失败停手阈值
- 耳机无声或仅外放出声（HPH 路由未通）→ 停，记录插入状态/mixer 控件/dmesg，不反复改 UCM/mixer 试；
- 出现爆音/持续杂音/功放 fault/dmesg error/codec 报错/card 消失 → 立即停，恢复 stock tplg 并 reboot，留 dmesg；
- `unbind/bind` 失败或声卡不再出现/无法恢复 → 停，重启回 stock（`systemctl reboot`）并核对 `c6fffdbc…`；
- 人工听感无法判定（环境太吵/音量不足）→ 记录「未证实」，不写 PASS；可改 vol 0.55 重试一次，仍不行则停；
- 发现设备当前 tplg sha 非 `c6fffdbc…` 且非新件 `779a4465…` → 先停对账，不部署。

### 证据落盘路径
`kernel/audio/reports/artifacts/audioreach-headset-human-20261226-<UTC>/`：
`logs/{precheck,deploy,card-reload,bare-alsa,tx3-arecord,aw88461-regs,dmesg,mute-readonly,restore,final}.txt`、
`metrics/`（tx3/耳机麦 metrics）、`summary.txt`（人工听感结论：耳机是否有声/外放串音/杂音/耳机麦）；
回写 `audioreach-topology-99-device-20261226.md` 或新建报告。

---

## 8. 2026-12-25/26 报告人工门筛查（未单列 / 已自动 / 需另立项）

| 项 | 来源（2026-12-25/26） | 分类与理由 |
|---|---|---|
| phoc !838 OSK `stevia` 3 s configure 超时（mapped osk 未 ack 61） | `t136-mr838-split-device-20261226.md` §0-5/§7 | 需开 debug 域采集 configure/ack 序列，属自动上机/代码定位；非必须人工在场。未并入 §6。 |
| phoc !838 `0004 freeze` 叠 0002b 在 OSK 工况是否冻 3 s | `t136-mr838-split-device-20261226.md` §7 | 自动可测（`freeze_ms`），不属人工门。 |
| pms !418 Reset 行键盘激活（Enter/Space）、cc panel 交叉切换 | `pms-418-rework-device-20261226.md` §5/§7.5 | 可由 `device-ctl key` 自动注入；非人工门。 |
| GTK !10837 / issue #8610 弹窗抖动真机运行时 | `gtk-10837-runtime-verification-plan-20261226.md` §4/§5 | 真机运行时未上机，但缺 arm64 4.18.6 bundle 构造（host x86_64 已能自动量 `changes`）；可视观感与自动计数都需先备件，未形成可执行批次，建议另立项备件后再定。 |
| hexagonrpc #31 / issue #33 aarch64 静态桩与真机 OOB 复现 | `hexagonrpc-issue33-oob-analysis-20261226.md`、`hexagonrpc-pr31-rework-device-20261226.md` | 设备侧 aarch64 静态桩重跑是自动上机；DSP 端到端真机注入无法从 AP 侧完成（未证实），不属本 runbook 人工批次。 |
| kernel dts `elden-dts-boot-draft-20261216` 投递（12-29 需 approve） | `elden-dts-boot-draft-timeliness-20261225.md` | 外发审批门，不是设备在场合规门；按 send-gate 流程在投递日处理。 |
| Android `vendor_a` 3 个 debug 块回写彻底纯净基线 | `android-aslot-redeploy-20261225.md` §6.1、`android-native-consolidated-20261225.md` §8 | 写 super 需单独批准（写后 adb 可能停/需屏幕操作）；不在 §5 首启批次内，若用户要做需单列写盘+看屏批次。 |
| audio `mute_ctrl_ok` 脚本口径修复（band_frac/band_dbfs） | `mute-ctrl-ok-rootcause-20261226.md` §6 | 主机侧脚本修改 + 单测/上机复跑（自动）；§7 已并入 §7 的只读复核项。 |

---

## 9. 本次任务零越界声明

- 新增：仅本报告 `device/reports/human-device-batches-20261226.md`。
- taskboard：新建 7 个 `draft` 任务（`--key human-batch:20261226:<slug>`，见总表）；另误建 1 个未 draft 同题任务已立即 `cancel`（`t-20261226-7764d7`，未执行）。
- **未碰设备**（无 ssh/device-ctl/fastboot/adb/EDL）、**未改任何既有报告或脚本**、**未 git add/commit/push**、**未外发**。
