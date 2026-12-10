# r72 lane D — 壳层/应用层定因：bettbox 双图标 + 无文本选择手柄/浮动工具栏（2026-12-10）

**一句话**：两条都不是「缺能力」而是「定位/归属」问题 —— ① 双图标 = 同一个 app_id 挂了两份 `.desktop`（**已实测**：`bettbox.desktop` 手写件无 `StartupWMClass` + 包内 `Bettbox.desktop` 有），转圈 = phosh 的 splash（图标+`GtkSpinner`）拿不到 toplevel 后等 27 s 超时；② 文本选择手柄/浮动气泡 **GTK3/GTK4 都自带**（门是「事件设备 source == TOUCHSCREEN」+ 应用是否真用 GTK 画文字），phosh 壳层零实现、phoc 协议面齐 ⇒ 缺口在「应用自绘」这一层，不在桌面壳。本 lane 只读，未上机、未改仓外文件。

## 1. 两行表

| 问题 | 层级 | 文件:行 / 上游链接 | 本机可改 还是 上游缺能力 | 真机最小判据（一条命令） |
|---|---|---|---|---|
| bettbox 程序栏 2 图标 + 一个转圈不加载 | 应用条目（`.desktop` 注册）+ phosh splash | `~Bettbox/linux/CMakeLists.txt:22`（`APPLICATION_ID=com.appshub.bettbox`）、`~Bettbox/linux/packaging/deb/make_config.yaml`（`startup_wm_class`）、phosh `src/app-list-model.c:219-224`、`src/util.c:75-83`、`src/ui/splash.ui`（`GtkSpinner`）、`src/app-tracker.c:32-34`（`STARTUP_TIMEOUT 5` / `×0.9`） | **本机可改**（删掉非包内那份 `.desktop`；无需重编任何二进制） | `ssh root@192.168.7.1 'ls -1 /usr/share/applications/*[Bb]ettbox* ~elden/.local/share/applications/*[Bb]ettbox* 2>/dev/null; grep -H -E "^(Exec|StartupWMClass|StartupNotify)=" /usr/share/applications/*[Bb]ettbox*.desktop; dpkg -S /usr/share/applications/*[Bb]ettbox*.desktop'` |
| 选中文本无安卓式手柄 + 浮动工具栏 | ①GTK 客户端自绘 / ②phosh 壳层 / ③phoc 协议 | ① GTK4 `gtk/gtktext.c:2979-2980`、`:6514-6600`、`gtk/gtktextview.c:5848`；GTK3 3.24 二进制 `touch-selection` ×53 ②phosh 源码 `grep -c 'selection toolbar'`=0 ③phoc `src/desktop.c:683`、`src/server.c:29` | **上游已有能力（①③），壳层不需要做**；仅「跨应用系统级工具栏」= 上游 open（OSK 侧） | `ssh root@192.168.7.1 'strings /usr/lib/aarch64-linux-gnu/libgtk-4.so.1 \| grep -c touch-selection; strings /usr/lib/aarch64-linux-gnu/libgtk-3.so.0 \| grep -c touch-selection'` |

## 2. 证据段

### 2.1 bettbox 双图标：可能的来源一共 3 个，本机命中第 1 个

| # | 来源 | 本机判定 |
|---|---|---|
| S1 | **两份 desktop id 同时存在**（Linux 文件名大小写敏感 ⇒ `bettbox.desktop` 与 `Bettbox.desktop` 是两个 id，不是覆盖关系；跨目录同名才去重） | **命中**（机检实测，`TASKS/next/T119.md`）：`bettbox.desktop` = `Exec=/usr/bin/Bettbox`、**无** `StartupWMClass`（历史手写件，1.19.8 时代 `dpkg -L bettbox \| grep desktop` = 0 命中，图标注记）；`Bettbox.desktop` = `Exec=Bettbox %U` + `StartupWMClass=com.appshub.bettbox` + `StartupNotify=true`（包内件，`make_config.yaml` 的 `startup_wm_class`/`startup_notify`） |
| S2 | 单一 `.desktop` 但窗口 app_id ≠ 条目里的 `StartupWMClass` | **排除**：Flutter 侧 `g_set_prgname(APPLICATION_ID)`（`~Bettbox/linux/my_application.cc:176`）⇒ Wayland `app_id` = `com.appshub.bettbox`，与包内条目的 `StartupWMClass` 完全一致 |
| S3 | 一个 `Exec` 拉起第二个不同 app_id 的窗口（wrapper 脚本/`--restart`/`.dev` variant） | **排除**：`my_application.cc:61-64` 有 `main_window` 单实例卫兵；`.dev` 只在 `APP_DEV` 构建才出现（`CMakeLists.txt:24`），设备装的是 release deb |

**为什么「无 WMClass 那个」看起来在转圈**：phosh 的窗口→条目映射顺序 = `app_id.desktop` → `StartupWMClass` → `Exec` → rev-DNS 尾段 → 全部小写（`src/util.c:75-108`），映射表在 `src/app-list-model.c:219-224` 由 `g_desktop_app_info_get_startup_wm_class()` 建。`bettbox.desktop` 没有 `StartupWMClass`，`bettbox` ≠ 任何 desktop id，也 ≠ `Exec`（`/usr/bin/Bettbox` 不是 `com.appshub.bettbox`）⇒ 该条目**永远拿不到任何 toplevel**。
点击它 → `StartupNotify` 缺省 false ⇒ phosh 连 splash 都不建（`src/app-tracker.c:560-562` 直接 return），启动的进程走 GApplication 单实例语义；点击包内那份 → `StartupNotify=true` ⇒ 建 splash（`src/splash-manager.c:150-181`，模板 `src/ui/splash.ui` = 应用图标 + `GtkSpinner active=1`）→ 该 splash 只有 `app-ready`（客户端经 `gtk_shell1.set_startup_id`，phoc `src/gtk-shell.c:365-375`）才收（`src/splash-manager.c:98-121`），否则 5 s 间隔 × `STARTUP_TRACKED_TIMEOUT`（=0.9×30 s，`src/app-tracker.c:32-34`）后走 `app-failed` 收掉 ⇒ **最长约 27–30 s 的整屏转圈**，正是用户描述的「转圈不加载」。

**最小修法**（只写一个文件，不重编）：
```sh
# 唯一动作：删掉不属于任何包的那份手写条目，保留 deb 里的 Bettbox.desktop
sudo rm -f /usr/share/applications/bettbox.desktop    # dpkg -S 该路径应无输出（非包内件）
update-desktop-database /usr/share/applications 2>/dev/null || true   # 可选；phosh 有 GAppInfoMonitor 自动刷新
```
不要改包内 `Bettbox.desktop`（升级 deb 会被覆盖）；不要再手写第二份。

### 2.2 文本选择手柄 + 浮动工具栏：三层定位（现态 / 缺在哪 / 上游有没有人做）

| 层 | 现态 | 缺在哪 | 上游有没有人做 |
|---|---|---|---|
| ① GTK（客户端自绘） | **有**。GTK4：`touch_handles_enabled`（`gtk/gtktext.c:2982`、`gtk/gtktextview.c:5915`）+ `touch-selection` 气泡（`gtk/gtktext.c:6537`、`gtk/gtktextview.c:9673`，剪贴板动作按钮 `gtk/gtktext.c:6490-6520`）。GTK3 3.24：同一套气泡在二进制里（宿主 3.24.32 `strings libgtk-3.so.0 \| grep -c touch-selection` = **53**） | **不是开关问题**：没有任何 `GtkSettings` 键控制手柄（唯一相近的 `gtk-enable-primary-paste` 只管 PRIMARY 中键粘贴，`gtk/gtksettings.c:912-917`，只是 `org.gnome.desktop.interface gtk-enable-primary-paste` 的镜像）。唯一门 = 事件设备 `gdk_device_get_source() == GDK_SOURCE_TOUCHSCREEN`（`gtktext.c:2979-2980`、`gtktextview.c:5848`）——触屏上按手指长按就出，鼠标不出 | **已实现**（GTK3 3.24 / GTK4 4.x） |
| ② phosh（壳层） | **零实现**：0.59 源码无 selection toolbar / text handle 代码（`grep -rn "selection" src/` 命中全是 quick-setting/home 的无关项）；phosh 是 GTK3 壳，看不到客户端窗口内容 | 安卓式「系统级浮动工具栏」在 Wayland 里**没有数据来源**：壳层能拿到剪贴板（`ext-data-control-v1`）但拿不到「选中了哪一段/光标在哪」。唯一系统级入口 = **OSK（stevia）**：0.59 有 `src/pos-clipboard-manager.c:23`（`ext_data_control_manager_v1`）+ **只有粘贴**按钮（`src/ui/input-surface.ui:126`、`src/ui/completion-bar.ui:11` 的 `win.clipboard-paste`） | **部分**：粘贴已有；**复制 = open**（`https://gitlab.gnome.org/guidog/phosh-osk-stub/-/issues/42`，作者 2025 帖里明说「copy 是另一个 MR，且与 app/工具包自己的 context menu 或 drag handle 正交」，`https://social.librem.one/@agx/113107133276056351`，访问 2026-12-10；GitLab 页面被 Anubis 挡，内容取自该帖引文） |
| ③ phoc / wlroots（协议） | **齐**：`wlr_primary_selection_v1`（`src/desktop.c:683-684`）、`wlr_data_control_v1`（`desktop.c:755`）、`wlr_ext_data_control_v1`（`src/server.c:29`）、`gtk_shell1.set_startup_id`（`src/gtk-shell.c:365`） | **无协议缺口**：手柄/气泡都是客户端自绘，壳层不需要新协议；seat 只要把触屏报成 `wl_touch` 即可（本机触屏可用，手势功能在用同一路事件） | **无人在做（也不需要）** |

**推论（写给下一手）**：用户看到的「没有手柄」最可能不是 GTK 坏了，而是**测的应用不享用 GTK 这套**——Firefox（Gecko 自绘）/ Flutter（bettbox、PiliPlus 自绘）/ 部分 Chromium 系同样自绘。判别只需一次目视：**长按一个 GTK 原生输入框**（phosh 应用抽屉的搜索框、`gtk3-widget-factory`），出手柄 ⇒ GTK 层没坏，缺口在该应用；不出 ⇒ 才轮到查 touch 事件源。

## 3. 若要自己做，最小件清单（≤5）

1. `sudo rm /usr/share/applications/bettbox.desktop`（保留包内 `Bettbox.desktop`）—— 双图标的唯一必要动作。
2. `scripts/ux-probe.sh` P4 补两处：用户目录加 `~elden/.local/share/applications`（现只查 `/root/...`，见 `scripts/ux-probe.sh:57`）、并打印 `$XDG_DATA_DIRS` 各根下的命中（现在只看一个系统目录）。
3. `scripts/bettbox-desktop-dedupe.sh --check|--apply`：`dpkg -S` 认领判定 + 幂等删除 + 输出保留条的 `StartupWMClass`，给 `deploy-desktop-shell.sh` 当门。
4. 安卓式手柄/工具栏若真要做：**只在 stevia 侧加**「复制 = 向焦点面发 Ctrl+C」按钮（粘贴路径已存在 `src/pos-clipboard-manager.c`），并按 issue #42 口径提 MR。
5. **不要**动 phosh/phoc：手柄与气泡是客户端自绘，壳层改不出效果（改动会白费一轮重编 + 上机）。

## 4. 诚实边界

- 主机 `~/Bettbox` 是 **1.19.8** 源码树（deb 包配置与 1.20.3 同名），设备跑 1.20.3；`APPLICATION_ID`/`g_set_prgname`/`startup_wm_class` 三处与打包字段一致，但**未对 1.20.3 二进制逐一复核**。
- 「转圈」的 27–30 s 上限是读 phosh 0.59 源码得出的上界（`STARTUP_TIMEOUT 5`、`×0.9`）；**哪一份条目在转圈、转圈持续多久**需真机一条 `journalctl --user -b -o cat | grep -E "Adding splash|didn't present a toplevel|timed out|Removing splash"` 定案。
- GTK 侧结论基于本地 GTK4 **4.22.4** 源码 + 宿主 GTK3 **3.24.32** 二进制；设备是 gtk4 **4.18.6** / gtk3 **3.24.49**（`out/forky-vs-minimal/raw/o.txt:802,805`）⇒ 上表第 1 行的 `strings \| grep -c touch-selection` 判据必须在设备上跑一次才算现态。
- 本 lane 未上机、未联网改动任何站点；外部仅两条只读引用（访问日 2026-12-10）。
