# pms !418 — tyrylu a11y 未上机项复验 v3（2026-12-23）

> 对象：`~/src/pms-133-adaptive` 分支 `pms-26-mr`，HEAD `5915b10682a9b61b92b674c6c3fac5a18373bf96`。
> 目标判据（编号承 `pms-mr418-tyrylu-a11y-20261221.md` §5；该编号在旧报告 §7 表内为 ⑦）：② 标题完整可见、④ back 无 Gtk-CRITICAL、⑤ Reset 行（`AdwButtonRow` 点击实际触发 action）、⑧ 侧栏 / `last-panel`。
> 本轮仅用户态部署与运行：未碰 boot / GPT / 分区，未跑 fastboot / EDL，QEMU 不适用（无启动链变更）。
> 证据目录：`device/out/pms-26/mr418-v3/`（`SHA256SUMS` 36 项，含二进制/截图/日志/AT-SPI dump）。

## 0 数字结论

- **5/5 闭环保绿**：② PASS、④ PASS、⑤ PASS（含 `AdwButtonRow` 点击触发 action 写回）、⑧ PASS；⑥ `dpkg -V` 部署态/恢复后均 rc=0。
- 设备现态：`device/scripts/device-ctl who` = 在线（Linux），host=elden，kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；adb 侧仅 MDX5T20730009849（P40pro，他人机，未做任何写操作）。
- 产物与源码一致（承 v2 `READINGS.md` §1）：chroot 构建副本 vs 本地 HEAD `diff -r --brief` rc=0；二进制 `2c4258ffc05657e5825fa71127806a0e3d530c28d37bd66cb6e6b92120bb6d98`（2 225 936 B），与 v2 产物同 sha。
- 关键读数：标题像素扫描 `window_top=102`、两行墨迹 `(137–182)` / `(193–230)`、距窗顶 `35/91 px`、字高 `46/38 px`（旧裁切基线 `gap=0`）；`Gtk-CRITICAL=0` / `CRITICAL=0` / `assertion=0`；Reset 点击后 `force-adaptive=@as []`；日志有 `Resetting 'force-adaptive' to its default`（17:53:36.395）。
- 设备已恢复：原件 sha `765a0acfe356be9d66ed6e93ae25fc46b2191ebe151bcab70c26ca499d2a7a77`（789 608 B），无 `.dpkg-dist` / divert / hold（pms），`force-adaptive=@as []`、`last-panel='applications'`，pms 进程 0，`device-lock.sh --status` = free。

## 1 进机前状态 / 备份 / 回滚路径

- 进机前（`prestate.log`）：
  - `/usr/bin/phosh-mobile-settings` = 发行版原件 sha `765a0acf…`（789 608 B），无 `.dpkg-dist`、无 divert、无 pms hold。
  - `dpkg -V phosh phoc phosh-osk-stevia` rc=0；`dpkg -V phosh-mobile-settings` rc=0；`phosh-mobile-settings` 进程 0、`phosh` 1、`phoc` 1。
  - `mobi.phosh.shell force-adaptive = @as []`；`mobi.phosh.MobileSettings last-panel = 'applications'`（**注意**：`last-panel` schema 是 `mobi.phosh.MobileSettings`，不是 `mobi.phosh.shell`）。
  - 显示：DPMS `On`、`bl_power=0`、屏已亮；`wlr-randr` DSI-1 1904x3040 / Transform 270 / **Scale 3.199219**（逻辑 950×595；与 v2 报告时的 scale 3.0 有环境漂移）。
- 备份：`device-ctl get /usr/bin/phosh-mobile-settings device/out/pms-26/mr418-v3/orig-phosh-mobile-settings.bin`（sha `765a0acf…`）；部署时再由 `mr418-install.sh` 生成设备侧 `/usr/bin/phosh-mobile-settings.dpkg-dist`。
- 部署入口（既有脚本，不手写覆盖）：`device/out/pms-26/mr418-v2/mr418-install.sh` 拷入 `/tmp` 执行 `sh /tmp/mr418-install.sh 2c4258ff…`（`deploy.log`）：`dpkg-divert --divert .dpkg-dist --rename` → `install` → `apt-mark hold phosh-mobile-settings`；读回 `/usr/bin` = `2c4258ff…`、`.dpkg-dist` = `765a0acf…`。
- 回滚路径（已执行，`restore.log`）：`apt-mark unhold phosh-mobile-settings` → `rm /usr/bin/phosh-mobile-settings` → `dpkg-divert --rename --remove /usr/bin/phosh-mobile-settings`；读回原件 sha `765a0acf…`、无 `.dpkg-dist` / divert、`dpkg -V` 全 rc=0。

## 2 环境注记（本轮实测，影响读数口径）

- 进机时用户 `sm.puri.phoc auto-maximize = false`，pms 窗口以 800×540 居中未最大化显示，标题布局与 v2 报告不可直接对比；**复验中临时设为 `true`** 后重启 pms，窗口最大化（950 宽，与 v2 同逻辑宽度）做标题裁切对照，结束已恢复为 `false`。
- pms 启动环境沿用项目脚本口径：`setpriv --reuid=1001 --regid=1001 --init-groups env -i HOME=/home/xuqianhui1001 LANG=C.UTF-8 XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus G_MESSAGES_DEBUG=all /usr/bin/phosh-mobile-settings applications`（`relaunch.log`，pid 220167）。
- `gsettings` 读取必须带 `HOME=/home/xuqianhui1001` 与用户会话 env（v2 已记）；`last-panel` 在 `mobi.phosh.MobileSettings` schema。

## 3 判据读数

| 判据 | 结果 | 设备读数 / 证据 |
|---|---|---|
| ② per-app 页面 + 标题完整可见 | **PASS** | 点击 Applications 首行（逻辑坐标 584,185）→ `shot-03-apppage.png`：侧栏仍在、Applications 不高亮、顶栏返回 `<`；DEBUG 日志 `Opening per application page for 'nm-connection-editor.desktop'`（`pms-v3.log:684`）；AT-SPI 标签精确为 `Advanced Network Configuration` + `Manage and change your network connection settings`（`atspi-apppage-v3.txt:1627-1628`），全树 `.desktop` 命中 **0**；像素扫描（`title-scan.txt`）：`window_top=102`、墨迹 `(137,182)`/`(193,230)`、距顶 `35/91 px`、字高 `46/38 px`；旧裁切基线 `mr418/shot-02-apppage.png` 为 `gap_from_top=0`。 |
| ④ back 返回 + 无 Gtk-CRITICAL | **PASS** | 点击返回（逻辑 259,55）→ `shot-04-back.png` 回 Applications；子页可见期间 `last-panel='applications'`；`pms-v3.log`（696 行）`Gtk-CRITICAL=0`、`CRITICAL=0`、`assertion=0`；全轮仅 1 次进出子页与 1 次 Reset，无异常。 |
| ⑤ Reset 行（`AdwButtonRow`）点击触发 action | **PASS** | 预置 `force-adaptive=['nm-connection-editor.desktop']`，滚到底 `shot-08-resetrow.png` 见 Adaptive 分组 + 全宽 `Reset to default` 按钮行；AT-SPI `23\|phosh-mobile-settings\|button\|Reset to default\|-\|0,0,554,44`（`atspi-reset-v3.txt:1671`）；点击逻辑 (591,527) → 读回 `force-adaptive=@as []`，日志 `Resetting 'force-adaptive' to its default`（`pms-v3.log:694`），`shot-09-after-reset.png` 行消失；复位后 AT-SPI 中 `button\|Reset to default` 节点数 **0**（仅分组说明 label 含该词）。应用行同为 button role：`atspi-apps-v3.txt:1681-1687`（如 `button\|Advanced Network Configuration`、`button\|Android apps`、`button\|Anthy Dictionary editor`）。 |
| ⑧ 侧栏 / last-panel | **PASS** | 子页期间 `last-panel='applications'`；点侧栏 Top Bar → `last-panel='topbar'`（`shot-05-topbar.png`）；点侧栏 Applications → `last-panel='applications'`（`shot-06-applications-again.png`）；进程存活（pid 220167）；动态子页不进侧栏：AT-SPI `tab panel` 21 项中动态标题命中 **0**。 |
| ⑥ 部署态/恢复后 `dpkg -V` | **PASS** | `dpkg -V phosh phoc phosh-osk-stevia` 与 `dpkg -V phosh-mobile-settings` 均无输出 rc=0（`restore.log`）。 |

## 4 日志基线（`pms-v3.log`）

- 无 `Gtk-CRITICAL`、`CRITICAL`、`assertion`；仅既有环境告警：`ms-plugin-list-box-WARNING` ×3（缺 `/usr/lib/phosh/plugins`）、`ms-osk-panel-WARNING`（缺 completers 目录）、`No info for 'lenovo,elden' (gmobile)`、`AdwNavigationPage … is missing a title`（既有 content 页）。
- 本轮额外 1 条环境消息：`** Message: Could not find application for app-id 'com.appshub.bettbox'`（设备上另有 Bettbox 窗口在跑，与 pms 逻辑无关；非 CRITICAL/WARNING）。

## 5 未证实项 / 备注

- Reset 行的键盘激活（Enter/Space）未单测；点击激活已实测写回（`force-adaptive` 变更 + DEBUG `Resetting`）。
- 动态 per-app 页的 `Treat as adaptive` 开关节点未从 AT-SPI 树取到（GTK4 动态页未暴露祖先链，同 v2）；应用行与 Reset 行 `button` role 已实测。
- Welcome 切页后的 `last-panel` 精确值未取（Top Bar / Applications / 子页三项均已读）。
- 环境漂移已如实记录：当前 `wlr-randr` scale = 3.199219（逻辑 950×595），非 v2 时的 3.0；用户 `sm.puri.phoc auto-maximize` 测试前为 false（已恢复 false）。本文像素读数均在当前 scale + 临时最大化口径下取得。

## 6 证据文件指针（`device/out/pms-26/mr418-v3/`）

- 日志：`prestate.log`、`deploy.log`、`launch.log`、`relaunch.log`、`apppage-step.log`、`reset-step.log`、`restore.log`、`pms-v3.log`、`title-scan.txt`。
- 截图：`shot-02-apps-max.png`、`shot-03-apppage.png`、`shot-04-back.png`、`shot-05-topbar.png`、`shot-06-applications-again.png`、`shot-08-resetrow.png`、`shot-09-after-reset.png`（另有过程帧 `shot-01*`、`shot-07*`、`shot-esc.png`、`shot-super.png`）。
- AT-SPI：`atspi-apps-v3.txt`、`atspi-apppage-v3.txt`、`atspi-reset-v3.txt`、`atspi-after-reset-grep.txt`。
- 二进制/工具：`phosh-mobile-settings`（`2c4258ff…`）、`orig-phosh-mobile-settings.bin`（`765a0acf…`）、`mr418-install.sh`、`uiclickabs`、`uiwheel`；`SHA256SUMS`。
