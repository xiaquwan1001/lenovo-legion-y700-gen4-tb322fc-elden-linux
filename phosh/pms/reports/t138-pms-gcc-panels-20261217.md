# T138 — PMS 0.59 补完 `gcc-panels` 并上机验证（2026-12-17）

> 结论：**G1–G4 全部 PASS**。本地 chroot 构建 `-Dgcc-panels=true` 成功（含 T133/r96 Applications 面板），
> 上机后 phosh 下拉 → Wi-Fi 展开页 → `Wi-Fi Settings` 进入 PMS 内嵌 **Wi-Fi 面板**（不再错开空页/别页）；
> Connectivity 侧栏出现 Wi-Fi / Network / Bluetooth / Cellular / Online Accounts，Applications 面板与子页不回归。
> 上游 issue 只出了草稿（`reports/t138-upstream-issue-draft-20261217.md`），**未外发**。
> 产物：`out/t138-pms/`（二进制 + `SHA256SUMS` + 截图/日志）。

## 0 一句话读数

- 新二进制：`out/t138-pms/phosh-mobile-settings`，4,262,904 B，sha256 `861ec12acfbf319452d87eaddba1f252bef39bb076dad440d72da86eb4276189`
- 设备在役：`/usr/bin/phosh-mobile-settings` 同 sha（旧 r96 件 `0f42e3ad…` 备份于 `out/pms-26/phosh-mobile-settings`；Debian 原件 `.dpkg-dist` `765a0acf…` 未动）
- 构建：`elden-chroot-build … -Dgcc-panels=true` → **RESULT: PASS**（1144/1144 目标）
- 设备现态：pms/cage 进程 0，桌面已恢复（`out/t138-pms/real-after-close.png`）

## 1 构建（G1）

源码树 = `~/src/pms-133-adaptive`（分支 `applications-panel-26`，HEAD `53eff94` + r96 工作区改动，保留 Applications 面板）。
`gcc-panels=true` 需要 g-c-c subproject 源码与额外 dev 依赖；本轮实际做的事（**均属本地构建配方，不是上游补丁**）：

1. `subprojects/g-c-c/`：取 GNOME GitLab `gnome-control-center-50.4.tar.gz`（sha256 `0aaffb9a1649bba6ebcea82a37b793856c03580a1a9d88013b95e5613e6a3dcc`），应用
   `subprojects/packagefiles/g-c-c/000{1,2,3}-*.patch`（3/3 apply clean）。
2. g-c-c 的两个 subproject 源码放进顶层 `subprojects/`：`blueprint-compiler`（GNOME GitLab HEAD，`ddf3710`）与 `libgxdp`（commit `1fe6de7`）；
   `gvdb`（commit `4758f6f`）用于 libcellbroadcast。
3. 本地 chroot 无 `python3-gi`：把 sid `python3-gi` 解进 `_deps-sid`，用 `_buildenv/pygi-run`（设 `PYTHONPATH`/`GI_TYPELIB_PATH`/`LD_LIBRARY_PATH`）
   作 `subprojects/blueprint-compiler/blueprint-compiler.py` 的 shebang；`blueprintcompiler/config.py` 写 `VERSION=0.22.1`（否则源树运行报 `uninstalled`，
   g-c-c 的 `find_program(..., version: '>= 0.19')` 失败）。
4. g-c-c `panels/{background,system}/meson.build` 用 `files(prefix/include/.../gdesktop-enums.h)` 在 subproject 里触发 Meson sandbox violation；
   局部复制该头到两目录并把 `files()` 指本地副本（仅本地解卡；`gdesktop-enums.h` 来自 chroot 的 gsettings-desktop-schemas 51.0）。
5. `scripts/sysroot-add.sh --add` 补进 `_deps-sid` 的 -dev（解完跑 `python3 _buildenv/fix-deps-prefix.py`）：
   `python3-gi libcolord-dev libgnome-desktop-4-dev gnome-settings-daemon-dev libgoa-1.0-dev libgcr-4-dev libpwquality-dev
   libnma-gtk4-dev libgnome-bluetooth-3.0-dev libtecla-dev libcups2-dev libgnome-bg-4-dev libgnome-bluetooth-ui-3.0-dev
   libgoa-backend-1.0-dev tecla libgnutls28-dev libavahi-client-dev libcolord-gtk4-dev libgtop2-dev libsecret-1-dev
   libkrb5-dev libsmbclient-dev libudisks2-dev`（闭包 ~446 包；`_deps-sid` 在源树内随 rsync 进 chroot）。
6. `_buildenv/native-pms.ini` 增：`python3 = py3`、`c_args = -I…/_deps-sid/usr/include`（cups 头检查无 deps）、
   `c_link_args` 加 `_deps-sid/usr/lib/aarch64-linux-gnu/samba` 的 `-L`/`-rpath-link`（g-c-c shell 链接 libsmbclient 的私有符号）。

构建命令：

```sh
sudo -n /usr/local/sbin/elden-chroot-build /home/xuqianhui/src/pms-133-adaptive --name pms-133 \
  -- --native-file /build-pms-133/src/_buildenv/native-pms.ini \
     -Dintrospection=false -Dman=false -Dgcc-panels=true
# 末行：RESULT: PASS（ninja 1144/1144）
```

产物读数（`/opt/elden/arm64-sid/build-pms-133/build/src/phosh-mobile-settings` → `out/t138-pms/`）：

| 判据 | 读数 |
|---|---|
| `MOBILE_SETTINGS_HAVE_GCC_PANELS` / `…_GCC_BLUETOOTH_PANEL` | `mobile-settings-config.h:14,16` 均 `#define` |
| `strings` / 模板块 | `CcWifiPanel`、`CcNetworkPanel`、`CcWwanPanel`、`CcBluetoothPanel`、`CcSoundPanel`、`CcOnlineAccountsPanel` 全部在；`MsApplicationsPanel` 在 |
| `nm` | `ms_cc_panels_add_all`（T）、`ms_applications_panel_get_type`（T） |
| `readelf -d` NEEDED（新增 g-c-c 侧） | `libnm.so.0` `libnma-gtk4.so.0` `libmm-glib.so.0` `libgoa-1.0.so.0` `libgoa-backend-1.0.so.2` `libgnome-bluetooth-ui-3.0.so.13` `libgcr-4.so.4` `libaccountsservice.so.1` …（设备 `ldconfig -p` 逐项 OK） |
| 设备侧动态库 | 16 个关键库全 `OK`；设备版本 GTK 4.24.1 / libadwaita 1.10.0 / g-c-c-data 51.1 / gsettings 51.0 |

## 2 上机（G2 / G3）

安装沿用 `PITFALLS #654`（divert+hold；脚本 = `out/t133-pms/t133-install.sh`，传新 sha）：

```
scp out/t138-pms/phosh-mobile-settings root@192.168.7.1:/tmp/phosh-mobile-settings.new
ssh root@192.168.7.1 'sh /tmp/t138-install.sh 861ec12a…'
```

设备读数：`dpkg-divert --list` 在、`apt-mark showhold` 含 `phosh-mobile-settings`、新件 sha = `861ec12a…`、
`.dpkg-dist` 原件 sha = `765a0acf…`（未动）、`libpms-1.0.so.0` 未换（`bef36bd3…`）。

**G2 真机点击链（`scripts/device-ctl` 逻辑坐标触摸注入，非用户手点）**：

| 步 | 动作 | 证据 |
|---|---|---|
| 1 | 唤醒：`/usr/local/bin/elden-wake --quiet`；桌面出帧 | `out/t138-pms/real-before.png`（3040×1902） |
| 2 | 顶部下拉：`device-ctl swipe 506 2 506 400 300` | `out/t138-pms/real-qs1.png`（快捷设置） |
| 3 | 点 Wi-Fi 磁贴箭头：`tap 485 171` | `out/t138-pms/real-qs2.png`（Wi-Fi 展开页） |
| 4 | 展开页内上滑露出底部按钮：`swipe 330 560 330 250 300` | `out/t138-pms/real-qs3.png`（底部 `Wi-Fi Settings`） |
| 5 | 点 `Wi-Fi Settings`：`tap 329 393` | 进程 `phosh-mobile-settings` pid 507552，`/proc/507552/exe` sha=`861ec12a…`；`out/t138-pms/real-g2-wifi.png`：PMS 内嵌 **Wi-Fi 面板**（Wi-Fi 开关 / Saved Networks / Connect to Hidden Network… / Turn On Wi-Fi Hotspot… / Airplane Mode / Visible Networks 列表） |

补充：headless `cage` 同二进制单页验证 `out/t138-pms/cage-wifi.png`（同样为 Wi-Fi 面板）+ `cage-wifi.log`。
**注意**：`--list` 在本地会只列 built-in 面板、不列 cc 面板 —— 原因是 `list_available_panels()` 在 main loop 之前取
`enabled_pages`，而 cc 面板 `ms_panel_set_enabled(TRUE)` 触发的 idle filter 尚未跑（上游行为，非面板没装上）；
UI 侧用侧栏 Connectivity 与各面板逐页实测替代。

**G1 补充（UI 侧栏）**：`out/t138-pms/real-g1-sidebar-connectivity.png` — 侧栏 `Connectivity` 分组含
**Wi-Fi / Network / Bluetooth / Cellular / Online Accounts**，上方还有 **Sound**。

**G3 不回归**：`out/t138-pms/real-g3-applications.png`（Applications 面板：列表行含图标/名/desktop id/`>`，含 apk-manager / nm-connection-editor 等样本）；
`out/t138-pms/real-g3-subpage.png`（点子页 = `Adaptive` 分组 + `Treat as Adaptive` 开关，无 per-app reset）。
收尾 `pkill -TERM -x phosh-mobile-se` → `out/t138-pms/real-after-close.png` 回桌面；`ps` 无 pms/cage 残留。

**回滚**（任一路）：
- 回到本轮之前（T133+r96 自编件）：把 `out/pms-26/phosh-mobile-settings`（sha `0f42e3ad…`）当 `/tmp/phosh-mobile-settings.new`，跑 `sh /tmp/t138-install.sh 0f42e3ad138dcee6a1f8ee4d24c99f01cfa84ba898de3354ae90ef7585bc8ca6`。
- 回到 Debian 原件：`apt-mark unhold phosh-mobile-settings && dpkg-divert --rename --remove /usr/bin/phosh-mobile-settings && apt-get install --reinstall -y phosh-mobile-settings`。

## 3 判据对账

| # | 判据 | 结果 | 证据 |
|---|---|---|---|
| G1 | `gcc-panels=true` 构建成功，产物有 g-c-c 面板（至少 CcWifiPanel/CcNetworkPanel） | **PASS** | §1 构建 `RESULT: PASS` + strings/nm/NEEDED 读数 + 侧栏 Connectivity |
| G2 | 设备 Wi-Fi Settings 入口进入 PMS Wi-Fi 面板 | **PASS** | §2 五步真机链路 + `real-g2-wifi.png` + 运行 exe sha |
| G3 | Applications 面板/T133 不回归；可回滚 | **PASS** | `real-g3-applications.png` + `real-g3-subpage.png` + 旧件 sha/回滚命令 |
| G4 | 仅 G1–G3 过后才起草 issue/MR 文案（本轮不外发） | **PASS** | `reports/t138-upstream-issue-draft-20261217.md`（草稿，未投递） |

## 4 留给上游/后续

- 根因未变：phosh 0.59 `wifi-status-page.ui:83` 走 `panel.launch-mobile-panel("wifi", [""])`（上游 `da1c0ea1` / MR `!1952`，前提=PMS 内嵌 g-c-c 面板），
  而 PMS 0.59 `meson.options:17` `gcc-panels` 默认 `false`，Debian `0.59.0-1` 也未开启 ⇒ 默认套件点了只会打开没有 Wi-Fi 页的 PMS。
- 草案给出三个可选落点（PMS 默认/打包开启、phosh 对 PMS 无面板时回退 GNOME Settings、文档说明），等用户裁定再择一投递。
- 建 g-c-c 面板时 PMS 需要 g-c-c subproject 的 source 与 dev 依赖（本报告 §1 全清单可直接进打包/构建说明）。
