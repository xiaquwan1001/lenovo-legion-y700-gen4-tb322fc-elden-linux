# pms 交付：**phosh-mobile-settings 0.55.0-elden1**（0.59.0 因 GTK≥4.22 + libadwaita≥1.9 不可行）

> **结论第一行：交付 = `phosh-mobile-settings_0.55.0-elden1_arm64.deb`（aarch64 交叉编，Feedback 面板含
> `AdwSpinRow#haptic_strenth_row` → 写 `org.sigxcpu.feedbackd max-haptic-strength`）；
> 上游 0.59.0 在本设备栈（GTK 4.18.6 / libadwaita 1.7.6）上既不能编也不能跑，判据见 §2。**
>
> 裁决：父代理 2026-11-30 15:1x 裁 **A**（装 0.55.0-elden1，不改核心栈）。
> 本轮**未动设备**（只做只读 `dpkg-query` / `gsettings list-keys` 侦察），未改 `TASKS/`。

## 1. 交付物（`out/pms-0.55.0-elden1/`）

| 文件 | 说明 | sha256 |
|---|---|---|
| `phosh-mobile-settings_0.55.0-elden1_arm64.deb` | 安装包（arm64，`dpkg-deb` 2.0 格式） | `e06d26350a9d28d52c104bc86771e58f781169c6bf7e32eb580b56cc7ec9a21b` |
| `install-on-device.sh` | POSIX sh 安装/校验/回退脚本（整文件 scp 到 /tmp 再 `sh`） | `be0baab63fb1e9b747e0653933fe5b02f2f3086e0dc6c68cf6caa245299aad3d` |
| `phosh-mobile-settings-0.55.0-phosh059-schema-ids.patch` | 唯一源码改动（18 处 schema 字符串 + 枚举 id） | `a76bc7c067aa73f215b930c9180a6121a27d97b2c6410ff1d7cb8de976ec418a` |
| `root/` | deb 内容树（与 deb 逐字节同源，便于人工比对） | — |
| `deb/DEBIAN/{control,postinst,postrm}` | 打包控制文件 | — |
| `meta.txt` / `SHA256SUMS` | 构建元数据 / 汇总校验 | — |

deb 内容（14 + 35 个 locale 文件）：

```
./usr/bin/phosh-mobile-settings
./usr/lib/libpms-1.0.so.0                                  (pms 内部库，NEEDED 由二进制引用)
./usr/lib/phosh-mobile-settings/plugins/libms-plugin-librem5.so
./usr/share/applications/mobi.phosh.MobileSettings.desktop
./usr/share/dbus-1/services/mobi.phosh.MobileSettings.service
./usr/share/dbus-1/interfaces/org.freedesktop.cbd.xml
./usr/share/glib-2.0/schemas/mobi.phosh.MobileSettings.gschema.xml
./usr/share/glib-2.0/schemas/org.freedesktop.cbd.{gschema,enums}.xml
./usr/share/icons/hicolor/{scalable,symbolic}/apps/mobi.phosh.MobileSettings{,-symbolic}.svg
./usr/share/locale/*/LC_MESSAGES/phosh-mobile-settings.mo   (35 语言)
./usr/share/metainfo/mobi.phosh.MobileSettings.metainfo.xml
./usr/share/polkit-1/rules.d/phosh-mobile-settings.rules
```

**刻意不包含**（依赖设备在机件）：gmobile / libcellbroadcast / gvdb 头与 .so（子项目只用于静态链入
或运行时设备自带 `libgmobile.so.0` = 0.7.5 divert）、`cbcli`、`*.pc`、`/usr/include/*`（无 -dev 需求）。

## 2. ① 0.59.0 **不可行**判据（meson 版本门 + 三处真 API 缺口）

源：`https://sources.phosh.mobi/releases/phosh-mobile-settings/phosh-mobile-settings-0.59.0.tar.xz`
（sha256 `7cc9ab37efa218f392f3bc3b02ef621049eb69c6efeba2cb7f4e236c4ab79b89`），树在 `build/pms-0.59.0/`。

### 2.1 版本门（`build/pms-0.59.0/meson.build`）

| 依赖 | 0.59.0 要求 | 设备 trixie | sid sysroot | 结论 |
|---|---|---|---|---|
| gtk4 | `>= 4.22.0` | 4.18.6 | 4.24.1 | trixie 不满足 |
| libadwaita-1 | `>= 1.9` | 1.7.6 | **1.7.6** | trixie/sid 都无 1.9 |
| glib-2.0 | `>= 2.84` | 2.84.4 | — | 满足 |
| gmobile | `>= 0.4.0` | 0.7.5（divert 运行件） | — | 满足（用源码子项目编） |

分界点：**0.55.0 还是 gtk 4.18 / adw 1.7；0.56.0 起跳到 4.22 / 1.9**（实测 `0.55.0/meson.build:24,29`、
`0.56.0/meson.build:24,29`）。所以 0.56–0.59 全部不可能在本设备栈上编。

### 2.2 把版本门放松到 4.18/1.7 后，编译仍失败（真 API 缺口，不是门禁误报）

复现方式：`build/pms-0.59.0/meson.build` 里 `gtk_ver '4.22.0'→'4.18.0'`、`adw_ver '1.9'→'1.7'`，
meson setup 通过后 `ninja -C _b -k 0 -j8`：

```
src/ms-panel-switcher.c:37: error: unknown type name 'AdwSidebar'
src/ms-panel-switcher.c:53: error: unknown type name 'AdwSidebarSection'
src/ms-panel-switcher.c:100: error: unknown type name 'AdwSidebarItem'
src/ms-panel-switcher.c:107: error: implicit declaration of function 'adw_sidebar_set_selected'
src/ms-panel-switcher.c:114: error: implicit declaration of function 'adw_sidebar_remove_all'
src/ms-panel-switcher.c:283: error: implicit declaration of function 'adw_sidebar_set_mode'
src/ms-panel-switcher.c:347: error: 'ADW_TYPE_SIDEBAR_MODE' undeclared
src/ms-panel-switcher.c:376: error: implicit declaration of function 'adw_sidebar_set_filter'
src/ms-panel-switcher.c:451: error: implicit declaration of function 'adw_sidebar_get_items'
src/ms-updates-panel.c:30: error: unknown type name 'GtkSvg'
src/ms-updates-panel.c:63: error: implicit declaration of function 'gtk_svg_pause'
src/ms-updates-panel.c:80: error: implicit declaration of function 'gtk_svg_set_frame_clock'
src/ms-updates-panel.c:81: error: implicit declaration of function 'gtk_svg_play'
src/ms-window.c:175: error: implicit declaration of function 'adw_view_stack_page_set_section_title'
src/ms-window.c:176: error: implicit declaration of function 'adw_view_stack_page_set_starts_section'
```

- `AdwSidebar*` = libadwaita **1.9** 新控件，0.59 用它替换了 0.55 的 GtkListBox 导航（`ms-panel-switcher.c`
  382 → 523 行）⇒ 回移等于重写侧栏 UI（需上机目视回归，父代理裁 A 时不接受）。
- `GtkSvg`/`gtk_svg_*` = GTK **4.22** 新控件（下载动画图标），`adw_view_stack_page_*section*` = adw 1.9。
- 0.59 的 `subprojects/libadwaita.wrap` 指向 `main`，即便下载也要求 GTK 4.22 ⇒ 不能靠子项目绕过。

⇒ 0.59 只有三条路：升核心栈（GTK4 4.22+ / adw 1.9，等于此前 phrosh portal 被撤的那类操作）、
做 UI 回移补丁、或**用最后一个与设备栈对齐的上游版本（0.55.0）**。裁决 = 第三条。

## 3. ② `apt` 的 0.46.0-1 **不可用**判据（父代理实测，已卸载）

| 步骤 | 命令 | 观察 |
|---|---|---|
| 依赖预演 | `apt-get install -s phosh-mobile-settings` | 干净，只多 `libportal1`/`libportal-gtk4-1` |
| 安装 | `apt-get install phosh-mobile-settings`（0.46.0-1） | 装得上 |
| 启动 | `phosh-mobile-settings` | **`GLib-GIO-ERROR **: Settings schema 'sm.puri.phosh.plugins' is not installed`** → 立即崩 |
| 本机 schema | `gsettings list-schemas \| grep puri` | 无任何 `sm.puri.*`（phosh 0.59 全部改名 `mobi.phosh.*`） |
| 回退 | `apt-get remove phosh-mobile-settings` | 干净卸载；libportal 两件作为自动依赖保留 |

真因：pms 0.46 编译期绑死 phosh 0.46 的 `sm.puri.phosh.plugins`（`src/ms-plugin-list-box.c`）；
phosh 0.59 的对应 schema 是 `mobi.phosh.shell.plugins`。0.45–0.55 全系列都还是 `sm.puri.phosh*`
（0.56 才改名），所以「装个旧版顶替」这条路**整段不可用**，必须改 schema 名（§4）或用 0.59。

## 4. schema 改名判据（0.55.0 → phosh 0.59 口径）

补丁：`phosh-mobile-settings-0.55.0-phosh059-schema-ids.patch`（9 个文件、18 处字符串），映射：

| 0.55.0（旧） | 0.55.0-elden1（新） | 设备注册（`gsettings list-schemas`） |
|---|---|---|
| `sm.puri.phosh` | `mobi.phosh.shell` | ✓ |
| `sm.puri.phosh.plugins` | `mobi.phosh.shell.plugins` | ✓ |
| `sm.puri.phosh.lockscreen` | `mobi.phosh.shell.lockscreen` | ✓ |
| `sm.puri.phosh.notifications` | `mobi.phosh.shell.notifications` | ✓ |
| `sm.puri.phosh.emergency-calls` | `mobi.phosh.shell.emergency-calls` | ✓ |
| `sm.puri.phosh.NotificationUrgency`（枚举） | `mobi.phosh.shell.NotificationUrgency` | ✓（phosh schema `<enum id='mobi.phosh.shell.NotificationUrgency'>`） |
| `/sm/puri/phosh`（GSettings path） | `/mobi/phosh/shell` | ✓（`mobi.phosh.shell` default path） |

**键名对照（设备实测 `gsettings list-keys`，pms 实际绑定的键全部在内）：**

```
mobi.phosh.shell            : app-filter-mode automatic-high-contrast automatic-high-contrast-threshold
                              enable-suspend favorites force-adaptive osk-unfold-delay quick-silent
                              schema-migration shell-layout wwan-backend
mobi.phosh.shell.lockscreen : require-unlock shuffle-keypad
mobi.phosh.shell.notifications: wakeup-screen-{categories,triggers,urgency}
mobi.phosh.shell.plugins    : lock-screen quick-settings status-icons
mobi.phosh.shell.emergency-calls: enabled
```

pms 侧用到的是 `app-filter-mode`、`automatic-high-contrast{,-threshold}`、`enable-suspend`、
`osk-unfold-delay`、`quick-silent`、lockscreen `{require-unlock,shuffle-keypad}`、notifications
`wakeup-screen-*`、plugins `lock-screen` 等 → 与上表逐一对应（pms 用 `ms_schema_bind_property()` 查键，
找不到键只是把控件隐藏，不会崩；0.46 的崩是 **schema id 找不到**，与键缺失不同级）。

**可复核判据（本轮实测）：**

```
$ strings out/pms-0.55.0-elden1/root/usr/bin/phosh-mobile-settings | grep -c 'sm\.puri\.phosh'
0
$ strings out/pms-0.55.0-elden1/root/usr/bin/phosh-mobile-settings | grep -c max-haptic-strength
2
$ strings ... | grep -c 'mobi\.phosh\.shell\.plugins'
1
```

`install-on-device.sh --check` 把这条判据机械化（§7）：二进制里出现的每个 `mobi.phosh.shell*`
schema 都要求本机 `gsettings list-schemas` 命中，否则 **FAIL**；二进制里若还有 `sm.puri.phosh*`
残留也 **FAIL**——即「schema 名不匹配」不可能静默过关。

## 5. 构建配方（可复现）

- 源：`phosh-mobile-settings-0.55.0.tar.xz`
  sha256 `a2bd5dfc1fdcd39ca0ab1897a49d87e89561f3d1f875c914a95ea67f74bd46f7`
  （release tarball，无 git tag 语义；上游 `NEWS` 段头 `phosh-mobile-settings 0.55.0 / Released May 2026`）
- 子项目（tarball 内 wrap 会联网拉；本轮用本仓同版本源，**离线可复现**）：
  - `gmobile` **0.7.5**（`build/sync-gmobile-20261129` @ `ee063f756afe51498801863412762a525fa552e0`，
    与设备 divert 的运行时 `libgmobile.so.0` 同版；pms 只把 gmobile 头/静态件用进 librem5 插件）
  - `libcellbroadcast` **0.0.2**（`c13213ee71a189f4bc74d5754c645bc12bf52c01`，静态链入）+ `gvdb`
  - `gvc`（tarball 自带 `subprojects/gvc`）
- sysroot：`out/sysroot-trixie-arm64`（本轮补 `libaccountsservice-dev libgsound-dev libportal-dev
  libportal-gtk4-dev libyaml-dev libgnome-desktop-4-dev libsensors-dev mobile-broadband-provider-info`，
  走 `scripts/sysroot-add.sh --add`，零 root；`rootfs/sysroot-trixie.lock` +26 行记录）。
  关键版本：gtk4 **4.18.6**、libadwaita-1 **1.7.6**、glib **2.84.4**、libportal 0.9.1 —— 与设备逐一对齐。
- 交叉文件：`rootfs/cross-aarch64-phoc.ini` 派生（`/tmp/cross-pms.ini`：补 `sys_root` 指向 sysroot，
  加宿主 `glib-compile-resources`/`glib-compile-schemas`，否则 sysroot 里的 aarch64 二进制会在编资源/schema
  时被 qemu 跑（`qemu-aarch64: Could not open '/lib/ld-linux-aarch64.so.1'`，gmobile lane 同款坑）。
- 源码改动：仅 §4 的 schema 改名补丁。

命令原文：

```sh
# 1) 源
tar -xJf phosh-mobile-settings-0.55.0.tar.xz -C build/pms-0.55.0 --strip-components=1
# 2) 子项目（离线，替代 wrap 网络拉取）
rsync -a --exclude '_b*' --exclude '.git' build/sync-gmobile-20261129/ build/pms-0.55.0/subprojects/gmobile/
rsync -a --exclude '.git' <cellbroadcastd v0.0.2 clone>/ build/pms-0.55.0/subprojects/libcellbroadcast/
cp -r build/pms-0.59.0/subprojects/gvdb build/pms-0.55.0/subprojects/       # gvdb 已被 0.59 树下载过
# 3) schema 改名
sed -i -E 's/sm\.puri\.phosh\.NotificationUrgency/mobi.phosh.shell.NotificationUrgency/g; \
  s/sm\.puri\.phosh\.plugins/mobi.phosh.shell.plugins/g; \
  s/sm\.puri\.phosh\.lockscreen/mobi.phosh.shell.lockscreen/g; \
  s/sm\.puri\.phosh\.notifications/mobi.phosh.shell.notifications/g; \
  s/sm\.puri\.phosh\.emergency-calls/mobi.phosh.shell.emergency-calls/g; \
  s/sm\.puri\.phosh/mobi.phosh.shell/g; s|/sm/puri/phosh|/mobi/phosh/shell|g' \
  $(grep -rlE 'sm\.puri\.phosh' src libpms data plugins)
# 4) 配置 + 编（槽位：build-slot take y700-elden:pms-0.59 --jobs 8）
SYSROOT=$PWD/out/sysroot-trixie-arm64
ELDEN_AARCH64_SYSROOT=$SYSROOT PKG_CONFIG_ALLOW_CROSS=1 \
PKG_CONFIG_LIBDIR=$SYSROOT/usr/lib/aarch64-linux-gnu/pkgconfig:$SYSROOT/usr/share/pkgconfig \
PKG_CONFIG_SYSROOT_DIR=$SYSROOT \
meson setup build/pms-0.55.0/_b --cross-file /tmp/cross-pms.ini --buildtype=release \
  -Dintrospection=false -Dman=false
ninja -C build/pms-0.55.0/_b -j8            # 369/369 targets, rc=0
# 5) 装进暂存树 + 打包
meson configure build/pms-0.55.0/_b --prefix=/usr -Dlocaledir=/usr/share/locale
DESTDIR=$PWD/out/pms-0.55.0-elden1/root meson install -C build/pms-0.55.0/_b --no-rebuild
# 剪掉子项目安装件（gmobile/libcellbroadcast 头/.so/.pc、cbcli），strip 主体三件
dpkg-deb --root-owner-group --build out/pms-0.55.0-elden1/deb \
  out/pms-0.55.0-elden1/phosh-mobile-settings_0.55.0-elden1_arm64.deb
```

## 6. 校验（本轮实跑）

| 项 | 结果 |
|---|---|
| `file` | `ELF 64-bit LSB pie executable, ARM aarch64, dynamically linked, interpreter /lib/ld-linux-aarch64.so.1` |
| `readelf -h` | `Class: ELF64`, `Machine: AArch64` |
| strip | 二进制 943032 → 789800 B（`aarch64-linux-gnu-strip`） |
| `max-haptic-strength` 字符串 | 2 次命中（UI 属性 + key 常量） |
| `sm.puri.phosh` 残留 | 0 |
| NEEDED（设备 soname 逐项在机） | `libaccountsservice.so.0 libadwaita-1.so.0 libfeedback-0.0.so.0 libgsound.so.0 libgtk-4.so.1 libjson-glib-1.0.so.0 libpango-1.0.so.0 libpms-1.0.so.0 libpolkit-gobject-1.so.0 libportal.so.1 libportal-gtk4.so.1 libpulse.so.0 libpulse-mainloop-glib.so.0 libwayland-client.so.0 libyaml-0.so.2` + libc/glib/gio/gmodule/gobject/ld |
| 符号闭包（对 sysroot 库逐符号） | 943 个未定义符号，仅 3 个链接器弱符号（`_ITM_*`、`__gmon_start__`）无定义 ⇒ 与设备库版本匹配 |
| deb `Depends` 可满足性（设备只读 `dpkg-query`） | 17 项全部 `ii`：libaccountsservice0 23.13.9-7 / libadwaita-1-0 1.7.6 / libgtk-4-1 4.18.6 / libgsound0t64 1.0.3 / libfeedback-0.0-0 0.8.2 / libportal1 0.9.1 / libportal-gtk4-1 0.9.1 / libjson-glib-1.0-0 1.10.6 / libpulse0 17.0 / libpulse-mainloop-glib0 17.0 / libyaml-0-2 0.2.5 / libpolkit-gobject-1-0 126 / libwayland-client0 1.23.1 / libglib2.0-0t64 2.84.4 / libpango-1.0-0 1.56.3 / libc6 2.41 / dconf-gsettings-backend 0.40.0 |

未测（需上机，父代理执行）：GUI 启动、Feedback 面板可见 `Haptic strength`、拖动后
`gsettings get org.sigxcpu.feedbackd max-haptic-strength` 变化。

## 7. 设备安装 / 回退（父代理执行；本轮未动设备）

```sh
# 主机
scp out/pms-0.55.0-elden1/install-on-device.sh \
    out/pms-0.55.0-elden1/phosh-mobile-settings_0.55.0-elden1_arm64.deb elden:/tmp/
# 设备（root）
sh /tmp/install-on-device.sh --check     # 安装前看现状（不写盘）
sh /tmp/install-on-device.sh             # 安装 + 刷 schema/desktop/icon 缓存 + 自检
sh /tmp/install-on-device.sh --rollback  # 卸载回退
```

脚本行为（POSIX sh，整文件 scp 到 `/tmp` 再 `sh`）：

- 安装前把 dpkg 前态写到 `/root/pms-backup-<YYYYmmdd-HHMMSS>/dpkg-before.txt`；若机器上已装过同名包，
  用 `dpkg -L` 列出的**现存文件**打 `files.tar.gz` 备份，并把 deb 自身拷进同一目录。
- `dpkg -i` 失败 → 自动 `apt-get install -f -y`（日志 `apt-fix.log`）后重试一次；仍失败则提示用
  `--rollback` 清掉半成品并打印日志尾部。
- `--check` 判据：二进制在 PATH、`.desktop` 在位、`gsettings list-schemas` 有
  `mobi.phosh.MobileSettings`、二进制含 `max-haptic-strength`、二进制引用的每个
  `mobi.phosh.shell*` schema 本机已注册、无 `sm.puri.phosh*` 残留，并打印 `dpkg -s` 版本。
- `--rollback`：`dpkg -r`（失败退回 `apt-get remove -y`）→ 重编译 schema/desktop 缓存 → 断言二进制已消失；
  若给了 `BACKUP_DIR_OVERRIDE=<备份目录>` 且存在 `files.tar.gz` 则先恢复旧文件。

卸载后 `apt-get remove phosh-mobile-settings` 即可（deb 无 conffiles，残留目录仅
`/usr/lib/phosh-mobile-settings/`）。

## 8. `deploy-desktop-shell.sh` 判据草案（未改脚本，供父代理落）

在 §2 包盘点加 `phosh-mobile-settings`，并在 `--check` 段新增（沿用脚本 `ok/no/MISS` 风格）：

```sh
echo "== 2c) phosh-mobile-settings（震动强度 UI 入口）=="
pms_ver=$("${SSH[@]}" "dpkg-query -W -f='\${Version}' phosh-mobile-settings 2>/dev/null")
case "$pms_ver" in
	0.55.0-elden1|0.59*) ok "phosh-mobile-settings $pms_ver" ;;
	"")                  no  "phosh-mobile-settings 未安装（Feedback 面板无入口）" ;;
	*)                   no  "phosh-mobile-settings $pms_ver（非 elden 口径，schema 名可能不匹配）" ;;
esac
"${SSH[@]}" 'command -v phosh-mobile-settings >/dev/null' \
	&& ok "binary 在 PATH" || no "binary 不在 PATH"
"${SSH[@]}" 'test -f /usr/share/applications/mobi.phosh.MobileSettings.desktop' \
	&& ok ".desktop 在位" || no ".desktop 缺失"
"${SSH[@]}" 'strings "$(command -v phosh-mobile-settings)" | grep -q max-haptic-strength' \
	&& ok "含 max-haptic-strength" || no "缺 max-haptic-strength（不是带 Feedback 面板的构建）"
"${SSH[@]}" 'for s in mobi.phosh.shell.plugins mobi.phosh.shell.lockscreen mobi.phosh.shell.notifications; do
	strings "$(command -v phosh-mobile-settings)" | grep -qx "$s" || continue
	gsettings list-schemas | grep -qx "$s" || { echo "MISS schema $s"; exit 1; }
done' && ok "所引 phosh schema 均已注册" || no "schema 名不匹配（0.46 综述：会启动即崩/面板 SKIP）"
"${SSH[@]}" 'strings "$(command -v phosh-mobile-settings)" | grep -q "^sm\.puri\.phosh"' \
	&& no "二进制仍绑旧 schema sm.puri.phosh*" || ok "无旧 schema 残留"
```

回退口径：`apt-get remove -y phosh-mobile-settings` + `glib-compile-schemas /usr/share/glib-2.0/schemas`。

## 9. 未解决 / 后续

1. **0.59 缺口 = 打包缺口，不是上游 bug**：pms 0.56+ 要求 GTK ≥ 4.22 / libadwaita ≥ 1.9；Debian 13
   (trixie) 停在 GTK 4.18 / adw 1.7，sid 的 adw 也只有 1.7.6 ⇒ 在 trixie 存续期内 0.59 永远装不上，
   0.56–0.59 与本机栈不兼容是**发行版库版本不足**。处置建议（不阻塞本交付）：长期维护
   0.55.0-elden1 fork（schema 改名补丁 + 必要时 cherry-pick haptic 相关小补丁），或等 Debian 库跟进。
   不建议作为「上游 bug」投递。
2. **上机验收未做**（父代理执行）：见 §6 未测项；若 Feedback 面板被 SKIP，第一判据看
   `install-on-device.sh --check` 的 schema 段与 `gsettings list-keys mobi.phosh.shell.notifications`。
3. **共享 sysroot 变更**：本轮用 `scripts/sysroot-add.sh --add` 补了 7 个 -dev/数据包，`rootfs/sysroot-trixie.lock`
   +26 行（工具的标准行为，内容如实反映 sysroot）。未触碰 `out/sysroot-trixie-arm64.dirty-*`。
4. **0.59 树留在 `build/pms-0.59.0/`**（含 `_b` 失败日志、版本门已放松的 meson.build）；若日后要做
   AdwSidebar 回移，从 `build/pms-0.59.0` + 0.55 的 `ms-panel-switcher.c` 起手。
5. 0.55.0 相对 0.59.0 少的功能面板（updates/sysupdate、cellbroadcast 细节、侧栏样式）不影响
   「震动强度」这条验收；`ms-alerts-panel` 附带安装 `org.freedesktop.cbd.*` schema（设备此前没有，
   加了不会覆盖任何既有文件）。
6. 构建槽位：`build-slot take y700-elden:pms-0.59 --jobs 8` → 收工已 `drop`（见会话日志）。
