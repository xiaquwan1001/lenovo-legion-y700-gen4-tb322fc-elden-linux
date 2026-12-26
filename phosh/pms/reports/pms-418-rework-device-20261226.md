# pms !418 rework（8dd31f60）设备验证 — 2026-12-26

> **更新（2026-12-26 12:3x）**：新发现的 Reset toast CRITICAL 已修复（`src/ui/ms-applications-panel.ui` 顶层改
> `<property name="content">`，新提交 `4e27a1b2eccd763f2748768c06dd80d1360ee6e8`），并完成第二轮上机复测：
> 功能面 6/6 PASS、`CRITICAL=0/assertion=0`、toast 可见、stock 已恢复（见 §7；证据
> `phosh/pms/reports/artifacts/pms-418-rework-retest-20261226/`）。下文 §0–§6 是 8dd31f60 轮记录，保留备查。

对象：`pms-418-rework` 单提交 `8dd31f602b03314cd5bf76c229be5e2bd943ab9f`（parent `b8f6fe5`，Option A 文案）构建产物
`phosh/pms/reports/artifacts/pms-418-rework-device-20261226/phosh-mobile-settings`
（sha256 `3f647d0f…a779df3`，2 235 864 B；字符串含 “Applications marked as adaptive … Reset to default removes …”）。
判据编号沿用 `pms-mr418-a11y-device-reverify-20261223.md` §3：② 标题完整可见、④ back 无 Gtk-CRITICAL、⑤ Reset 行真实触发 action、
⑧ 侧栏 / `last-panel`、⑥ 部署/恢复后 `dpkg -V`；另补 Applications panel 与 adaptive 开关写回。
本轮只做设备侧用户态验证与恢复；**未碰 boot/GPT/分区/fastboot/EDL，未改待发命令/草稿，未外发**。
证据目录：`phosh/pms/reports/artifacts/pms-418-rework-device-20261226/`。

## 0 数字结论（先）

- **功能面 6/6 PASS**：Applications panel 列表；per-app 页 + 标题两行墨迹；Treat as adaptive 开关写/撤/再写
  （`force-adaptive`：`@as []` → `['nm-connection-editor.desktop']` → `@as []` → `['nm-connection-editor.desktop']`）；
  返回按钮 + 侧栏 Top Bar ↔ Applications；Reset to default 触发 `g_settings_reset` 且 `force-adaptive=@as []`；
  pms 进程全程存活（`pms=1`）。
- **日志判据 1 FAIL（新发现，rework 分支回归）**：点击 Reset 后出现 **1 条 `ms-panel-CRITICAL` 断言**：
  `ms_panel_add_toast: assertion 'ADW_IS_TOAST_OVERLAY (priv->toast_overlay)' failed`（12:11:51.247）。
  `Gtk-CRITICAL=0`，但 `CRITICAL=1` / `assertion=1`，不满足 20261223 报告的“Gtk-CRITICAL=0 / CRITICAL=0 / assertion=0”。
  后果：Reset toast（“Adaptive marks reset to default”）不显示；reset 本身已写回成功。
- **根因（代码定位，未改草稿）**：`src/ui/ms-applications-panel.ui` 用 `<child>` 直接挂到 `MsPanel`（AdwBin），
  未走其他面板统一使用的 `<property name="content">`，因此 `ms_panel_set_content()` 从未创建 `priv->toast_overlay`；
  rebase 到 main 后 `ms_panel_add_toast()` 的 `if (priv->toast_overlay == NULL) return;` 已被 main 提交 `c9d8a48`
  改为 `g_return_if_fail (ADW_IS_TOAST_OVERLAY (priv->toast_overlay));` ⇒ 触发 CRITICAL
  （旧 head `5915b106` 的 v3 实测 CRITICAL=0 正是旧 NULL 守卫在工作）。
  建议修复（本轮按任务边界**未改**）：把该 .ui 顶层改成 `<property name="content">`（同 `ms-overview-panel.ui`）。
- **恢复/部署 5/5 PASS**：stock 恢复 sha `765a0acf…a77`（789 608 B）、无 `.dpkg-dist`/divert/无 pms hold、
  `dpkg -V phosh-mobile-settings` rc=0、`force-adaptive=@as []`、`last-panel='osk'`、`auto-maximize=false`、
  `pms=0 phosh=1 phoc=1`、/tmp 无残留、`device-lock.sh --status` = free。
- 设备现态：`device-ctl who` = 在线（Linux），内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，active=_b；
  `wlr-randr` DSI-1 1904x3040 / Transform 270 / Scale 3.199219（逻辑 950×595）。

## 1 接手现场与处理路径

- 上一 attempt（503 中断）现场：post-reboot precheck（`resume-precheck.log`，12:05）：
  `/usr/bin/phosh-mobile-settings` = rework sha `3f647d0f…`（2 235 864 B），`.dpkg-dist` = 原件 `765a0acf…`（789 608 B），
  divert + `apt-mark hold phosh-mobile-settings` 仍在；`pms=0`；`force-adaptive=['nm-connection-editor.desktop']`（上次未复位），
  `last-panel='applications'`，`auto-maximize=false`；`/tmp` 已被期间 hexagonrpc 设备任务的重启清空（无上次 pms 日志/工具残留）。
- 决定：**直接沿用已部署 rework 二进制继续验证**（sha 与 artifact 编译件一致、原件备份与 divert/hold 完整），
  重设干净 gsettings（`force-adaptive` reset、`last-panel=applications`、`auto-maximize=true`）后重启 pms 重新采集证据；
  采集结束后按 `resume-restore.sh` 恢复 stock 并回读。
- 环境注记：hexagonrpc 任务重启后设备停在锁屏（截图 `r2-01-apps.png` 为时钟/“向上滑动解锁”；此时 `device-ctl lock-state`
  报 `state=no` / `already unlocked` 是已知 greeter 假阴性）。用 `device-ctl swipe 475 560 475 120 300` 上滑解锁后
  pms 窗口正常出现（`r2-01c-unlocked.png`）。
- 设备锁：全部设备操作包在 `device/scripts/device-lock.sh -w 7200` 内；`taskboard claim t-20261226-efa116`
  等 `device:1` 资源释放后成功（attempt 2，TTL 4h）。

## 2 判据读数（本轮重测）

| 判据 | 结果 | 设备读数 / 证据 |
|---|---|---|
| Applications panel 列表 | **PASS** | 启动后 `r2-01c-unlocked.png`：Applications 面板、侧栏高亮 Applications；AT-SPI `r2-atspi-apps.txt`（748 行）：`tab panel\|Applications` 1 个、`button\|Advanced Network Configuration` 1 个、21 个 `tab panel`；默认 `force-adaptive=@as []` 时 `button\|Reset to default` 节点 **0** 个。 |
| ② per-app 页 + 标题完整可见 | **PASS** | 点首行（逻辑 584,185）→ `r2-02-apppage.png`；日志 `Opening per application page for 'nm-connection-editor.desktop'`（`r2-pms.log:686`）；AT-SPI 精确标签 `Advanced Network Configuration` + `Manage and change your network connection settings`（`r2-atspi-apppage.txt:30-31`），全树 `.desktop` 命中 **0**、动态页不进侧栏（`tab panel` 21 个不变）；像素扫描（`r2-title-scan.txt`）：`window_top=102`、两行墨迹 `(137–182)`/`(193–230)`、距窗顶 `35/91 px`、字高 `46/38 px`（与 20261223 基线同读数）。 |
| Treat as adaptive 开关写回 | **PASS** | 点击 per-app 页开关（逻辑 834,211）：`force-adaptive=['nm-connection-editor.desktop']` → 再点 `@as []` → 再点 `['nm-connection-editor.desktop']`；日志 `Marking`（12:08:38.367 / 12:08:45.355）与 `Unmarking`（12:08:41.871）成对；截图 `r2-04-switch-on.png` / `r2-05-switch-off.png` / `r2-06-switch-on2.png`（`resume-steps1.log`）。 |
| ④ back 返回 | **PASS**（Reset 前日志无 CRITICAL） | 点返回（逻辑 259,55）→ `r2-03-back.png` 回 Applications；`last-panel='applications'`；`pms=1`（`resume-steps1.log`）。本判据看整个日志：Reset 之前 `CRITICAL=0`，全局 `CRITICAL=1` 归因见下。 |
| ⑧ 侧栏 / last-panel | **PASS** | 点侧栏 Top Bar（逻辑 117,145）→ `last-panel='topbar'`（日志 `Activating 'topbar'`），`r2-06-topbar.png`；点侧栏 Applications（逻辑 117,235）→ `last-panel='applications'`（`Activating 'applications'`），`r2-07-apps-again.png`；`pms=1`（`resume-steps2.log`）。动态 per-app 页未污染侧栏（21 个 tab panel 不含应用名）。 |
| ⑤ Reset 行真实触发 action | **PASS（功能）/ FAIL（toast CRITICAL）** | 预置 `force-adaptive=['nm-connection-editor.desktop']`；滚到**真底部**（`r2-08b-resetrow.png` 见自适应分组 + 全宽 `Reset to default`）后点逻辑 (589,525)：`force-adaptive=@as []`、日志 `Resetting 'force-adaptive' to its default`（`r2-pms.log:707`）+ dconf `change_notify`、AT-SPI `button\|Reset to default` 节点 1→0、`r2-09-after-reset.png` 行消失（`resume-reset-click.log`）。**同秒 12:11:51.247 出现 1 条 `ms-panel-CRITICAL` 断言**（`r2-pms.log:711`），见 §0/§3。 |
| 日志基线 | **FAIL（1 条新 CRITICAL）** | `r2-pms.log` 共 711 行：`Gtk-CRITICAL=0`、`CRITICAL=1`、`assertion=1`、`WARNING=7`（3× `ms-plugin-list-box`、2× `ms-osk-panel`、1× gmobile、1× Adwaita missing title，均既有环境告警）。 |
| ⑥ 部署/恢复 `dpkg -V` | **PASS** | 部署态：`dpkg -V phosh-mobile-settings` rc=0、`dpkg -V phosh phoc phosh-osk-stevia` rc=0（仅既有 `??5?????? /usr/bin/phosh-osk-stevia`，prestate 同）。恢复后同（`resume-restore.log`、`resume-final-verify.log`）。 |

### Reset 点击方法修正（解释上一 attempt 卡点）

- AT-SPI 的 extents 在本机全部是 `x,y=0,0`（如 `button\|Reset to default\|-|0,0,554,44`，PITFALLS #861 同源），
  用它算点击中心会落到 y≈0（顶栏），永远点不到 Reset。
- 本轮改用**截图定位的逻辑坐标**：Reset 行中心 = 逻辑 (589,525) → `uiclickabs` 归一化 (40632,57825)（逻辑屏 950×595）。
- 首次用 `uiwheel … -30` 只滚到列表中段，此时 (589,525) 落到 “Portfolio” 应用行（打开 Portfolio per-app 页，`r2-pms.log:705`）；
  返回后 `uiwheel … -200` 滚到真底部（截图确认 Adaptive 分组 + Reset 行），再点 (589,525) 才命中 Reset。
  ⇒ 上一 attempt 的 “Reset 未生效” 是**未到列表底部/按 extents 点错坐标**，非 action 未注册；本次已用底部截图 + 写回 + 日志三方闭环证实。

## 3 CRITICAL 证据与代码原因（rework 分支新发现）

- 证据：`r2-pms.log:705-711`（Portfolio 误入 → 返回 → Reset）：
  ```
  707: ... ms-applications-panel-DEBUG: 12:11:51.245: Resetting 'force-adaptive' to its default
  708: ... dconf-DEBUG: 12:11:51.245: change_notify: /mobi/phosh/shell/force-adaptive
  711: ... ms-panel-CRITICAL **: 12:11:51.247: ms_panel_add_toast: assertion 'ADW_IS_TOAST_OVERLAY (priv->toast_overlay)' failed
  ```
- 代码链路（本地 `/tmp/pms-418-rework`，HEAD `8dd31f6`）：
  - `src/ms-panel.c:347-355`：`ms_panel_add_toast()` 只做 `g_return_if_fail (MS_IS_PANEL (self)); g_return_if_fail (ADW_IS_TOAST_OVERLAY (priv->toast_overlay));`；
  - `src/ms-panel.c:308-327`：`toast_overlay` 只在 `ms_panel_set_content()`（`content` property setter）里懒创建；
  - `src/ui/ms-applications-panel.ui:4-5`：`<template class="MsApplicationsPanel" parent="MsPanel"><child>` 直接设 AdwBin child，
    绕过 `content` property ⇒ `priv->toast_overlay == NULL`（对比 `src/ui/ms-overview-panel.ui:4-5` 用 `<property name="content">`）；
  - `src/ms-applications-panel.c:84-93`：Reset handler 在 `g_settings_reset()` 之后调用 `ms_panel_add_toast(...)`，断言失败即返回，
    故 reset 已生效、toast 不显示。
- 对比旧 head：v3 的 `device/out/pms-26/mr418-v3/pms-v3.log` 同点只有 Resetting 行、`CRITICAL=0`；旧 `86aabfc8` 版本
  `ms_panel_add_toast()` 在 `toast_overlay == NULL` 时静默 return，main 之后改为 `g_return_if_fail` ⇒ 本 rework（8dd31f60）
  才暴露。**这是 rebase 后设备侧新暴露的真实缺陷，修复需改 UI 模板（本轮未改）。**

## 4 恢复 stock 验证（读回）

| 项 | 恢复后读数 | 证据 |
|---|---|---|
| 二进制 sha / 大小 | `765a0acfe356be9d66ed6e93ae25fc46b2191ebe151bcab70c26ca499d2a7a77` / 789 608 B（原件） | `resume-restore.log`、`resume-final-verify.log` |
| `.dpkg-dist` / divert / hold | 无 `.dpkg-dist`；`dpkg-divert --list /usr/bin/phosh-mobile-settings` 空（rc=0）；hold 仅 `iio-sensor-proxy` `libssc-bin` `libssc2` | 同上 |
| `dpkg -V` | pms rc=0；phosh/phoc/phosh-osk-stevia rc=0（仅既有 osk-stevia 差异） | 同上 |
| gsettings | `force-adaptive=@as []`；`last-panel='osk'`（恢复进机前原值）；`auto-maximize=false` | 同上 |
| 进程 | `phosh=1 phoc=1 pms=0`；设备在线 Linux，active=_b | `resume-final-verify.log`、`device-ctl who` |
| /tmp | 本轮脚本/工具/截图/日志全清（`tmp_residue=none`） | 同上 |
| 设备锁 | `device/scripts/device-lock.sh --status` = free | 最终检查 |

部署态备份链：`orig-phosh-mobile-settings.bin`（sha `765a0acf…`）；部署曾用 `dpkg-divert --divert .dpkg-dist --rename`
+ `install` + `apt-mark hold`（`deploy.log`），恢复用 `apt-mark unhold` → `rm` → `dpkg-divert --rename --remove`。

## 5 未证实项 / 边界

- **toast 未显示**：受上述 `ms-panel-CRITICAL` 影响，“Adaptive marks reset to default” 无法观测；修复（改 `<property name="content">`）后需重测 toast 可见性与日志归零。
- **未在本轮重新构建**：本轮直接验证上一阶段产物 `3f647d0f…`（与部署态 sha 一致、含 Option A 文案）；未重跑 chroot 构建/单测（构建读数见 `pms-418-rework-20261226.md`）。
- **未单测**：Reset 行键盘激活（Enter/Space）；cc panel（Wi-Fi/声音）↔ per-app 页交叉切换（本轮覆盖 Applications ↔ back、Top Bar ↔ Applications，未测 Wi-Fi/声音 页进出 per-app）。
- **a11y 限制**：per-app 动态页的 `Treat as adaptive` 开关未出现在 AT-SPI dump（`r2-atspi-apppage.txt` 143 行中无该标签/开关节点，只有侧栏与 header 标签；与 20261223 v2/v3 一致），开关写回靠 gsettings + DEBUG 日志 + 截图佐证；AT-SPI extents 仍是 `x,y=0,0`（仅 w/h 可用）。
- 环境漂移（已如实记录）：scale 3.199219（逻辑 950×595）；期间 hexagonrpc 设备任务重启过设备；`dpkg -V` 的 `??5?????? /usr/bin/phosh-osk-stevia` 为既有差异（prestate 同）。
- 未外发、未改 MR/issue、未改待发命令/草稿；仓内新增仅本报告与本 artifacts 目录。

## 6 证据文件指针（`phosh/pms/reports/artifacts/pms-418-rework-device-20261226/`）

- 前段（503 中断遗留，只读参考）：`prestate.log`、`deploy.log`、`launch.log`、`shot-01..09`、`atspi-*`、`reset-step.log`、`switch-step.log`、`back-sidebar-step.log`。
- 本轮（resume）：
  - 日志/读数：`resume-precheck.log`、`resume-launch.log`、`resume-steps1.log`、`resume-steps2.log`、`resume-steps2b.log`、`resume-reset-click.log`、`resume-restore.log`、`resume-final-verify.log`、`r2-pms.log`、`r2-title-scan.txt`。
  - 脚本：`resume-precheck.sh`、`resume-launch.sh`、`resume-steps1.sh`、`resume-steps2.sh`、`resume-steps2b.sh`、`resume-reset-click.sh`、`resume-restore.sh`。
  - 截图：`r2-01-apps.png`（锁屏）、`r2-01b-unlocked.png`、`r2-01c-unlocked.png`（Applications）、`r2-02-apppage.png`、`r2-03-back.png`、`r2-04/05/06-switch-*.png`、`r2-06-topbar.png`、`r2-07-apps-again.png`、`r2-08-resetrow.png`（中段误点 Portfolio）、`r2-08b-resetrow.png`（真底部）、`r2-09-after-reset.png`。
  - AT-SPI：`r2-atspi-apps.txt`、`r2-atspi-apppage.txt`、`r2-atspi-reset.txt`、`r2-atspi-resetb.txt`、`r2-atspi-after-reset.txt`。
  - 二进制/工具：`phosh-mobile-settings`（rework `3f647d0f…`）、`orig-phosh-mobile-settings.bin`（`765a0acf…`）、`uiclickabs`、`uiwheel`。

## 7 复测：修复 toast CRITICAL 后（`4e27a1b2`，12:26–12:29）

对象：单提交 `4e27a1b2eccd763f2748768c06dd80d1360ee6e8`（仅 `src/ui/ms-applications-panel.ui` 顶层 `<child>` →
`<property name="content">`）的 chroot 构建产物 `phosh-mobile-settings-new`（sha256
`f3a5f05873480348c2d0774831be5b0c6de5bafb1b25e976de82d7b66bc35ef8`，2 235 864 B）。
证据目录：`phosh/pms/reports/artifacts/pms-418-rework-retest-20261226/`。

### 7.1 数字结论

- **功能面 6/6 PASS**：Applications panel 列表；per-app 页 + 标题两行；Treat as adaptive 开关写/撤/再写；back；
  侧栏 Top Bar ↔ Applications；Reset 触发 `g_settings_reset` 且 `force-adaptive=@as []`。
- **toast PASS**：`r3-09-toast.png` 可见 “Adaptive marks reset to default”（修复前此 toast 不显示）。
- **日志基线 PASS**：`pms3.log` 707 行，`Gtk-CRITICAL=0 / CRITICAL=0 / assertion=0 / WARNING=7`（均既有环境告警）。
- **恢复 stock 5/5 PASS**：sha `765a0acf…`（789 608 B）、无 `.dpkg-dist`/divert/无 pms hold、`dpkg -V phosh-mobile-settings` rc=0、
  `force-adaptive=@as []`、`last-panel='osk'`、`auto-maximize=false`、`phosh=1 phoc=1 pms=0`、设备 `/tmp` 无残留、锁 free。

### 7.2 判据读数（第二轮）

| 判据 | 结果 | 设备读数 / 证据 |
|---|---|---|
| Applications panel 列表 | **PASS** | `r3-01-apps.png`：Applications 面板 + 侧栏高亮；`r3-atspi-apps.txt`：`tab panel\|Applications`=1、21 个 `tab panel`、`button\|Advanced Network Configuration`=1、`button\|Reset to default`=0（默认空表）。 |
| ② per-app 页 + 标题 | **PASS** | 点首行 → `r3-02-apppage.png`（标题=应用名 + 副标题 comment，两行完整）；日志 `Opening per application page for 'nm-connection-editor.desktop'`（`pms3.log:686`）；`r3-atspi-apppage.txt:30-31` 精确标签，全树 `.desktop` 命中 0、`tab panel` 21 不变。 |
| Treat as adaptive 开关 | **PASS** | 点击后 `force-adaptive`：`@as []` → `['nm-connection-editor.desktop']`（`Marking` 12:28:07.617）→ `@as []`（`Unmarking` 12:28:11.084）→ `['nm-connection-editor.desktop']`（`Marking` 12:28:14.574）；截图 `r3-04/05/06-switch-*.png`。 |
| ④ back 返回 | **PASS** | 点 back → `r3-03-back.png`，`last-panel='applications'`，`pms=1`，全程无 CRITICAL。 |
| ⑧ 侧栏 / last-panel | **PASS** | Top Bar → `last-panel='topbar'`（`r3-06-topbar.png`）→ Applications → `last-panel='applications'`（`r3-07-apps-again.png`）；`pms=1`。 |
| ⑤ Reset 行 + toast | **PASS** | 滚到底 `r3-08-resetrow.png`（Adaptive 组 + Reset 行，AT-SPI Reset 节点=1）；点击后 `force-adaptive=@as []`、日志 `Resetting 'force-adaptive' to its default`（`pms3.log:705`，12:29:04.907）、AT-SPI Reset 节点 0；`r3-09-toast.png` 见 toast “Adaptive marks reset to default”，`r3-10-after-reset.png` 行消失；`pms=1`。 |
| 日志基线 | **PASS** | `pms3.log` 707 行：`Gtk-CRITICAL=0`、`CRITICAL=0`、`assertion=0`、`WARNING=7`（3× ms-plugin-list-box、2× ms-osk-panel、1× gmobile、1× Adwaita title，均既有）。 |
| ⑥ 部署/恢复 `dpkg -V` | **PASS** | 部署态与恢复后 `dpkg -V phosh-mobile-settings` rc=0；`phosh phoc phosh-osk-stevia` rc=0（仅既有 `??5?????? /usr/bin/phosh-osk-stevia`）。 |

### 7.3 进机现场 / 部署 / 恢复

- 进机只读 precheck（`precheck.log`，12:26）：stock sha `765a0acf…`（789 608 B）、无 `.dpkg-dist`/divert/无 pms hold、
  `force-adaptive=@as []`、`last-panel='osk'`、`auto-maximize=false`、`phosh=1 phoc=1 pms=0`、
  wlr-randr DSI-1 1904x3040 / Transform 270 / Scale 3.199219（逻辑 950×595）、设备 `/tmp` 无 pms 残留。
- 备份/部署（`backup.log`、`deploy.log`）：`device-ctl get` 原件 sha `765a0acf…`；`mr418-install.sh <sha>`
  （`dpkg-divert --divert .dpkg-dist --rename` → `install` → `apt-mark hold`）；读回 `/usr/bin` = `f3a5f058…`、`.dpkg-dist` = `765a0acf…`。
- 启动（`launch.sh`/`launch.log`）：`elden-wake` → reset `force-adaptive`、`last-panel=applications`、`auto-maximize=true` →
  `setpriv --reuid=1001 … G_MESSAGES_DEBUG=all /usr/bin/phosh-mobile-settings applications > /tmp/pms3.log`；`pms=1`。
  （注：`device-ctl ssh` 默认 `S_TIMEOUT=10`，含 AT-SPI 的长脚本需 `S_TIMEOUT=300`。）
- 恢复（`restore.sh`/`restore.log`）：kill pms → reset `force-adaptive`、`last-panel=osk`、`auto-maximize=false` →
  `apt-mark unhold` → `rm` → `dpkg-divert --rename --remove`；读回 sha `765a0acf…`、无 `.dpkg-dist`/divert、hold 仅
  iio-sensor-proxy/libssc-bin/libssc2、`dpkg -V` rc=0、`phosh=1 phoc=1 pms=0`。
- 收尾清理（`final-verify.log`）：设备 `/tmp` 残留 `tmp_residue=none`；`device-lock.sh --status` = free。

### 7.4 证据文件指针（`phosh/pms/reports/artifacts/pms-418-rework-retest-20261226/`）

- 读数/日志：`precheck.log`、`backup.log`、`deploy.log`、`launch.log`、`steps1.log`、`steps2.log`、`logcounts.log`、
  `restore.log`、`final-verify.log`、`pms3.log`、`testlog.txt`。
- 脚本：`precheck.sh`、`launch.sh`、`steps1.sh`、`steps2.sh`、`restore.sh`。
- 截图：`r3-01-apps.png`、`r3-02-apppage.png`、`r3-03-back.png`、`r3-04/05/06-switch-*.png`、`r3-06-topbar.png`、
  `r3-07-apps-again.png`、`r3-08-resetrow.png`、`r3-09-toast.png`、`r3-10-after-reset.png`。
- AT-SPI：`r3-atspi-apps.txt`、`r3-atspi-apppage.txt`、`r3-atspi-reset.txt`、`r3-atspi-after-reset.txt`。
- 二进制：`phosh-mobile-settings-new`（`f3a5f058…`）、`orig-phosh-mobile-settings.bin`（`765a0acf…`）。

### 7.5 未证实项（第二轮）

- Reset 行键盘激活（Enter/Space）仍未单测（点击已实测）。
- per-app 动态页的 `Treat as adaptive` 开关仍不出现在 AT-SPI dump（同 20261223）；写回靠 gsettings + DEBUG 日志 + 截图。
- cc panel（Wi-Fi/声音）↔ per-app 页交叉切换仍未测；未用 Option B 文案（未构建）。
- 本轮修复只动 Applications panel 的 `.ui`；其余既有面板仍以 `<child>` 挂 MsPanel（非本任务范围，见 rework 报告 §7）。
