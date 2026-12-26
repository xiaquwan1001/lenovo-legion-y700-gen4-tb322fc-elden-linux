# GTK / GNOME 桌面工具箱（GNOME/gtk，参照组：freedesktop 桌面上游面）

## 现态（2026-12-22 整理；上游读数取 2026-12-18/19 既有报告，未重查）

- 上游：<https://gitlab.gnome.org/GNOME/gtk>（GTK 4.25.2）。
- 相关在轨件（严格区分“我方改动”与“上游自己在推”）：
  - **GTK!10010** `Draft: Add GdkCustomSurface interface`（author guidog，Draft/opened，updated `2026-12-18T10:22Z`，22 notes，head `4718cff0`，head pipeline failed；依赖 GTK!9851 Draft；跟踪 GTK#2132 / phosh#65）——**guidog 自己的 Draft**，不是我方补丁；本地 fork 只是基于它做测试，**不得叠在它上面提交**。
  - **GTK!10314** `Draft: Insets, take 1`（opened Draft）——**上游自己的 insets 工作**；guidog 在 phosh#966 note 2953836 点名“app 能延伸到栏下要等 GTK 实现 insets”；非我方补丁，只做跟踪。
  - **wmww/gtk4-layer-shell#134**（GitHub，open 0 comments，created 2026-12-17）——我方 issue；无回复，等待中。

## 本地改动分类

来源：本地 fork `~/src/gtk10010`（分支 `rebase10010`，HEAD `856140ec`，上游 `origin/main` `b1bd0fe6`）与 `~/src/gtk4-layer-shell`（tag `1.3.0`），备料已入库 `phosh/patches/`。

| 本地件 | 内容 | 分类 | 是否可投 | 判据 / 阻塞 |
|---|---|---|---|---|
| `phosh/patches/wayland-nav-gdk-20261219/0001-gdk-wayland-add-wp-navigation-intent-v1.patch`（10 文件 +347；代码面 9 文件 +161 + vendored XML 186） | GDK Wayland 绑定 `wp_navigation_intent_v1`：`GdkSurface::navigation-intent` 信号 + `gdk_surface_set_navigation_availability()`；本地 fork 编译 `1673/1673`、`nm -D` 三符号导出 | Wayland 导航意图的 GTK 客户端侧实现（与 protocol #343 同轴） | **暂不投** | 依赖 `wayland-protocols #343` 收口（协议还没进 upstream）；GTK 公开 API 形状（放 `GdkSurface` 还是 `GdkToplevel`、enum 命名/`Since`）需维护者表态；且 GTK 的 AI 政策/披露口径未决；未做运行时真往返（无 v2 合成器） |
| `~/src/gtk10010` 本地 fork（`git diff` 9 文件 +161，另含未跟踪 vendored XML/构建件） | 上述 GDK 补丁的开发/编译树；带基于 guidog `origin/mr10010` 的本地测试提交 | 本地开发树 | — | 上游补丁须基于干净 `origin/main`（已 `git apply --check` rc=0），不依赖 !10010 |
| `~/src/gtk4-layer-shell`（4 文件 +12/−4） | layer-shell 库本地修改（对应 `wmww/gtk4-layer-shell#134`） | 外部库补丁/探针 | **否（等待上游）** | issue `#134` 无回复；与 #966/GTK insets 不同轴，不并入 |
| GTK!10314 insets / GTK!10010 custom surface | 上游自身项目 | 依赖跟踪（非我方产出） | — | 只读跟踪；不复制、不抢先做替代实现 |

## 投递前置 / 待办

- [ ] 不新建 `armlinux-gtk` 子仓；GTK 备料统一挂本索引（跨 freedesktop/桌面上游面），补丁仍在 `phosh/patches/wayland-nav-gdk-20261219/`。
- [ ] GDK 导航意图补丁：等 `wayland-protocols #343` 有协议层结论 + 用户放行 + 重跑 `upstream-gate` 后再谈 MR；公开 API 形状先向 GTK 维护者问清（`phosh/gtk/wayland-nav/reports/gtk-qt-outreach-targets-20261219.md`）。
- [ ] GTK!10314 / !10010 只跟踪；若 #966 的“延伸到栏下”推进，按上游 insets 依赖记录，不另起我方实现。
- [ ] `gtk4-layer-shell#134` 等维护者回复，不追加评论。

## 证据指针

- `phosh/patches/wayland-nav-gdk-20261219/README.md`
- `phosh/gtk/wayland-nav/reports/gtk-nav-gdk-patch-20261219.md`
- `phosh/ux/nav-343/reports/wayland-toolkit-design-20261219.md`（§2 GTK 侧）
- `phosh/gtk/wayland-nav/reports/gtk-qt-outreach-targets-20261219.md`
- `device/reports/review-r142-20261219.md`、`device/reports/review-r134-20261219.md`（干净 base apply / 编译实证）
- `phosh/ux/nav-343/reports/wayland-343-reconcile-toolkit-plan-20261219.md`
