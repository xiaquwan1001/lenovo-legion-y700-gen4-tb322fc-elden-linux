# phosh 0.59 设置入口路由清查（mobile-panel / GNOME Settings，2026-12-20）

> 性质：**主机侧只读源码审计**。零外发（不评论、不开 issue、不改 #1378）、零设备动作、不碰任务台账。
> 仅记录源码读数与已注明出处的上游来源；未验证项统一标【待核】，不把推断当结论；本文不写产品/机型标识。

## 0 结论速览

- phosh `v0.59.0` 共 **20 处**设置跳转代码点：
  **12 处**走 `panel.launch-mobile-panel` / `phosh_util_open_settings_panel(..., mobile=TRUE)` → PMS `set-panel`；
  **8 处**走 `panel.launch-panel` / GNOME Settings `launch-panel`（7 处声明式 UI + 1 处代码路径）。
- pms `0.59.0` 在默认构建（`-Dgcc-panels=false`）下，**7/12 处 mobile-panel 入口同症状**，覆盖 **5 个不同 panel 名**：
  `wifi`（2 处）、`bluetooth`（2 处）、`wwan`（1 处）、`network`（1 处）、`sound`（1 处）。症状 = PMS
  `set-panel` 找不到已启用 panel（`ms-application.c:325-326` 告警 `panel 'X' not available`），不切换 panel，
  窗口只 `gtk_window_present`（`ms-application.c:328`）。
- **蓝牙 = 同症状**（用户点名项）：PMS 的 `bluetooth` 面板受 `gcc-panels` 且非 s390 的双重门控；默认构建下其
  UI 页保持 `enabled=False`，故 phosh 的蓝牙长按与蓝牙状态页「Bluetooth Settings」都会落到默认页而非蓝牙面板。
- 其它同类：Cellular（`wwan`）、VPN（`network`）、Sound（`sound`）均同症状；`online-accounts` 同样受门控，但
  phosh `v0.59.0` **没有**任何入口调用它。
- 不受门控、默认正常：mobile `feedback`（2 处）、`topbar`（2 处）、`overview`（1 处）。
- 另发现两类非 mobile-panel 事实：
  ① scaling 插件「Display Settings」调用 GNOME Settings `launch-panel "displays"`，而 GNOME Control Center 上游
  51.1 面板注册表只有 `display`（无 `displays`）→ 找不到时 GCC 也停留在当前/默认面板【待核：发行版实际打包与别名】；
  ② `quick-settings.c` 的电池**单击**路径查找名为 `settings` 的 action group，但 phosh `v0.59.0` 源码中无此
  action group 插入点（顶层只插入 `panel`）→ 按源码该 group 为 NULL、`g_return_if_fail` 早退【待核：运行时】。

---

## 1 一页结论表

### 1.1 Mobile Settings 路由（`phosh_util_open_settings_panel(..., mobile=TRUE)` → `set-panel`，12 处）

| # | 入口（file:line） | 触发 / 可见标签 | 目标 panel | 受 `gcc-panels` 门控？ | 默认构建（`gcc-panels=false`）结果 | 关键证据 |
|---|---|---|---|---|---|---|
| 1 | `src/ui/quick-settings.ui:15-16` | Cellular 磁贴长按 | `wwan` | 是（`cc_wwan`） | **同症状**：panel 未启用 → 不切页 | `ms-window.ui:471-493`；`ms-cc-panels.c:109-113` |
| 2 | `src/ui/quick-settings.ui:26-27` | Wi-Fi 磁贴长按 | `wifi` | 是（`cc_wifi`） | **同症状** | `ms-window.ui:399-422`；`ms-cc-panels.c:104-108` |
| 3 | `src/ui/quick-settings.ui:37-38` | 蓝牙磁贴长按 | `bluetooth` | 是（`cc_bluetooth`；且 `gcc_bluetooth_panel`） | **同症状** | `ms-window.ui:450-469`；`ms-cc-panels.c:82-88`；`meson.build:193-194` |
| 4 | `src/ui/quick-settings.ui:66-67` | Feedback 磁贴长按 | `feedback` | 否（内建 `MsFeedbackPanel`） | 正常打开 Feedback 面板 | `ms-window.ui:151-171` |
| 5 | `src/ui/quick-settings.ui:93-94` | VPN 磁贴长按 | `network` | 是（`cc_network`） | **同症状** | `ms-window.ui:424-448`；`ms-cc-panels.c:99-103` |
| 6 | `src/ui/wifi-status-page.ui:83-84`（标签 `:89`） | Wi-Fi 状态页底部「Wi-Fi Settings」 | `wifi` | 是 | **同症状**（即 #1378 描述项） | 同上；`src/util.c:951-953` |
| 7 | `src/ui/bt-status-page.ui:47-48`（标签 `:54`） | 蓝牙状态页底部「Bluetooth Settings」 | `bluetooth` | 是 | **同症状** | 同上 |
| 8 | `src/ui/feedback-status-page.ui:45-47`（标签 `:53`） | Feedback 状态页底部「Feedback Settings」 | `feedback` | 否 | 正常打开 Feedback 面板 | `ms-window.ui:151-171` |
| 9 | `src/ui/audio-settings.ui:131-132`（标签 `:136`） | 音量详情「Sound Settings」 | `sound` | 是（`cc_sound`） | **同症状** | `ms-window.ui:336-357`；`ms-cc-panels.c:89-93` |
| 10 | `src/ui/top-panel.ui:369-371` | 顶栏设置齿轮（`settings-gear`） | `topbar` | 否（内建 `MsTopbarPanel`） | 正常打开 Top Bar 面板 | `ms-window.ui:110-126` |
| 11 | `plugins/caffeine-quick-setting/qs.ui:48-49`（标签 `:55`） | Caffeine 状态页底部「Caffeine Settings」，参数 `caffeine-quick-setting` | `topbar` | 否 | 正常；参数由 `ms-topbar-panel.c:70-85` 消费 | `ms-window.ui:110-126`；`ms-topbar-panel.c:70-85` |
| 12 | `src/app-grid-button.c:462-469`（action `manage-hidden-apps`，注册 `:615`） | 应用网格「隐藏应用管理」，参数 `hidden-apps` | `overview` | 否（内建 `MsOverviewPanel`） | 正常；参数由 `ms-overview-panel.c:379-402` 消费 | `ms-window.ui:130-147`；`ms-overview-panel.c:379-402` |

**计数**：mobile-panel 入口 12 处；默认构建同症状 **7 处**（表中 #1/#2/#3/#5/#6/#7/#9），涉及 panel 名
`wifi`、`bluetooth`、`wwan`、`network`、`sound` 共 5 个；正常 5 处（#4/#8/#10/#11/#12）。

### 1.2 GNOME Settings 路由（`launch-panel`，8 处，不受 pms `gcc-panels` 门控）

| # | 入口（file:line） | 触发 / 可见标签 | 目标 panel | 目标 panel 在 GCC 51.1 注册表？ | 默认结果 / 证据 |
|---|---|---|---|---|---|
| 1 | `src/ui/quick-settings.ui:47-48` | 电池磁贴长按 | `power` | 是 | 正常（`GCC 51.1 shell/cc-panel-loader.c` `default_panels` 含 `power`） |
| 2 | `src/ui/quick-settings.ui:75-76` | 手电筒磁贴长按 | `power` | 是 | 正常（同上） |
| 3 | `src/ui/quick-settings.ui:84-85` | Docked 磁贴长按 | `display` | 是 | 正常（同上含 `display`） |
| 4 | `src/ui/brightness-settings.ui:114-115`（标签 `:120`） | 亮度详情「Brightness Settings」 | `power` | 是 | 正常（同上） |
| 5 | `plugins/scaling-quick-setting/qs.ui:29-30`（标签 `:36`） | 缩放状态页底部「Display Settings」 | `displays` | **否**（注册表只有 `display`，无 `displays`） | 找不到 panel id，GCC 不停留目标面板【待核：发行版一致性】 |
| 6 | `plugins/wifi-hotspot-quick-setting/status-page.ui:79-80`（标签 `:85`） | 热点状态页底部「Wi-Fi Settings」 | `wifi` | 是 | 正常（GCC 51.1 `panels/network/meson.build` 把 `wifi` 列入 `panel_names`；loader 含 `wifi`） |
| 7 | `plugins/location-quick-setting/qs.ui:81-82`（标签 `:87`） | 定位状态页底部「Location Settings」 | `privacy` | 是 | 正常（loader 含 `privacy`） |
| 8 | `src/quick-settings.c:97-106` | 电池磁贴**单击**（代码直接 `g_action_group_activate_action`） | action group `settings` → `launch-panel "power"` | 是（若 group 存在） | **源码中无名为 `settings` 的 action group 插入点**；按 GTK 语义会 `g_return_if_fail` 早退【待核：运行时】 |

> GCC 侧证据来自只读上游源码：`GNOME/gnome-control-center@51.1` 的 `panels/meson.build`、`panels/network/meson.build`、
> `shell/cc-panel-loader.c`、`shell/cc-application.c`、`shell/cc-window.c`（见 §4 来源）。本机（非目标栈）另有
> gcc 50.3，`/usr/share/applications` 下为 `gnome-display-panel.desktop` 等，未见 `displays` 桌面文件。

### 1.3 pms 0.59.0 面板注册表（默认构建可用性）

来源：`src/ui/ms-window.ui` 的 20 个 `AdwViewStackPage` + `src/ms-panel.c` 默认 `enabled=TRUE`（`:115-117`）。

| 面板名 | UI 定义（`ms-window.ui`） | 默认 `enabled` | 是否受 `gcc-panels` 门控 | 默认构建可用？ |
|---|---|---|---|---|
| `welcome` | `:99-106`（`MsWelcomePanel`） | TRUE | 否 | 是 |
| `topbar` | `:110-126`（`MsTopbarPanel`） | TRUE | 否 | 是 |
| `overview` | `:130-147`（`MsOverviewPanel`） | TRUE | 否 | 是 |
| `feedback` | `:151-171`（`MsFeedbackPanel`） | TRUE | 否 | 是 |
| `compositor` | `:175-190`（`MsCompositorPanel`） | TRUE | 否 | 是 |
| `lockscreen` | `:194-212`（`MsLockscreenPanel`） | TRUE | 否 | 是 |
| `convergence` | `:216-230`（`MsConvergencePanel`） | TRUE | 否 | 是 |
| `osk` | `:234-252`（`MsOskPanel`） | TRUE | 否 | 是 |
| `alerts` | `:256-273`（`MsAlertsPanel`） | TRUE | 否 | 是【待核：是否随 CBS 可用性隐藏子页，不涉及 enabled】 |
| `sensors` | `:277-292`（`MsSensorPanel`） | TRUE | 否 | 是 |
| `features` | `:296-313`（`MsFeaturesPanel`） | TRUE | 否 | 是 |
| `language` | `:317-333`（`MsLangPanel`） | TRUE | 否 | 是 |
| `updates` | `:361-377`（`MsUpdatesPanel`） | 绑定 `os_updater:supported` | 否 | 条件可用（`ms-updates-panel.c:448-451`） |
| `about` | `:381-396`（`MsAboutPanel`） | TRUE | 否 | 是 |
| `sound` | `:337-357`（`MsPanel`，`:343 enabled=False`） | FALSE | **是**（`cc_sound`） | **否** |
| `wifi` | `:400-421`（`MsPanel`，`:408 enabled=False`） | FALSE | **是**（`cc_wifi`） | **否** |
| `network` | `:425-447`（`MsPanel`，`:431 enabled=False`） | FALSE | **是**（`cc_network`） | **否** |
| `bluetooth` | `:451-468`（`MsPanel`，`:457 enabled=False`） | FALSE | **是**（`cc_bluetooth`，另需非 s390） | **否** |
| `wwan` | `:472-492`（`MsPanel`，`:478 enabled=False`） | FALSE | **是**（`cc_wwan`） | **否** |
| `online-accounts` | `:496-514`（`MsPanel`，`:502 enabled=False`） | FALSE | **是**（`cc_online_accounts`） | **否** |

- 另有动态 `device` 页：仅当 device-panel 插件注册成功时加入（`ms-window.c:204-215`）；上游 0.59.0 唯一 device 插件
  `plugins/librem5/ms-plugin-librem5.c:24,30-36` 只匹配 `purism,librem5`，与本次 phosh 入口无关。
- 内置 14 页之外，6 个「Connectivity/Sound」页在 `gcc-panels=false` 时全部不可用：`ms_cc_panels_add_all()`
  是空实现（`src/ms-cc-panels.c:152-157`），只有 `gcc-panels=true` 的 `ms_window_insert_cc_panel()` 才会把
  `enabled` 置 TRUE（`ms-window.c:352-353`；`ms-cc-panels.c:118-150`）。
- 本轮**未执行** 0.59 二进制 `--list`（主机侧无该版本运行栈）；以上由源码 `list_available_panels()`
  （`ms-application.c:281-304`）+ enabled 过滤模型（`ms-window.c:280-309`）判定。

---

## 2 逐条证据（源码链）

### 2.1 phosh 侧统一跳转实现

- `src/util.c:938-968` `phosh_util_open_settings_panel(panel, params, mobile, ...)`：
  - `mobile == TRUE`：`g_desktop_app_info_new("mobi.phosh.MobileSettings.desktop")`，action `set-panel`（`:951-953`）；
  - `mobile == FALSE`：`g_desktop_app_info_new("org.gnome.Settings.desktop")`，action `launch-panel`（`:954-956`）；
  - 参数统一编码为 `av` 内含一个 `(s@av)` 变体（`:959-960`），经 `phosh_util_activate_action` 调 D-Bus action。
- phosh 只通过这个函数打开两个设置应用；`grep` 全树仅有该函数与 `src/app-grid-button.c:455`
  直接取 `mobi.phosh.MobileSettings.desktop`（用于发 `APP_LAUNCHED` 信号，不是跳转 API）。
- `src/top-panel.c:680-690` 注册 `panel.launch-panel` / `panel.launch-mobile-panel`（参数类型均为 `(sav)`）；
  `:351-376` 分发到 `open_settings_panel(self, mobile, panel, params)`；`:321-333` 锁定屏直接返回。
  `:750-755` 把 `panel` action group 插到 `PhoshTopPanel` 上。
- `src/quick-setting.c:190-209` 长按/右键按 `long-press-action-name` 前缀查 action group 并激活；
  `quick-settings.ui` 中各长按目标均写 `panel.launch-*`。

### 2.2 pms 默认构建的失效判定链（`gcc-panels=false`）

1. `meson.options:17-18`：`option('gcc-panels', type: 'boolean', value: false, ...)`（默认关闭）。
2. `meson.build:192-194`：`MOBILE_SETTINGS_HAVE_GCC_PANELS = get_option('gcc-panels')`；
   `MOBILE_SETTINGS_HAVE_GCC_BLUETOOTH_PANEL = gcc-panels and not cpu.contains('s390')`。
3. `src/meson.build:154-204`：`gcc-panels` 为真时才取 `g-c-c` subproject 并编 `sound/online-accounts/wwan` 及
   （非 s390）`bluetooth` 面板库；否则 `cc_panels = []`。
4. `src/ms-cc-panels.c:24` 整段 `#ifdef MOBILE_SETTINGS_HAVE_GCC_PANELS`；`panel_data[]`（`:81-114`）含
   `bluetooth（内嵌 #ifdef :82-88）/sound(:89-93)/online-accounts(:94-98)/network(:99-103)/wifi(:104-108)/wwan(:109-113)`；
   否则 `ms_cc_panels_add_all()` 为空函数（`:152-157`）。
5. 6 个目标页在 UI 模板中初始 `enabled=False`（`ms-window.ui` 见 §1.3 行号）；只有 `ms-window.c:352-353`
   `ms_panel_set_enabled(TRUE)`，而它只由 cc 面板注入路径调用（`ms-cc-panels.c:118-150`）。
6. `set-panel` 处理（`src/ms-application.c:307-332`）：`ms_panel_switcher_set_active_panel_name()` 对
   「panel 不存在」或「`ms_panel_get_enabled()` 为假」都返回 `FALSE`（`src/ms-panel-switcher.c:404-429`，`:416-419`）；
   于是 `ms-application.c:325-326` 打 `Error: panel '<name>' not available, launching with default options.`，
   不调用 `adw_view_stack_set_visible_child_name()`（该调用只在成功分支 `:425`），只 `gtk_window_present()`（`:328`）。
7. 失败时窗口保留当前可见页；新窗口栈首个子页是 `welcome`（`ms-window.ui:98-107`），即「默认页」。
   之后 `ms_panel_handle_options()` 仍作用到当前活动页（`:330-331`），不是请求的 panel。
8. `last-panel` 读取只出现在 CLI `handle_local_options`（`ms-application.c:410-423`）；D-Bus `set-panel` 路径未见
   自动恢复 `last-panel` 的代码，首次/新建窗口默认页的精确状态见 §3【待核】。

### 2.3 蓝牙专项（用户点名）

- **入口 2 个**：
  - 快捷设置蓝牙磁贴长按：`src/ui/quick-settings.ui:37-38` → `panel.launch-mobile-panel ("bluetooth", [""])`；
  - 蓝牙状态页底部按钮「Bluetooth Settings」：`src/ui/bt-status-page.ui:47-48`、标签 `:54` → 同一 target。
- **PMS 侧**：`bluetooth` 页 `ms-window.ui:450-469`（`:457 enabled=False`）；cc 面板项受
  `MOBILE_SETTINGS_HAVE_GCC_BLUETOOTH_PANEL`（`meson.build:193-194` 要求 `gcc-panels=true` 且架构非 s390）
  条件编译（`src/ms-cc-panels.c:66-88`）；`src/meson.build:197-199` 同样只在 `gcc_bluetooth_panel` 时链接。
- **判定**：默认构建（`gcc-panels=false`）下与 Wi-Fi **完全同症状**：`bluetooth` 页 `enabled=False` →
  `set-panel` 返回 FALSE → 告警并不切页。蓝牙不是特例，也不是独立 bug。

### 2.4 其它类别（任务点名项）

- **Cellular**：仅快捷设置 WWAN 磁贴长按入口 → mobile `wwan`（`quick-settings.ui:15-16`）；PMS `wwan` 页受
  `cc_wwan` 门控（`ms-window.ui:471-493`；`ms-cc-panels.c:109-113`）→ 默认构建同症状；无独立 wwan 状态页。
- **VPN/Network**：仅 VPN 磁贴长按 → mobile `network`（`quick-settings.ui:93-94`）；PMS `network` 受 `cc_network`
  门控（`ms-window.ui:424-448`；`ms-cc-panels.c:99-103`）→ 同症状。
- **Sound**：音量详情按钮「Sound Settings」→ mobile `sound`（`audio-settings.ui:131-132`）；PMS `sound` 页受
  `cc_sound` 门控（`ms-window.ui:336-357`；`ms-cc-panels.c:89-93`）→ 同症状。phosh 内没有其它 sound 面板入口。
- **Power / Display / Brightness**：电池长按、手电筒长按、亮度详情按钮走 GNOME Settings `power`
  （`quick-settings.ui:47-48`、`:75-76`；`brightness-settings.ui:114-115`）；Docked 长按走 GNOME Settings
  `display`（`quick-settings.ui:84-85`）；均不经 PMS，不受 `gcc-panels` 影响；GCC 51.1 有 `power`、`display`。
- **Location**：location 插件状态页按钮「Location Settings」走 GNOME Settings `privacy`
  （`plugins/location-quick-setting/qs.ui:81-82`）；GCC 51.1 有 `privacy`；不经 PMS。
- **Notifications**：phosh `v0.59.0` 没有打开 GNOME `notifications` 的入口；Feedback 磁贴长按/状态页按钮的
  target 是 mobile `feedback`（`quick-settings.ui:66-67`；`feedback-status-page.ui:45-47`），内建可用。
- **Online Accounts**：PMS 有 `online-accounts` 页但受 `cc_online_accounts` 门控（`ms-window.ui:495-515`；
  `ms-cc-panels.c:94-98`）；phosh `v0.59.0` 全树 `grep` 无 `online-accounts` 跳转入口（0 处），故无用户可见症状。
- **Wi-Fi 两组同名按钮对比**：phosh 自带 Wi-Fi 状态页「Wi-Fi Settings」→ mobile `wifi`（受门控，坏）；
  wifi-hotspot 插件状态页「Wi-Fi Settings」→ GNOME Settings `wifi`（`plugins/wifi-hotspot-quick-setting/status-page.ui:79-80`，
  GCC 51.1 有 `wifi`）。两者标签相同、目标应用不同，是本次审计中最易混淆的一点。

### 2.5 非 panel 类事实（只列源码事实）

1. **scaling 插件 GNOME panel id 不匹配**：
   - phosh 入口 `plugins/scaling-quick-setting/qs.ui:29-30` 发 `panel.launch-panel ("displays", [""])`；
   - 上游 GCC 51.1 `panels/meson.build` 的面板列表为 `display`（无 `displays`），`shell/cc-panel-loader.c`
     `default_panels[]` 也只注册 `"display"`；`shell/cc-window.c` `set_active_panel_from_id()` 在找不到 id 时
     打 `Could not find settings panel` 并保持原窗口/默认面板（`find_iter_for_panel_id` 失败分支）。
   - 对比：phosh Dock 长按用 `display`（`quick-settings.ui:84-85`）正确。
2. **`on_battery_clicked` 的 action group 名**：
   - `src/quick-settings.c:97-106`：`group = gtk_widget_get_action_group (GTK_WIDGET (self), "settings")`，
     随后 `g_return_if_fail (group)`；
   - 全 `.c/.h/.ui` 检索 `gtk_widget_insert_action_group` 只有：`app-grid`、`app-grid-button`（需核实具体前缀，均在
     应用网格）、`panel`（`top-panel.c:751`）、`power-menu`、`emergency-menu`、插件 `screenshot`/`caffeine` prefs；
     无任何 `"settings"` 前缀；
   - 同一 battery 磁贴的**长按**用声明式 `panel.launch-panel "power"`（`quick-settings.ui:47-48`），不受影响。
3. **PMS 上游 0.59.0 tarball 内嵌 debian/rules 与 Debian 0.59.0-1 打包来源不一致**（供背景核对，非路由缺口）：
   - 上游 `phosh-mobile-settings-0.59.0.tar.xz` 自带 `debian/rules:13-17` 默认 `-Dgcc-panels=true -Dgcc-po=true`，
     仅 `pkg.phosh-mobile-settings.no-gcc-panels` profile 才关闭；
   - Debian `0.59.0-1`（sources.debian.org 读取）`debian/rules`（28 行）只设 `-Dman`，未传 `-Dgcc-panels`；
     `debian/control` Build-Depends 无 `blueprint-compiler`/`gnome-settings-daemon-dev` 等 g-c-c 构建依赖；
     结合 `meson.options:17` 默认 `false`，Debian 包为 `gcc-panels=false`。
   - 本报告的默认构建判定采用 `meson.options:17` + Debian `0.59.0-1` 口径（与任务背景/既有 T138 报告一致）。

---

## 3 未确认项（【待核】）

1. 【待核】**运行时 `--list` 与真实点击日志**：本轮零设备动作，未执行 pms 二进制 `--list`/dconf 读值；§1.3 由
   源码判定。默认构建下 6 个门控页在源码层确定不可用；实际窗口首次可见页是否总是 `welcome` 还是受
   `mobi.phosh.MobileSettings` schema `last-panel` 历史值影响，需运行确认。
2. 【待核】**GNOME Settings `displays` 不匹配的实际表现**：上游 GCC 51.1 注册表只有 `display`；目标栈安装的
   `gnome-control-center 1:51.1-2` 是否带发行版补丁/别名、是否还有 `displays` 面板，未在目标环境核对
   `gnome-control-center --list`；本机 50.3 仅作旁证（有 `gnome-display-panel.desktop`，无 `displays`）。
3. 【待核】**`on_battery_clicked` 的 `"settings"` action group**：源码层找不到插入点；运行时是否因其它
   GTK/应用层 muxer 路径能解析，或电池单击当前表现为告警/无动作，需运行 `G_MESSAGES_DEBUG`/点击验证。
4. 【待核】**`updates` 面板可用性**：`ms-updates-panel.c:448-451` 把 `enabled` 绑定到 OS updater `supported`；
   取决于系统 updater 后端，可能使默认可用面板数从 14 变为 13；与 phosh 路由无影响。
5. 【待核】**Debian 实际安装二进制**：本轮未在设备侧 `dpkg-query` 或反查 PMS 二进制符号；背景/既有报告称
   Debian `0.59.0-1` 未开 `gcc-panels`，本轮只从 sources.debian.org 复核其 rules/control 一致，未现查归档镜像
   具体二进制。
6. 【待核】**面板 `online-accounts`**：PMS 注册表有门控页，但 phosh `v0.59.0` 无跳转入口；若未来/下游 phosh
   新增入口或插件调用，将同属 `gcc-panels` 缺口，本轮只记录现状（0 入口）。

---

## 4 来源与复现读数

| 对象 | 来源/版本 | 读数/校验 |
|---|---|---|
| phosh | 本地 phosh 仓库 tag `v0.59.0`（commit `d587ead710b22c3f318df60ac457f44684ae0493`，2026-11-15），`git archive v0.59.0` 解到 `/tmp/phosh-0.59.0` | 本文 phosh 行号均按该树 `src/`、`plugins/` 文件行号 |
| pms | 上游发布包 `phosh-mobile-settings-0.59.0.tar.xz`，sha256 `7cc9ab37efa218f392f3bc3b02ef621049eb69c6efeba2cb7f4e236c4ab79b89`，解到 `/tmp/pms-0.59.0` | 与本地构建副本比对仅本地构建对 `meson.build` 版本门下修的差异（`gtk_ver 4.22→4.18`、`adw 1.9→1.7`）；本报告行号用**上游原包** |
| Debian 0.59.0-1 | `https://sources.debian.org/src/phosh-mobile-settings/0.59.0-1/debian/rules/` 与 `/debian/control/`（只读 web 读取） | rules 28 行未传 `-Dgcc-panels`；control Build-Depends 无 g-c-c 构建依赖 |
| GNOME Control Center | 上游 tag `51.1` 只读源码：`panels/meson.build`、`panels/network/meson.build`、`shell/cc-panel-loader.c`、`shell/cc-application.c`、`shell/cc-window.c`（通过 `raw.githubusercontent.com/GNOME/gnome-control-center/51.1/...` 读取） | `default_panels[]` 含 `bluetooth/display/network/wifi/notifications/online-accounts/power/privacy/sound/wwan/...`，无 `displays`；`launch-panel` 参数类型 `(sav)`，与 phosh 编码一致 |
| 本机旁证 | 本机 `gnome-control-center 50.3`（非目标栈） | `/usr/share/applications/gnome-display-panel.desktop` 等存在；无 `displays` 桌面文件（只作旁证） |

---

## 5 建议的审计口径摘要（供上游/打包讨论引用）

- 若 phosh 侧采用「PMS 不可用则回退 GNOME Settings `launch-panel`」方向（#1378 方向二），需要覆盖的不是只有
  `wifi`：同一默认构建下 `bluetooth`、`wwan`、`network`、`sound` 共 5 个 panel 名、7 个入口都会触发同样回退；
  `feedback`/`topbar`/`overview` 属 PMS 内建面板，不应触发回退。
- 若 PMS 侧/发行版开启 `gcc-panels=true`，可一次覆盖 `wifi`、`bluetooth`、`wwan`、`network`、`sound`、
  `online-accounts` 六个门控页（`bluetooth` 另需非 s390；`gcc-panels=true` 构建需 g-c-c subproject 与额外
  dev 依赖，见既有 T138 构建记录）。
- GNOME Settings 侧另有独立的一处 `displays` 面板 id 疑点（scaling 插件），与 mobile-panel 无关，建议单列跟踪。
