# MR DRAFT — phosh: app-grid 菜单加 Mark/Unmark as Mobile Friendly（只落盘，不投递）

> 状态：草稿。**投递由父代理逐条裁决**；本文件只是底稿。
> 补丁正文 = 本目录 `0001-*.patch`（+ 可选 `0002-*.patch`，见 §3 标注）。
> 基线：`World/Phosh/phosh` `main` @ v0.59.0（`d587ead`）。

## 1. 目标仓

- **World/Phosh/phosh**（https://gitlab.gnome.org/World/Phosh/phosh）
- 基线分支：`main` @ `v0.59.0`
- 关联：`mobi.phosh.shell force-adaptive` 这个 key 本身就是给「desktop file 没标 adaptive、但手机上其实能用」的
  应用准备的后门，但上游只给了 gsettings 入口，没有 UI。

## 2. 补丁 0001（**适合上游**）

```
app-grid-button: Add "Mark/Unmark as Mobile Friendly" menu entries

phosh already lets users mark non-adaptive apps as adaptive for the
mobile app grid via the mobi.phosh.shell force-adaptive strv, but the
only way to edit it is gsettings on a terminal. Expose it in the app
grid button's long-press menu: "Mark as Mobile Friendly" adds the
button's desktop file id to force-adaptive, "Unmark as Mobile Friendly"
removes it.

Exactly one of the two entries is enabled: marking is disabled for apps
whose desktop file already advertises itself as adaptive
(X-Purism-FormFactor mobile; / X-KDE-FormFactor handset;) since it would
be a no-op, and both stay disabled when the GAppInfo has no desktop file
id to store (fail-safe). The app grid already watches
changed::force-adaptive and refilters, so no extra notification is
needed.

Assisted-by: AI
Signed-off-by: <由用户核对后填写>
```

改动 = `src/ui/app-grid-button.ui`（+10 行，两个 `<item>`）+ `src/app-grid-button.c`
（`update_mobile_friendly_actions()` / `mobile_friendly_set()` / 两个 activate 回调 / entries / init / set_app_info）。

### 上游化自查（三问）

1. **是不是上游该有的功能？** 是：`force-adaptive` 的 schema summary 明写「applications that are adaptive
   for phone usage but not marked as such in their desktop file」，没有 UI 等于半成品。
2. **是否把下游私货带上去了？** 没有：0001 不含任何 elden 特有的名字、路径、包名；判据与
   `app-grid.c::filter_adaptive()` 完全同源（同 key、同子串语义），不引入新 schema key。
3. **有没有更好的上游形状？** 有讨论空间：GNOME 生态更常见的是
   `X-Purism-FormFactor=mobile;` 这样的**标记写回 desktop file**（需要 root/覆盖文件），
   而 `force-adaptive` 是用户级、可逆、不碰包文件的折中。若上游更愿意走「写回 desktop file」，
   本补丁的 UI 部分可复用，后端换掉即可。

## 3. 补丁 0002（**不适合上游，留给本地 fallback**）

```
app-grid-button: Uninstall via local helper when gnome-software is absent
```

**为什么不投上游**：
- 上游把「卸载」定义成「交给 gnome-software（AppStream）」，这是刻意的分层；引入一个
  `elden-app-uninstall` 外部脚本是**下游策略**（谁是包管理器、保护哪些包、要不要 zenity 确认），
  上游不可能接受。
- 若上游想解决「无 gnome-software 时菜单项被藏掉」的问题，正确形状大概是
  「把 view-details/uninstall 变成可选后端（portal / PackageKit / 外部 helper 接口）」，
  而不是硬编码一个脚本名。
- 因此 0002 只在本地维护；**建议上游只提 0001**。

## 4. MR 描述（草稿，三段）

**1. 问题**：`mobi.phosh.shell force-adaptive` 存在但没有 UI 入口。用户想把手边「明明是手机布局、
但 desktop file 没标 `X-Purism-FormFactor=mobile;`」的应用显示在「Show Only Mobile Friendly Apps」
过滤后的网格里，只能开终端 `gsettings set mobi.phosh.shell force-adaptive [...]`，且要自己拼 strv、
自己记得 desktop id。应用网格的长按菜单已经有 Favorites / Hide / Uninstall 之类按状态增减的条目，
这个 key 缺一个同级入口。

**2. 方案**：在 `PhoshAppGridButton` 上加两个互斥菜单项 `Mark as Mobile Friendly` /
`Unmark as Mobile Friendly`（沿用 `hidden-when=action-disabled`），点击时用
`g_settings_set_strv("mobi.phosh.shell", "force-adaptive", ...)` 增/删本按钮的 desktop id。
两项的启用态在 `set_app_info()` 里按「是否已在列表 / desktop file 是否已自带 FormFactor=Mobile|Handset /
是否有 desktop id」重算；`PhoshAppGrid` 已监听 `changed::force-adaptive` 并 refilter，无需新信号。

**3. 测试/风险**：
- 静态：补丁对 v0.59.0 `git apply` 干净；交叉编 535/535 全绿；`gresource extract` 能取出两个 label 与两个 action；
  `nm -D --defined-only libphosh-0.45.so.0` 相对基线零删除。
- 动态（**未做，需在真机/模拟器上过一遍**）：① 非 adaptive 应用长按 → 只有 Mark；② 点击后
  `gsettings get mobi.phosh.shell force-adaptive` 含该 id 且网格出现该应用；③ 再长按 → 只有 Unmark；
  ④ 点击后恢复；⑤ 已 adaptive 的应用 → 两项都不出现。
- 已知时机限制：启用态只在 `set_app_info()` 重算，依赖 app-grid 的 refilter 重建/重绑按钮；
  若上游后续改成「refilter 不重绑」，需要在按钮里自己挂 `changed::force-adaptive`。
