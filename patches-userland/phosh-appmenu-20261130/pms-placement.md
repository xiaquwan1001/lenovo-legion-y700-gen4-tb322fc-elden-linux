# p-m-s 落点重估 + 「先问落点」issue 草稿（只落盘，不投递）

> 状态：**草稿**。上游只 GET，未发任何写请求；本文件只是底稿，投递由父代理/用户裁决（T79 ①：先问后写）。
> 关联：`phosh!2013`（已 closed，guidog 建议落 p-m-s）、`TASKS/next/T79.md`、本目录 `mr-draft.md`（原 shell 侧补丁）。
> 本文件 = 任务 D 产出：p-m-s 现状核实 → 落点判断 → 最小可行设计 → 待发 issue 英文草稿。

---

## 1. 结论（一句话）

**p-m-s 现在没有 apps 面板**；但它已经具备做这件事的全部零件（`mobi.phosh.shell` schema 绑定、
全量应用枚举、per-app 行控件、隐藏应用覆盖文件读写），而 `force-adaptive` 在 p-m-s 里**一个字符都没有**。
所以「把 Mark/Unmark as Mobile Friendly 挪到 p-m-s」在技术上是最小改动、零新 key、零 polkit、零 shell 重启；
**唯一不确定的是它该以「新 Apps 面板」还是「Overview 面板里现有 App Filtering and Hiding 组的第三行」形态出现**——
这正是待发 issue 要问维护者的那一件事。

---

## 2. p-m-s 现状证据（本机 clone，2026-11-30）

```
$ git -C /tmp/phosh-mobile-settings log -1 --format=%h
d7e91a7
$ git -C /tmp/phosh-mobile-settings log -1 --format='%h %ad %s'
d7e91a7 Tue Nov 24 17:20:36 2026 +0000 Merge branch 'plugin-row/drag-translated-title' into 'main'
```

- 版本：`meson.build` `version: '0.59.0'`；`NEWS` 首条 `phosh-mobile-settings 0.59.0 / Released November 2026`。
- 依赖：glib ≥ 2.84、gtk ≥ 4.22.0、libadwaita ≥ 1.9（`meson.build`）。

### 2.1 现有哪些 panel（`src/ui/ms-window.ui` 的 `AdwViewStackPage`，按栈内顺序）

| name | 标题 |
|---|---|
| welcome | Welcome |
| topbar | Top Bar |
| overview | Overview |
| feedback | Feedback |
| compositor | Compositor |
| lockscreen | Lockscreen |
| convergence | Convergence |
| osk | On Screen Keyboard |
| alerts | Emergency Alerts |
| sensors | Sensors |
| features | Experimental features |
| language | Language |
| sound / updates / about | Sound / OS Updates / About（来自 g-c-c 子项目或本地） |
| wifi / network / bluetooth / wwan / online-accounts | g-c-c 面板（`ms-cc-panels.c` 动态插入） |

**没有 apps / applications 面板。** 应用相关的东西只有散在别处的三处：
- `ms-overview-panel.c`：Favorites 拖拽流式框 + 「App Filtering and Hiding」组（`app-filter-mode` 开关 + 「Manage Hidden Apps」对话框行）；
- `ms-hidden-apps-dialog.c` + `ms-hidden-app-row.c` + `src/ui/ms-hidden-app-row.ui`：真正的**全量应用列表行**（`AdwActionRow` = 勾选钮 + 图标 + 名字）；
- `ms-feedback-panel.c::load_apps()`：用 `g_app_info_get_all()` 枚举全部应用并按 `X-Phosh-UsesFeedback` / `X-GNOME-UsesNotifications` 过滤。

`ls src/ms-*panel*.c`（原样输出，含基础设施件）：
`ms-about-panel.c ms-alerts-panel.c ms-cc-panels.c ms-compositor-panel.c ms-convergence-panel.c
ms-features-panel.c ms-feedback-panel.c ms-lang-panel.c ms-lockscreen-panel.c ms-osk-panel.c
ms-overview-panel.c ms-panel-switcher.c ms-panel.c ms-plugin-panel.c ms-sensor-panel.c
ms-topbar-panel.c ms-updates-panel.c ms-welcome-panel.c`
（其中 `ms-panel.c` = 基类、`ms-panel-switcher.c` = 侧边栏、`ms-cc-panels.c` = g-c-c 面板装载、`ms-plugin-panel.c` = 设备插件面板；
真正的「面板实现」= 其余 14 个，**没有 apps 面板**。）

### 2.2 panel 如何注册（新增一个面板要碰的 4 个地方）

1. 新 `src/ms-apps-panel.c/.h`（继承 `MsPanel`，`MsPanelClass::handle_options` 可选）；
2. `src/meson.build` 的 `mobile_settings_sources` 列表 + `src/mobile-settings.gresource.xml`（ui xml）；
3. `src/ms-main.c::ms_init_types()` 里 `g_type_ensure (MS_TYPE_APPS_PANEL);`（静态链接下靠它注册 GType）；
4. `src/ui/ms-window.ui` 里在 `AdwViewStack` 加一个 `<AdwViewStackPage>`（title / name / icon-name / keywords）。

面板可见性/搜索由 `ms-panel-switcher.c` 从 view stack page 的 title/icon/visible 自动生成侧边栏项，无需额外注册。
设备相关面板走 `plugins/librem5`（`MsPluginPanel`，`ms-application.c` 按设备匹配装载），**不适合**本功能。

### 2.3 `force-adaptive` 在 p-m-s 中的现状

```
$ grep -rn "force-adaptive" /tmp/phosh-mobile-settings
（无输出）
```
= p-m-s **完全没有** 碰这个 key（也没有引用 `X-Purism-FormFactor`）。它目前只被：
- `src/ms-debug-info.c:352` 里列了 `{ "mobi.phosh.shell", "app-filter-mode" }`（debug 页展示用）。

---

## 3. phosh 侧现状：「Mark/Unmark as Mobile Friendly」到底写什么、谁消费

本机源树 `/home/xuqianhui/y700-elden/build/sync-phosh-20261129`（`git log -1` = `d587ead`，
`Merge branch 'rel-0.59.0' into 'main'`，与 p-m-s 0.59 同代）：

- **状态存哪**：`data/mobi.phosh.shell.gschema.xml:29`
  ```xml
  <key name="force-adaptive" type="as">
    <default>[]</default>
    <summary>List of desktop file IDs for applications that are adaptive for phone
      usage but not marked as such in their desktop file.</summary>
  ```
  = 一个 `as`（字符串数组），元素是 **desktop file id**。用户级 dconf，无 root、无 polkit。
- **谁消费**：`src/app-grid.c:291` 读 `g_settings_get_strv (…, "force-adaptive")`；
  过滤判据 `filter_adaptive()`（`src/app-grid.c:302-330`）依次看
  `X-Purism-FormFactor` 含 `mobile;` → `X-KDE-FormFactor` 含 `handset;` → `g_app_info_get_id()` 是否在 `force-adaptive` 里。
- **改动是否要重启 shell**：`src/app-grid.c:464` 已 `g_signal_connect_swapped (…, "changed::force-adaptive", on_filter_setting_changed, self)`
  → **写了 key 立刻重新过滤，不需要重启 phosh**。
- **phosh main 里有没有 UI**：`grep -rn "mobile-friendly\|mark-mobile" src/*.c src/ui/*.ui` = 空；
  只有 po 里的 `"Show Only Mobile Friendly Apps"`（`app-grid.c` 的过滤器按钮）。即**上游 main 至今没有这个 UI 入口**，
  我们 `0001-*.patch` 加的那两个菜单项是唯一实现，且 MR 已被关闭。`phosh!2013.diff` GET 返回 200（7716 B，确认补丁内容仍公开可读）。

### 3.1 与之相邻的既有先例：hidden apps 不用 gsettings

`ms-hidden-apps-dialog.c` 的做法是**扫 `~/.local/share/applications/*.desktop`，读/写 `X-Phosh-Hidden` 键**
（phosh 侧对应 `src/util.c:1171-1254` 的 `phosh_util_hide_app` / `unhide_app`）。
= p-m-s 里已经存在「per-app 状态」的第二种存法（覆盖 desktop 文件，需要写 `$XDG_DATA_HOME`）。
**`force-adaptive` 不需要这个重量级方案**，因为 phosh 已经给了用户级 strv 后门。

---

## 4. 落点判断：需要哪些条件

| 条件 | 需要吗 | 证据 |
|---|---|---|
| 新 gsettings key / schema 扩展 | **不需要** | `force-adaptive` 已存在（`mobi.phosh.shell.gschema.xml:29`） |
| polkit 授权 | **不需要** | p-m-s 的 polkit 规则只管 `org.freedesktop.locale1.{set-locale,set-keyboard}`（`data/phosh-mobile-settings.rules.in`）；`mobi.phosh.shell` 是用户 dconf |
| shell 侧配合改动 | **不需要** | `app-grid.c:464` 已监听 `changed::force-adaptive` |
| 写 `$XDG_DATA_HOME` 覆盖文件 | **不需要**（那是 hidden apps 的路径） | 见 §3.1 |
| 版本门 | 需要 phosh ≥ 0.59 的 `mobi.phosh` schema 名 | p-m-s `NEWS` 0.59~alpha1「Use mobi.phosh schema location for Phosh related settings」；p-m-s `0.59` 已硬绑 `mobi.phosh.shell`（`ms-overview-panel.c:26`） |
| 桌面文件已自带 FormFactor 的应用 | 开关应为「已开且不可动」 | `filter_adaptive()` 先看 FormFactor，标记是 no-op（`0001-*.patch` 同判据） |
| flatpak 权限 | 未确认（不做论断） | `org.sigxcpu.MobileSettings.json` finish-args 无 dconf 相关项，但 p-m-s 现在已在写 `mobi.phosh.shell`（Overview 面板 favorites/app-filter-mode），按现状不构成新问题 |

## 5. 最小可行设计（给维护者看的一屏）

**方案 A（新面板，guidog 原话的形状）**
- 新 `MsAppsPanel`（侧边栏标题 "Apps"，`name=apps`，图标 `applications-symbolic`）；
- 内容 = 一个 `AdwPreferencesGroup`，一栏 `AdwActionRow`（复用 `ms-hidden-app-row.ui` 的「前缀勾选 + 图标 + 名字」结构，
  但用 `GtkSwitch` 而非 `GtkCheckButton`），条目来自 `g_app_info_get_all()`（照 `ms-feedback-panel.c::load_apps()`）；
- 开关 on/off → `g_settings_set_strv ("mobi.phosh.shell", "force-adaptive", …)` 增/删该 `GAppInfo` 的 id；
  schema 绑定照 `ms-overview-panel.c`（`g_settings_new ("mobi.phosh.shell")` + `changed::force-adaptive` 回读）；
- 行副标题按 `filter_adaptive()` 同源判据展示：`X-Purism-FormFactor=mobile;` / `X-KDE-FormFactor=handset;` → 开关 on 且 insensitive。
- 代码量估计：~250 行（.c+.h+.ui）+ 4 处注册，无新 schema、无新依赖。

**方案 B（更省，落在已有组里）**
- 在 `src/ui/ms-overview-panel.ui` 的「App Filtering and Hiding」`AdwPreferencesGroup` 里加第三行
  `AdwActionRow`「_Manage Mobile Friendly Apps」，打开一个仿 `MsHiddenAppsDialog` 的对话框（同一套行控件 + 开关）。
- 代码量估计：~200 行，零新面板、零动侧边栏。

两案共用同一后端（一个 `force-adaptive` 读写函数），差别只在外壳。**这正是要问维护者的选择题。**
（p-m-s `HACKING.md` 原文：「Before adding code here please check if GNOME settings isn't the better place
as this benefits mobile and non-mobile users alike.」→ 我们主动问，而不是自己拍。）

---

## 6. Issue 草稿（英文，待发；未投递）

- 目标仓：`World/Phosh/phosh-mobile-settings`（https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings）
- 类型：Issue（不是 MR；按 T79 ①「先问落点」）
- 基线：p-m-s `main` @ `d7e91a7`（0.59.0）

**Title:** `Where should per-app "mark as mobile friendly" live? (force-adaptive has no UI)`

**Body:**

```
phosh!2013 was closed with the suggestion to bring this to p-m-s in an apps
panel, so I'm asking here instead of re-opening that MR.

I'd like to give mobi.phosh.shell force-adaptive a UI, because at the moment
it can only be edited by hand with gsettings. Is an apps panel here the right
home for it?

How I think it could work, reading the 0.59.0 tree:
- one list of installed apps, as ms-feedback-panel.c already builds with
  g_app_info_get_all(), one switch row per app;
- the switch only adds/removes the app's desktop id in force-adaptive, the
  same mobi.phosh.shell schema ms-overview-panel.c already binds, so no new
  key, no polkit rule, and no shell restart (app-grid.c watches
  changed::force-adaptive);
- apps that already ship X-Purism-FormFactor=mobile or X-KDE-FormFactor=handset
  would show the switch on but insensitive, since marking them is a no-op.

Two questions:
1. Would you take this in p-m-s, and which shape do you prefer: a new panel, or
   one more row in the existing "App Filtering and Hiding" group on the Overview
   panel? I have no preference, and HACKING.md's "check whether GNOME settings
   is the better place" note made me ask first rather than pick.
2. Is there already a plan for this, e.g. as part of #103 (one settings app)?

Nothing is pushed; I'll write the code once you've said where it belongs.

(Assisted-by: AI; I reviewed and edited this text myself.)
```

> 行数核验见 §8（`awk 'END{print NR}'` 只数 draft 块，≤ 35）。

---

## 7. 链接与来源

- p-m-s 仓：https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings（`main` @ `d7e91a7`，0.59.0）
- p-m-s issue #103「Access g-c-c settings through Phosh Mobile Settings」（"reduce the amount of settings apps … to just one"）
  https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/work_items/103 — *正文已通过 Exa 抽取，见 §9 证据等级*
- p-m-s `HACKING.md`（"check if GNOME settings isn't the better place"）
  https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/blob/main/HACKING.md
- 被关闭的 MR：https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2013（`.diff` GET 200，7716 B）
- 本目录：`0001-app-grid-button-Add-Mark-Unmark-as-Mobile-Friendly-m.patch`、`mr-draft.md`、`mr-submit.md`、`README.md`
- 本机 phosh 源树：`build/sync-phosh-20261129`（`d587ead`）

---

## 8. 证据等级与未证实项（**别当结论用**）

| 项 | 等级 | 说明 |
|---|---|---|
| p-m-s 无 apps 面板、无 `force-adaptive` 引用、panel 注册方式、版本 `0.59.0`/`d7e91a7` | **直接证据** | 本机 clone 源码 + `ls`/`grep`/`git log`，命令与输出在本文件 §2 |
| phosh 侧 `force-adaptive` schema/消费/热生效 | **直接证据** | `build/sync-phosh-20261129` 源码行号见 §3 |
| guidog 关闭 !2013 的原话（"niche feature for distros … p-m-s in an apps panel … asking first"） | **单源二手** | 本轮**未能**复验上游页面（见下）；逐字文本取自本仓 `TASKS/next/T79.md:8` 的记录 |
| p-m-s 是否已有「apps 面板」提案 | **查不到** | GitLab API 对本机返回 `406`（varnish，`/api/v4/*` 一律 406，含 `/api/v4/version`）；`/-/issues?search=…` 列表页是 JS 渲染，抽取为空；MR/issue 详情页被 CAPTCHA 拦（有头 Firefox 落到 "Enter the characters…"）。只能确认单条 work item #103 的存在与正文 |
| issue 里「p-m-s 会长成单一设置应用」的判断 | **未采信** | #103 只写"one idea … for future reference"，不代表已经立项 |

**复验失败的原始记录**（避免下轮重复踩）：
```
curl /api/v4/projects/World%2FPhosh%2Fphosh-mobile-settings        → 406 (body 空)
curl /api/v4/version                                                → 406
curl …/phosh/-/merge_requests/2013                                  → 406
curl …/phosh/-/merge_requests/2013.diff                             → 200, 7716 B
web_fetch(browser, headed) …/merge_requests/2013                    → "Client Challenge / Enter the characters seen in the image below"
```

---

## 9. 下一步（值得做的）

1. 人工过一遍 §6 草稿（T79 ③ 强制），确认两个问题就是我们要问的；投递后把 URL/时间写回 `TASKS/next/T79.md` 与 `TASKS/dim/D25.md`。
2. 若维护者选「新面板」→ 按 §5 方案 A 出 MR（届时 p-m-s 侧补丁**不含** elden 私货，可直接上游）；
   若选「组里加一行」→ 方案 B，改动更小；两案后端函数相同，可先在本机实现后端再包 UI。
3. 复验 guidog 原话：换一台能过 CAPTCHA 的环境（或 `glab` 带 token 走 api）取 `!2013` notes 原文，
   替换 §8 里"单源二手"这一行；在拿到原文前，issue 正文只说「was closed with the suggestion…」，不逐字引。
