# phosh T115 二阶：Alt+Tab 在运行窗口间步进（MRU 快照）

> 立项：T115「外接键盘 Alt+Tab 切换体验差，应复用底部栏下拉的切换菜单」的**剩余面**
> （一阶 = `../phosh-T115-alt-tab-r72/0001-…`：Alt+Tab 展开抽屉且不弹 OSK）。
> 本目录 = 二阶（真正的窗口步进）。**未外发**；设备件 = `phosh/phosh-common 0.59.0-1+b1+elden6`（`/usr/libexec/phosh` = `aadd216702e5…`，`dpkg -V` 空）。

## 1 为什么一阶还不够

- phoc 的 `switch-applications` 实现是 `src/keybindings.c:775-780` + `seat.c:1536` 的 `peek_tail`/`nth(1)`
  ——**只在最近两个窗口之间轮转、零 UI**，≥3 窗瞎切（一阶报告 §1 已逐行取证）。
- 一阶把 Alt+Tab 交给 phosh 的 `toggle-application-view` ⇒ 只能「展开/收起抽屉」，
  抽屉里的窗口切换面（`HdyCarousel` 的 `PhoshActivity` 页）键盘无法翻页。
- 抽屉里翻页的副作用恰好就是切换语义：`overview.c` 的 `on_page_changed()`（`overview.c:679`）在概览打开时
  `phosh_toplevel_activate()` 新页的 toplevel 并换掉 `priv->activity`。

## 2 改动（+148/−0，3 文件）

| 文件 | 改动 |
|---|---|
| `src/overview.c` | ① `PhoshOverviewPrivate` 加 `mru`（按使用顺序，最近在前）/`cycle`（步进快照）/`cycle_index`；② `mru_promote()` 在 `notify::activated` 与「新 toplevel 已激活」两条路上前移；③ `on_toplevel_closed()` 从两张表摘除；④ 新 API `phosh_overview_cycle_activity(self, direction)`：首调用从 `mru` 快照（无激活记录时回落 carousel 页序），清理已关窗口，环形取下一页并 `hdy_carousel_scroll_to()` + 抓焦点；⑤ `phosh_overview_reset()` 清快照。 |
| `src/overview.h` | 导出 `phosh_overview_cycle_activity()`。 |
| `src/home.c` | 新增 `cycle_application_view(self, ±1)` 与两个 action：**未展开 ⇒ 展开 + 聚焦当前窗口**（复归一阶语义）；**已展开 ⇒ 步进**。键位复用 `org.gnome.shell.keybindings shift-overview-up`（next）/`shift-overview-down`（prev）——phosh 从不消费这两个槽位，且不新增 schema key（`gsettings-desktop-schemas` 不归我们改）；`changed::` 信号一并接线让 dconf 改动即时生效。 |

**为什么快照而不是每步按 MRU 现算**：步进本身会触发 `phosh_toplevel_activate()` ⇒ `notify::activated` ⇒ 把刚激活的窗口提到 MRU 首位；
若每步现算，「下次是谁」就会退化成最近两窗来回跳（3 窗时表现为 A→B→A→B）。快照后序列稳定：A→B→C→A。

## 3 门与上机

```sh
# 语法/类型（宿主 gcc -fsyntax-only，用 chroot 既有构建的 compile_commands）
scripts/check-phosh-fork-syntax.sh ~/elden-cache/build/sync-phosh-20261129 src/home.c src/overview.c

# 真构建（chroot，meson + ninja + 两个单测；免密 dispatcher）
bash scripts/build-phosh-fork-tests.sh ~/elden-cache/build/sync-phosh-20261129   # 判据：末尾 RESULT: PASS
```

上机件 = `phosh`/`phosh-common` **0.59.0-1+b1+elden6**（`repack-elden3.sh 6`：解 elden2 的 deb → 只换
`usr/libexec/phosh` → 版本号递增；`dpkg -V` 必须空输出）。

真机验证（无外接键盘）= `scripts/t115-alt-tab-probe.sh` ⇒ **PASS=5 FAIL=0**；读数 `reports/t115-mru-r72-20261210.md`。

键位口径 = `scripts/ux-keybindings.sh check|apply|revert`（本目录改动要求）：
`switch-applications=['<Super>Tab']`、`switch-applications-backward=['<Shift><Super>Tab']`、
`shift-overview-up=['<Alt>Tab']`、`shift-overview-down=['<Shift><Alt>Tab']`、`toggle-application-view=['<Super>a']`。
脚本的 `check` 会先看 `/usr/libexec/phosh` 里有没有 `shift-overview-up` 字符串 —— 旧件（elden2 及以前）里没有，
此时 apply 了也不会有反应，属**前置判据**而不是提示。

## 4 复现

```sh
T=/tmp/t115base; rm -rf $T; mkdir -p $T
git -C ~/elden-cache/build/sync-phosh-20261129 archive HEAD | tar -x -C $T
patch -p1 -d $T < patches-userland/phosh-T115-alt-tab-r72/0001-home-focus-app-switcher-not-app-search.patch
patch -p1 -d $T < patches-userland/phosh-T115-mru-r72/0002-home-step-through-running-windows-with-alt-tab.patch
```
