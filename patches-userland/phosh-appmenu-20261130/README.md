# phosh app-grid 长按菜单：Mobile Friendly 标记 + 无 gnome-software 的卸载兜底（2026-11-30）

> 基线 = 上游 **v0.59.0**（`build/sync-phosh-20261129`，git HEAD `d587ead`）。
> 本目录 = 两枚独立可 apply 的补丁 + 设备侧 helper + 上机/回滚说明。
> 产物 = `out/phosh-appmenu-20261130/`（phosh + libphosh-0.45.so.0 + helper + SHA256SUMS）。
> 报告 = `archive/20261219-reports-old/phosh-appmenu-20261130.md`。

## 1. 现状（实测真值）

设备 = y700 平板，Debian + phosh **0.59.0**（`/usr/libexec/phosh`），未装 gnome-software
（`command -v gnome-software` 为空）。需求：应用网格长按图标的菜单里要有
**「标记为适合移动应用」** 与 **「卸载」** 两项。

| 现状 | 证据 |
|---|---|
| `src/ui/app-grid-button.ui` 已有 `Uninstall` 项（action `app-btn.uninstall`，`hidden-when=action-disabled`） | 上游 v0.59.0 源码 |
| `src/app-grid-button.c::phosh_app_grid_button_init()` 里 `have_gnome_software = phosh_util_have_gnome_software (FALSE)` | 同上 `:630` |
| 无 gnome-software ⇒ `uninstall` / `view-details` 两个 action **恒 disabled** ⇒ `hidden-when=action-disabled` 把菜单项藏掉 | `:649-671` |
| 「mobile friendly」在 phosh 里 = adaptive：`src/app-grid.c::filter_adaptive()` 认 `X-Purism-FormFactor` 含 `mobile;`、`X-KDE-FormFactor` 含 `handset;`、以及 gsettings **`mobi.phosh.shell force-adaptive`**（strv，存 desktop file id） | `src/app-grid.c:302-328` |
| 设备现值 `force-adaptive=@as []`、`app-filter-mode=['adaptive']`（网格上有「Show Only Mobile Friendly Apps」按钮） | 父代理实测 |

两个根因：
1. **标记 mobile friendly 没有 UI**：`force-adaptive` 只能 `gsettings set` 改，长按菜单没有入口。
2. **卸载被 gnome-software 硬绑定**：`uninstall_activated()` 走 appstream-id + `gnome-software --uninstall`，
   没装 gnome-software 时 action 从一开始就 disabled，用户看不到菜单项。

## 2. 改法

### 2.1 `0001` — Mark/Unmark as Mobile Friendly（`src/ui/app-grid-button.ui` + `src/app-grid-button.c`）

- UI 新增两项（沿用 `hidden-when=action-disabled`，两项按状态互斥只显示一项）：
  `Mark as Mobile Friendly` → `app-btn.mobile-friendly-add`；
  `Unmark as Mobile Friendly` → `app-btn.mobile-friendly-remove`。
- 实现：读 `g_settings_new("mobi.phosh.shell")` 的 `force-adaptive`（`g_settings_get_strv`），
  用 `g_settings_set_strv` 增/删本按钮的 `g_app_info_get_id()`。
- 启用态（`update_mobile_friendly_actions()`，在 `set_app_info()` 末尾重算）：
  - `mobile-friendly-add` enabled ⇔ 有 desktop id 且**不在** `force-adaptive` 且 desktop file 自身**不**已 adaptive；
  - `mobile-friendly-remove` enabled ⇔ 有 desktop id 且**在** `force-adaptive`；
  - desktop file 自身已 `X-Purism-FormFactor=mobile;` 或 `X-KDE-FormFactor=handset;` ⇒ 两项都 disabled
    （已天然 adaptive，标记无意义，代码里有注释）；
  - desktop id 为空（某些 GAppInfo）⇒ 两项都 disabled（fail-safe）。
- 不改 `app-grid.c`：它已监听 `changed::force-adaptive` 并 refilter，写入后自动生效。
- 注意：判据/实现刻意与 `app-grid.c::filter_adaptive()` 同源（同 key、同 `strcasestr` 语义）；
  因为 `g_ascii_strcasestr()` 在 GLib 里**不存在**（首版写错、编不过），最终用
  `g_ascii_strdown()` + `g_strstr_len()` 实现大小写不敏感子串匹配，避免 `_GNU_SOURCE`/`strcasestr()`。

### 2.2 `0002` — 无 gnome-software 时走本地 helper 卸载（`src/app-grid-button.c`）

- `uninstall_activated()`：gnome-software 存在时**保持现状**（appstream-id + `gnome-software --uninstall`）；
  不存在时 `g_spawn_async` 调 `elden-app-uninstall <desktop-id>`（`G_SPAWN_SEARCH_PATH`），
  失败则用 `phosh_shell_show_notification_for_app()` 报「Can't uninstall application」。
- `phosh_app_grid_button_init()`：`!have_gnome_software` 分支里若 `g_find_program_in_path("elden-app-uninstall")`
  命中，则把 `uninstall` action 置 enabled（**不再**依赖 AppStream 缓存 ready；helper 走 dpkg，不需要 metainfo）。
- `view-details` 保持禁用：没有 gnome-software 时无意义。

### 2.3 设备侧 helper `elden-app-uninstall`（POSIX sh）

路径：`packaging/elden-userland/extra/usr/local/bin/elden-app-uninstall`（**父代理 2026-11-30 已从 `files/` 迁到 `extra/`**：`files/` = 设备副本逐字比对、禁止手改，仓库新增脚本一律 `extra/`，见该目录 README；附 `extra/README.md` 登记行）。

```
elden-app-uninstall [--dry-run] <desktop-file-id>|</abs/path.desktop>
elden-app-uninstall --selftest
```

流程：XDG 目录（`$XDG_DATA_HOME`、`$XDG_DATA_DIRS`、`/usr/local/share`、`/usr/share`）里找 `.desktop` 真路径
→ `dpkg -S <path>` 得所属包（多包/无主 ⇒ 拒绝，多架构 `pkg:amd64:` 会剥掉）
→ **保护名单**（`PROTECTED_PKGS`，一行一个 glob + 分组注释：phosh/phoc/phosh-osk*/mobi*/elden*/droidloom*/
linux-image*/systemd/udev/initramfs/grub/apt/dpkg/libc6/mesa/wayland/network-manager/modemmanager/bash/coreutils/sudo/zenity…）
命中即拒绝 → `apt-get remove -s -y <pkg>` 模拟，Remv 清单里若有保护包、或 Remv 数 > `ELDEN_UNINSTALL_MAX_REMOVALS`（默认 3）
⇒ 拒绝并打印清单 → `zenity --question`（默认 30 s 超时；无 zenity/无 DISPLAY 一律拒绝）
→ `sudo -n apt-get remove -y <pkg>`（设备 `sudo -n` 实测可用）→ `zenity --info/--error` 呈现结果。

退出码：`0` 成功或 `--dry-run` 给出可行计划；`1` 失败/被拒/用法错；`2` desktop 文件找不到或无 dpkg 归属。

`--selftest` 不碰包管理器：用夹具验证三条纯函数 —— ① desktop id → 路径（`XDG_DATA_HOME`/`XDG_DATA_DIRS`/
绝对路径/不存在四种）；② `dpkg -S` 输出 → 包名（去重、剥 `:arch`、忽略 `dpkg-query:` 诊断行）；
③ 保护名单匹配 + Remv 解析 + 阈值（1/2/3 通过，0/4/17 拒绝）。共 **34 项检查**。

## 3. 判据（全部本轮实跑，原始输出见 `archive/20261219-reports-old/phosh-appmenu-20261130.md` §3 与
`out/phosh-appmenu-20261130/gate*.log`）

| # | 判据 | 结果 |
|---|---|---|
| ① | 补丁对 v0.59.0 `git apply --check` 干净 | 0001 单独 OK / 0002 单独 OK（偏移 −124/−132，无 fuzz）/ 0001+0002 OK |
| ② | `ninja` 全绿 | 535/535，rc=0（4 条 warning 全在既有 `camera-manager.c`） |
| ③ | `file` 产物 = aarch64 | phosh / libphosh 均 `ELF 64-bit LSB ... ARM aarch64` |
| ④ | `readelf -d` NEEDED 对 sysroot 无缺失 | phosh 39/39、libphosh 39/39，missing 0 |
| ⑤ | gresource 能 extract 出两个 label + 两个 action | `Mark as Mobile Friendly`/`Unmark as Mobile Friendly`/`app-btn.mobile-friendly-add`/`-remove` 全中 |
| ⑥ | `nm -D --defined-only libphosh-0.45.so.0` 相对基线零删除 | base 159 / new 159，removed **0**，added 0（新增函数全为 static） |
| ⑦ | helper `sh -n` + `--selftest` + `--dry-run` | `sh -n` OK；selftest PASS(34)；dry-run 三种输入（可行/超阈值/未知 id）分别 rc=0/1/2 |

## 4. 上机步骤（**由父代理执行**，本 lane 未碰设备）

```sh
# 0) 先备份（.pi/AGENT-OPS.md 口径）
ssh root@<y700> 'cp -a /usr/libexec/phosh /usr/libexec/phosh.bak-appmenu-20261130;
                 cp -a /usr/lib/aarch64-linux-gnu/libphosh-0.45.so.0{,.bak-appmenu-20261130}'
# 1) 落二进制（sha256 对照 out/phosh-appmenu-20261130/SHA256SUMS）
scp out/phosh-appmenu-20261130/phosh root@<y700>:/usr/libexec/phosh
scp out/phosh-appmenu-20261130/libphosh-0.45.so.0 root@<y700>:/usr/lib/aarch64-linux-gnu/
# 2) 落 helper（0755）
install -m 0755 out/phosh-appmenu-20261130/elden-app-uninstall \
        root@<y700>:/usr/local/bin/elden-app-uninstall   # 或者 scp 后再 chmod
# 3) 重启 phosh 会话（不是重启服务脚本，按现有 deploy 流程走）：
ssh root@<y700> 'systemctl restart --user phosh.service'   # 或整机重启（会话级组件多，重启更稳）
# 4) 验证（目视 + 读值）：
#    - 长按一个非 adaptive 应用（如 firefox-esr）→ 菜单出现「Mark as Mobile Friendly」；
#    - 点它 → gsettings get mobi.phosh.shell force-adaptive 里出现该 desktop id，网格 refilter；
#    - 再长按 → 变成「Unmark as Mobile Friendly」；
#    - 长按普通应用 → 菜单出现「Uninstall」（此前被隐藏）；
#    - 点 Uninstall → zenity 确认框 → 取消一次确认「取消不卸载」。
```

注意：`/usr/libexec/phosh` 与 `libphosh-0.45.so.0` **必须同批更新**（二进制与库必须同源），
helper 必须在 `PATH` 里（`/usr/local/bin` 在 phosh 会话的 PATH 内；phosh 用 `G_SPAWN_SEARCH_PATH`）。

## 5. 回滚

```sh
ssh root@<y700> 'cp -a /usr/libexec/phosh.bak-appmenu-20261130 /usr/libexec/phosh;
                 cp -a /usr/lib/aarch64-linux-gnu/libphosh-0.45.so.0.bak-appmenu-20261130 \
                       /usr/lib/aarch64-linux-gnu/libphosh-0.45.so.0;
                 rm -f /usr/local/bin/elden-app-uninstall'
# 或走既有打包脚本回滚：
scripts/phosh-install.sh --uninstall      # 回到发行版包
# 再重启会话
```

## 6. 诚实边界 / 已知风险

- **上机目视未做**：本轮全部为静态判定（交叉编 + gresource/nm/readelf + helper 干跑）。
  「长按菜单里真的看得见两项」「点击真的写进 `force-adaptive`」「zenity 弹窗在 phosh 会话里可用」
  = 父代理/人工上机确认。
- **gnome-software 路径未回归**：`have_gnome_software == TRUE` 时的老逻辑（appstream-id + gnome-software）
  只是没改，没在装了 gnome-software 的机器上回归过。
- **`update_mobile_friendly_actions()` 的刷新时机**：只在 `set_app_info()` 里重算。app-grid 收到
  `changed::force-adaptive` 会 refilter（模型变化 → flowbox 子项重绑 → `set_app_info`），因此正常路径没问题；
  但若某天上游改成「不重建/不重绑」，这里就需要自己挂 `changed::force-adaptive` 监听。
- **保护名单是启发式**：`PROTECTED_PKGS` 不可能穷举；它把「误删关键包」的概率压到很低，但
  `apt-get remove -s` 的依赖解算仍是唯一真相（Remv 清单会二次过名单 + 数量阈值）。
  另外 `Remv > 3` 阈值对「卸载带一堆插件的应用」可能过严（会拒绝而不是误删，方向是安全的）。
- **helper 放 `packaging/elden-userland/files/`**：这是派工单指定的路径，但
  `files/` 在仓库 README 里定义为「逐字采自设备的副本，禁止手改」，新增文件按惯例应放
  `extra/usr/local/bin/`。本轮按派工单落 `files/`，MANIFEST.tsv 未登记（`verify.sh` 的 A 段只校验
  MANIFEST→files 方向，因此不会报错）；**建议下一轮迁到 `extra/usr/local/bin/elden-app-uninstall`**。
- **翻译**：新增两条 label 是可翻译字符串，但没动 `po/`（上游投递时由 Weblate 自动生成）。
- **编期 sysroot 变更**：本轮修了 `out/sysroot-sid-arm64` 下 56 个 `.pc` 的 `prefix=/usr` →
  sysroot 绝对路径（原本 233/289 已是绝对路径，剩下 56 个是 glib/pango/gstreamer/gtk4/fontconfig/harfbuzz 一族；
  不改则编到宿主 `/usr/include/glib-2.0` 的 glibconfig）。原件已备份
  `out/phosh-appmenu-20261130/pc-originals-before-prefix-fix.tar.gz`，回滚 = 解回该 tar。

## 7. 复现

```sh
cd /home/xuqianhui/y700-elden
# 独立应用测试
mkdir -p /tmp/pt && (cd build/sync-phosh-20261129 && git archive HEAD src/app-grid-button.c src/ui/app-grid-button.ui) | tar -x -C /tmp/pt
(cd /tmp/pt && git apply --check -v /home/xuqianhui/y700-elden/patches-userland/phosh-appmenu-20261130/0001-*.patch)
# 编译
cp -a build/sync-phosh-20261129 build/phosh-appmenu-20261130-src   # 干净副本（推荐的隔离做法）
build-slot take y700-elden:phosh-appmenu --jobs 12
ELDEN_AARCH64_SYSROOT=$PWD/out/sysroot-sid-arm64 meson setup build/phosh-appmenu-20261130-src/_b \
  --cross-file /tmp/phosh059-cross.ini -Dtests=false -Dgtk_doc=false -Dman=false \
  -Dtools=false -Dintrospection=false -Dvapi=false -Dbindings-lib=false -Dprefix=/usr
ELDEN_AARCH64_SYSROOT=$PWD/out/sysroot-sid-arm64 ninja -C build/phosh-appmenu-20261130-src/_b -j12
build-slot drop <id>
# 判据
gresource extract out/phosh-appmenu-20261130/phosh /mobi/phosh/ui/app-grid-button.ui | grep -i "mobile friendly"
nm -D --defined-only out/phosh-appmenu-20261130/libphosh-0.45.so.0 | awk '{print $3}' | sort > /tmp/new
comm -23 /tmp/base /tmp/new      # 应为空
packaging/elden-userland/extra/usr/local/bin/elden-app-uninstall --selftest
```
