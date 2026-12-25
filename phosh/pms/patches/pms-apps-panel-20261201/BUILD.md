# 「Apps」面板（p-m-s 0.59.0）—— 构建 / 自测记录

出件：`0001-apps-panel-Add-Apps-panel-with-per-app-subpages.patch`（单 commit `16690cc`，基于
`build/pms-0.59.0/` 原树，`git apply --check` 干净；
sha256 `e4c7ff0a640199025f7e92592bdd34ab538bf5ee7e2c98d09ba03f3e6cfbefef`）。
源码副本（本轮实编用）：`/tmp/pms-apps`；打补丁验收副本：`/tmp/pms-apps-check`；
format-patch 生成用 git 树：`/tmp/pms-apps-git`。

## 0. 本轮改了什么（7 文件 / +447 行，全为新增）

| 文件 | 行 | 内容 |
|---|---|---|
| `src/ms-apps-panel.c` | +373 | `MsAppsPanel`：`g_app_info_get_all()` 枚举 → 每 app 一行（图标 + 名字 + `go-next`），点击 push 子页；子页 = `AdwSwitchRow`「Mobile Friendly」+「Reset to Default」行（仅非默认时可见）+ 空「Notifications」占位 group；读写 `mobi.phosh.shell` 的 `force-adaptive` strv，监听 `changed::force-adaptive` 回读，`AdwToast` 回执 |
| `src/ms-apps-panel.h` | +17 | 类型声明 |
| `src/ui/ms-apps-panel.ui` | +30 | `AdwToastOverlay` → `AdwNavigationView` → 根页 `AdwPreferencesPage`/`AdwPreferencesGroup#apps_group` |
| `src/ui/ms-window.ui` | +22 | 栈页 `name=apps` / title `Apps` / icon `applications-symbolic` + keywords（就在 Overview 之后） |
| `src/meson.build` | +2 | 源列表 |
| `src/mobile-settings.gresource.xml` | +1 | `ui/ms-apps-panel.ui` |
| `src/ms-main.c` | +2 | include + `g_type_ensure (MS_TYPE_APPS_PANEL)` |

后端只碰既有 key：`PHOSH_SHELL_SCHEMA_ID "mobi.phosh.shell"` + `FORCE_ADAPTIVE_KEY "force-adaptive"`；
**不新增 gsettings key、不动 polkit、不改 shell**。

## 1. 环境（现查）

```
$ pkg-config --modversion libadwaita-1 gtk4 glib-2.0
1.9.1
4.22.4
2.88.0
$ meson --version; ninja --version
1.10.1
1.13.2
```

pms 0.59.0 的版本门是 gtk4 `>= 4.22.0` + libadwaita `>= 1.9`（`build/pms-0.59.0/meson.build:24,29`）。
本机 gtk/adw 满足，**但一批 dev 包没装**（只有运行库/无头文件或不存在）：

```
$ for p in accountsservice json-glib-1.0 libfeedback-0.0 libnm libportal libportal-gtk4 \
           phosh-plugins phosh-settings polkit-gobject-1 yaml-0.1 gsound gnome-desktop-4 \
           gmobile libcellbroadcast-0.0 libgvc; do
    printf "%-24s %s\n" "$p" "$(pkg-config --modversion $p 2>/dev/null || echo MISSING)"; done
accountsservice          MISSING
json-glib-1.0            MISSING
libfeedback-0.0          MISSING
libnm                    MISSING
libportal                MISSING
libportal-gtk4           MISSING
phosh-plugins            MISSING
phosh-settings           MISSING
polkit-gobject-1         MISSING
yaml-0.1                 MISSING
gsound                   MISSING
gnome-desktop-4          MISSING
gmobile                  MISSING
libcellbroadcast-0.0     MISSING
libgvc                   MISSING
```

按任务口径**没有**自行 `apt install`（`libaccountsservice-dev` 等 13+ 个 `-dev` 包需要装；另有
`libadwaita-1 >= 1.9` 在 trixie/sid sysroot 里都是 1.7.6，见 `archive/20261219-reports-old/pms-0.59-build-20261130.md` §2）。

## 2. 任务指定的原生构建：**环境阻塞**

```
$ meson setup /tmp/pms-apps-build /tmp/pms-apps --prefix=/tmp/pms-apps-prefix
...
Run-time dependency accountsservice found: NO (tried pkgconfig and cmake)

pms-apps/meson.build:33:22: ERROR: Dependency "accountsservice" not found, tried pkgconfig and cmake
（RC=1，日志 /tmp/pms-apps-build/meson-logs/meson-log.txt）
```

`meson compile -C /tmp/pms-apps-build` / `meson test -C /tmp/pms-apps-build`：**N/A（setup 未过，无 build 目录可编/可测）**。

## 3. 实际做到的编译级验证（原始输出）

### 3.1 交叉树（仓内 trixie arm64 sysroot + `meson`/`ninja` 真实工程）

工程配置解析通过（证明 `src/meson.build` 源列表、`mobile-settings.gresource.xml` 文本合法）：

```
$ meson setup /tmp/pms-apps-build-cross /tmp/pms-apps \
      --cross-file /tmp/cross-pms.ini --prefix=/tmp/pms-apps-prefix \
      -Dgcc-panels=false -Dintrospection=false -Dman=false
phosh-mobile-settings 0.59.0
    Use GCC panels  : NO
  User defined options
    Cross files     : /tmp/cross-pms.ini
Found ninja-1.13.2 at /usr/bin/ninja        # 成功
```

新增 TU 在本工程内**编过**（这是本轮最关键的一条：`MsAppsPanel` 的 gresource 模板、源列表注册、
信号/属性 API 都被真实 meson 目标吃进去了）：

```
$ rm -f /tmp/pms-apps-build-cross/src/libms.a.p/ms-apps-panel.c.o
$ ninja -C /tmp/pms-apps-build-cross src/libms.a.p/ms-apps-panel.c.o
[1/1] Compiling C object src/libms.a.p/ms-apps-panel.c.o
RC=0  →  src/libms.a.p/ms-apps-panel.c.o (61696 B)
```

整树 `ninja -k 0` 仍失败，但**失败只在 3 个未改动的既有文件**（0.59 要 adw 1.9 / gtk 4.22，
trixie sysroot 只有 adw 1.7.6 / gtk 4.18；成因已在 `archive/20261219-reports-old/pms-0.59-build-20261130.md` §2.2 记录）：

```
$ ninja -C /tmp/pms-apps-build-cross -k 0     # RC=1，33 条 error
$ grep -E "^FAILED:" /tmp/ev-cross-build.log
[code=1] src/libms.a.p/ms-updates-panel.c.o      (GtkSvg / gtk_svg_*)
[code=1] src/libms.a.p/ms-window.c.o             (adw_view_stack_page_*section*)
[code=1] src/libms.a.p/ms-panel-switcher.c.o     (AdwSidebar*)
```

### 3.2 直接用本机 gtk4 4.22.4 / adw 1.9.1 编译新增 TU（pms 0.59 的目标栈）

```
$ cc -c src/ms-apps-panel.c -o /tmp/ms-apps-panel.o \
     -I. -Isrc -I/tmp/pms-apps-build-cross \
     $(pkg-config --cflags gtk4 libadwaita-1 gio-unix-2.0) \
     -Wall -Wextra -Wno-unused-parameter
RC=0  →  /tmp/ms-apps-panel.o (19568 B)，0 warning 0 error
```

同一条命令在**补丁打上去的原树副本**上再跑一遍也 RC=0（`/tmp/pms-apps-check`），
且 `git apply` 后 `diff -r` 与实编树完全一致 ⇒ 补丁自带自足、不是靠临时改动才编过。

> 记录一条踩坑：`adw_action_row_set_activatable()` 在 adw 1.9.1 里**不存在**（只有
> `adw_action_row_set_activatable_widget()`），占位行用
> `gtk_list_box_row_set_activatable (GTK_LIST_BOX_ROW (row), FALSE)`。

### 3.3 补丁自带检查

```
$ grep -c force-adaptive src/*.c
src/ms-apps-panel.c:4                          # 读写 + 信号 + 说明，唯一新增引用点

$ grep -rn "gschema\|keyfile" src/ms-apps-*
（空）                                          # 没有新的 schema / keyfile 定义

$ grep -rn "set_strv\|get_strv" src/ms-apps-panel.c
   g_settings_get_strv / g_settings_set_strv   # 只读写既有 force-adaptive strv
```

`git apply --check` 到 `build/pms-0.59.0` 干净副本：通过（`src/ms-apps-panel.c/.h`、
`src/ui/ms-apps-panel.ui`、`src/ui/ms-window.ui`、`src/ms-main.c`、`src/meson.build`、
`src/mobile-settings.gresource.xml` 7 个文件）。

## 4. 做不了的验收项（环境所限，需人工/上机）

1. **`meson compile` 整树 rc=0**：缺 13+ 个 `-dev` 包（见 §1），本机 sysroot 的 adw 只有 1.7.6。
   补法（需用户/父代理裁）：`apt install libaccountsservice-dev libjson-glib-dev libfeedback-dev
   libnm-dev libportal-dev libgsound-dev libgnome-desktop-dev libpolkit-gobject-1-dev libyaml-dev
   gmobile-dev ...`（一次装齐后重跑 §2 命令）。
2. **`meson test`**：依赖上面的 build（`tests/meson.build` 里的 12 个单测要先编出可执行文件）。
   交叉树能列出测试名（`meson test --list` → 15 条：3 条 schema/appstream 校验 + 12 条 `unit - ...`），但跑不了。
3. **起窗目视（`xvfb-run` 也不行）**：需要 ①能链出的 `phosh-mobile-settings` ②`mobi.phosh.MobileSettings`
   schema ③`mobi.phosh.shell` schema——本机只有 `sm.puri.phosh`（旧名）等零散 schema，
   `gsettings list-schemas | grep -c "^mobi.phosh.shell$"` → `0`（只有 `mobi.phosh.shell.{brightness,cell-broadcast,plugins}`
   这几个子 schema），`g_settings_new("mobi.phosh.shell")`
   在本机会 `GLib-GIO-ERROR: Settings schema 'mobi.phosh.shell' is not installed` 直接 abort
   （与 `ms-overview-panel.c` 等既有面板同样是裸 `g_settings_new`，口径一致）。

### 需设备窗 / 人在场目视的清单

- 侧栏出现 **Apps** 项（图标 `applications-symbolic`）、搜索「Notifications」「Adaptive」能命中。
- 列表 = 每 app 一行（图标 + 名字、按名排序），点行进子页，右上角 back 能回列表。
- 子页：开关 ON → `gsettings get mobi.phosh.shell force-adaptive` 里出现该 desktop id；
  OFF → 消失；Reset 行只在非默认时可见、点击后 id 消失并弹「Mobile friendly override removed」。
- 外部 `gsettings set mobi.phosh.shell force-adaptive "[...]"` 时子页开关与 Reset 行**跟着变**（`changed::` 回读）。
- 真生效：返回 phosh，该 app 出现在移动应用网格（`app-grid.c` 已监听 `changed::force-adaptive`）。
- 布局：子页自身的 `AdwHeaderBar`（back）+ 主窗 header bar 双层的观感是否可接受（draft MR 评审点）。

## 5. 复现命令（依赖装齐后）

```sh
build-slot take y700-elden:pms-apps --jobs 8
rm -rf /tmp/pms-apps && cp -a build/pms-0.59.0 /tmp/pms-apps
cd /tmp/pms-apps && git apply /home/xuqianhui/y700-elden/patches-userland/pms-apps-panel-20261201/0001-apps-panel-Add-Apps-panel-with-per-app-subpages.patch
cd -
meson setup /tmp/pms-apps-build /tmp/pms-apps --prefix=/tmp/pms-apps-prefix
meson compile -C /tmp/pms-apps-build
meson test -C /tmp/pms-apps-build
xvfb-run -a /tmp/pms-apps-build/src/phosh-mobile-settings   # 或本机直接起窗
build-slot drop
```

## 8. 父代理复核（2026-12-01 07:1x）

- **版权头修正**：原稿两处 `Copyright (C) 2026 Phosh.mobi e.V.` 是错的（我们不是 Phosh.mobi e.V.）⇒ 改 `Copyright (C) 2026 Qianhui Xu`；
  commit 重打为 `16690cc`，补丁 sha256 = `e4c7ff0a…befef`，文件名大小写随 `format-patch` 落为 `0001-apps-panel-Add-…patch`。
- **父代理独立复跑**：`git -C build/pms-0.59.0 apply --check <patch>` = **rc=0**（7 个文件全绿）。
- **未做**：完整 `meson compile`（缺 15 个 dev 包，见 §1；不许自行 `apt install`）与 UI 目视（需设备窗/人在场）。
- 结论：**可作为 draft MR 的备件，投递前仍需用户过目正文**（T79）。

## 9. 完整编译：为什么这一轮仍没做（2026-12-01 07:5x，用户「全部允许」后现查）

试过「装齐依赖再编」，结论 = **主机上装不齐**，所以**没有**动 `apt install`（避免无产出的系统改动）：

| 缺的 pkg-config 模块 | 对应 Debian/Ubuntu 包 | 可用性（`apt-cache policy`） |
|---|---|---|
| `accountsservice` `json-glib-1.0` `libfeedback-0.0` `libnm` `libportal{,-gtk4}` `polkit-gobject-1` `yaml-0.1` `gsound` `gnome-desktop-4` `gmobile` `libgvc` `libcellbroadcast-0.0` | `libaccountsservice-dev` `libjson-glib-dev` `libfeedback-dev` `libnm-dev` `libportal{,-gtk4}-dev` `libpolkit-gobject-1-dev` `libyaml-dev` `libgsound-dev` `libgnome-desktop-4-dev` `libgmobile-dev` `libgvc-dev` `libcellbroadcast-dev` | **全部有候选**（可装） |
| **`phosh-plugins` ≥0.54 / `phosh-settings` ≥0.40** | 只有 Ubuntu 的 `libphosh-0.45-dev` | **装不上**：`dpkg -c libphosh-0.45-dev_0.54.0-1_amd64.deb` 只提供 `libphosh-0.45.pc`，**没有** `phosh-plugins.pc` / `phosh-settings.pc`（这两个 .pc 由 phosh 源码树内部生成，发行版不打进 dev 包） |

⇒ 要做到「主机完整 `meson compile` 绿」，必须**先在主机编一份 phosh（≥0.54）**把两个 .pc 装出来，或者进容器
（仓内 `archive/20261219-reports-old/build-env-cross-vs-podman-20261128.md` 的路线）。两条都比「一份 draft MR 的编译级验证」贵得多，
且**真正的目标环境是设备**（设备栈 GTK 4.18.6 / adw 1.7.6 ⇒ 连 0.59 都跑不了，见 `archive/20261219-reports-old/pms-0.59-build-20261130.md` §2）。

**已做的替代验证（真实、可复核）**：新 TU 在真实 meson/ninja 工程里编过（§3.1，`RC=0`，0 warning）；
`gtk4-builder-tool validate` 对两个 .ui 返回「找不到模板父类型 MsPanel/AdwApplicationWindow」= 预期（模板类未注册），
**不作为判据**。UI 行为验证仍需：设备窗目视，或主机装 phosh 后起 `phosh-mobile-settings`。

**下一轮若要做完整编译**：① 主机编 phosh 0.54+（出 `phosh-plugins.pc`/`phosh-settings.pc`）或 ② 用 podman 容器（trixie+adw1.9 backport）。
两条都要单独立项，别顺手做。
