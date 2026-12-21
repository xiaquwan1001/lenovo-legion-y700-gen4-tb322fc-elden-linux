# phosh 0.59 硬前置 gsd ≥49 能否在 trixie 运行库上自建（交叉编）—— P4 可行性 lane（2026-11-29）

**一句话结论：能。gsd 49.1 已在「trixie 运行库基座 + sid 库层」sysroot（`out/sysroot-sid-arm64`）上 `meson setup` + `ninja` 全量交叉编通过（126/126 目标，max GLIBC 2.38 ≤ 设备 2.41，全部 NEEDED 均可解析）；gsd ≥49 不必等 forky。且 phosh 0.59 对 gsd 是真调用（session RequiredComponents 15 个插件 + Color/Rfkill D-Bus），不是元数据摆设——但它消费的 D-Bus 接口 gsd 48 也有，gsd 49 的「硬」来自 Debian 打包耦合，不来自 phosh 代码。推荐：上游化主线仍走 C（不动版本栈），若要在设备上跑 phosh 0.59 则 B（自建 gsd 49 + 分件升）实测可行。**

---

## 1. 依赖表：gsd 49.1 要求 vs trixie / sid（实测）

来源：upstream tarball `gnome-settings-daemon-49.1.tar.xz`（download.gnome.org，meson.build 逐条）+ trixie/sid 实测版本（meson setup 日志 `/tmp/gsd49-b/meson-logs/meson-log.txt` 与 sysroot .pc）。

| 依赖 | gsd 49.1 要求 | trixie 有 | sid 有 | 结论 |
|---|---|---|---|---|
| glib-2.0 / gio | ≥ 2.70 / ≥ 2.53 | 2.84.4 | 2.88 | ✅ |
| gsettings-desktop-schemas | ≥ 46.beta | 48.0 | 51.0-2 | ✅ |
| gnome-desktop-4 | （无版本下限） | 44.3 | 51 | ✅（sid 51 也只是 Recommends 级更新） |
| gweather4 | （无下限） | 4.4.4 | 4.4.x+ | ✅ |
| geocode-glib-2.0 | ≥ 3.26.3（否则回退 1.0） | 3.26.4 | 3.26.x+ | ✅ |
| libgeoclue-2.0 | ≥ 2.3.1 | 2.7.2 | — | ✅ |
| libnotify / libcanberra / colord / cups / alsa | 软下限 | 0.8.6 / 0.30 / 有 / 有 / 1.2.14 | — | ✅ |
| libpulse-mainloop-glib | ≥ 2.0 | 17.0 | — | ✅ |
| polkit-gobject-1 | ≥ 0.114 | 126 | — | ✅ |
| upower-glib | ≥ 0.99.12 | 1.90.9 | — | ✅ |
| systemd / libsystemd | ≥ 243 | 257 | — | ✅ |
| gudev-1.0 | （Linux 必开） | 238 | — | ✅ |
| smartcard：gck-1 ≥ 3.36（`-Dgcr3=true`）或 gck-2 | 二选一 | gcr-3 ✓（gck-2 trixie 无） | gcr-4 | ✅（用 gcr3 开关；仅 smartcard 插件） |
| libnm ≥ 1.0 / mm-glib ≥ 1.18 | 可选 | 有 | — | ✅ |
| subproject gvc | vendored in tarball | — | — | ✅（不联网） |
| meson | ≥ 0.64 | 宿主满足 | — | ✅ |

Debian 打包层（sid `gnome-settings-daemon_51.0-2` deb 实测 Depends，作上界参考）：libc ≥ 2.38、glib ≥ 2.83、libgnome-desktop-4-2t64 ≥ 3.34.2、gsettings-desktop-schemas ≥ 46~beta、pulse/pipewire 链——**trixie 全部满足**（设备 glib 2.84.4 ≥ 2.83）。即连 gsd 51 的运行库要求 trixie 都接得住；gsd 49 要求更松（glib 仅 ≥ 2.70）。trixie-backports 三面实测为空（沿用 lane H 结论）。

## 2. gsd 49 是「真被调用」还是只是 Breaks 元数据？——真被调用

phosh 0.59 源码（`build/sync-phosh-20261129/`）证据（文件:行号）：

1. **session 层真启动 gsd**：`data/meson.build:7-23` `gsd_required_components` 列 **15 个** gsd 插件（A11ySettings/Color/Datetime/Housekeeping/Keyboard/MediaKeys/Power/PrintNotifications/Rfkill/ScreensaverProxy/Sharing/Smartcard/Sound/UsbProtection/Wwan）→ `data/phosh.session.desktop.in.in:4` `RequiredComponents=@required_components@` → `data/phosh-session.in` 末行 `exec … gnome-session --session=phosh`。gsd 插件由 gnome-session 按 RequiredComponents 拉起，缺 gsd = 亮度/夜灯/蓝牙 rfkill/媒体键/自动锁屏等全瘫。
2. **phosh 进程内直接消费 gsd D-Bus**：
   - `src/monitor-manager.c:28-29`（`org.gnome.SettingsDaemon.Color`、`/org/gnome/SettingsDaemon/Color`）、`:1242-1246`（夜灯温度读取）、`:1312-1315`（proxy 连接）；
   - `src/bt-manager.c:24-25`（`org.gnome.SettingsDaemon.Rfkill`）、`:193`；
   - gsettings schema 直接读：`src/brightness-manager.c:25`、`src/brightness-settings.c:16`、`src/ambient.c:29`（`org.gnome.settings-daemon.plugins.power`）、`src/rotation-manager.c:16`（`org.gnome.settings-daemon.peripherals.touchscreen`）。
3. **`GNOME_SETUP_DISPLAY`：phosh 0.59 源码 0 命中**（media-keys 只以 D-Bus 名字出现在 session 组件清单）。

**判定修正**：phosh 0.59 消费的 Color/Rfkill/Power 接口与 schema 在 gsd 48 里同名同形（这些接口多年前就稳定），源码层**没有任何 gsd-49-only API**。`Breaks: gsd (<<49)` 是 Debian 打包/schemas 版本耦合（phosh 0.59 同时 `Depends: gsettings-desktop-schemas (>= 49)`，trixie 只有 48）。⇒ 「自建 gsd 49」不只为满足 Breaks 字段，而是补齐 session 里那 15 个插件的真实运行件；但「49」这个下限本身可以按打包层处理（自建 phosh deb 时可放宽其 control，或连 schemas 一起用 sid arch:all 件）。

## 3. 实验：gsd 49.1 交叉编（主机侧，全部在 /tmp 与 scratch sysroot，未装任何东西到设备）

- 槽位：`build-slot take y700-elden:gsd49 --jobs 4` → 编完 `drop`（id 141555-3172950-y700-elden_gsd49）✅。
- 方法：tarball 解到 `/tmp/gnome-settings-daemon-49.1`，交叉文件 = 现有 `rootfs/cross-aarch64-phoc.ini` 同构副本（`/tmp/gsd49-cross.ini`，pkg_config_libdir 指向 `out/sysroot-sid-arm64`）。
- 结果：`meson setup -Dgcr3=true` **PASS**（§1 全表 found: YES）→ `ninja -j4` **PASS（126/126 目标，约 20 MB 构建树，含全部插件二进制 + libgsd.so + gvc 子项目）**。
- 门检：`gsd-rfkill` 等 aarch64 ELF ✅；全二进制 **max GLIBC = 2.38**（≤ 2.41）✅；全部 NEEDED 在 sysroot 可解析（唯一「缺失」= `libgsd.so` 本体，属构建产物，非缺失）✅。
- 编期踩坑（3 条，复现时照抄）：
  1. 需给 sysroot 补 dev 包（走 `scripts/sysroot-add.sh --add`，trixie suite）：libgnome-desktop-4-dev、libgweather-4-dev、libgeoclue-2-dev、libgeocode-glib-dev、libcanberra-dev、libcolord-dev、libasound2-dev、libcups2-dev、libibus-1.0-dev、libnotify-dev、systemd-dev、libsystemd-dev、libltdl-dev、libvorbis-dev、libtdb-dev（**包名是 `libgeocode-glib-dev` 不是 `libgeocode-glib-2-dev`**）。
  2. `.pc` prefix 需重写为 sysroot 绝对路径（lane K `_pkggen` 同法），且 gio-2.0.pc 的工具变量路径要能解析——已在 `out/sysroot-sid-arm64/usr/lib/aarch64-linux-gnu/glib-2.0/` 放宿主原生工具软链（glib-compile-schemas 等 5 个）。
  3. `ninja` 必须带 `ELDEN_AARCH64_SYSROOT=<sysroot>`（包装脚本默认指向 trixie sysroot，忘了带会在 libcanberra→libtdb/libltdl/libvorbis 传递解析上报「not found (try -rpath-link)」的**假错**——那是 trixie sysroot 缺这三件，不是 trixie 能力缺口）。
- sysroot 溯源注意：本轮向 `out/sysroot-sid-arm64` 增补上述 15 件 trixie dev 包、并把该 sysroot 全部 `.pc` 的 prefix 重写为 sysroot 绝对路径（**未改 `rootfs/sysroot-trixie.lock`、未动共享 trixie sysroot**）；后续 lane 若用 `PKG_CONFIG_SYSROOT_DIR` 风格与该 sysroot 组合会双重前缀，请沿用「.pc 绝对路径 + 不设 SYSROOT_DIR」口径。

## 4. 三个候选处置

| | A 等 forky（phosh 0.59 整套） | B 自建 gsd 49 + phosh 0.59 分件升（divert/hold） | C 只升 phoc 0.59 + stevia 0.59，phosh 留 0.46 |
|---|---|---|---|
| 前置 | forky 冻结 + GNOME 栈整体迁移演练 | gsd 49.1 交叉编（**本轮已验证可行**）+ phosh 0.59 本体交叉编 + sid arch:all 件 gsettings-desktop-schemas 51 / gnome-shell-common 51（phosh Depends 硬项）+ stevia 引入 | 三件已编出（lane K 交付），phosh 0.46 `Depends: phoc (>= 0.45.0)` ✓；phoc 0.59 仅 `Breaks: phosh (<< 0.34)` ✓；唯一删掉的协议 org_kde_kwin_idle 0.34 就删（0.46 不用）；新增协议（layer-shell-effects v4、phosh-private thumbnail、foreign-toplevel-identifier）全是增量，0.46 不消费无害；ti-v2 兜底保 text-input-v2 面 |
| 成本 | 0 自建，但受发行版节奏（forky 未冻结，2 年跳）+ 一次性迁移演练 1–2 轮 | gsd 49 编件 ≈ 0.5 人日（本轮已做掉）；phosh 0.59 本体 ≈ phoc/stevia 同级 0.5 人日；deb 化 + divert/hold + 试装 0.5 人日；回归 0.5–1 天 | 半轮：部署 3 件 + 冒烟 |
| 风险 | 最低（不动手），但把「桌面栈 13 个小版本差距」锁死到 2027+ | 中：gnome-session 48 拉 gsd 49 的 RequiredComponents 组合 Debian 未出过（sid gsd-common Breaks gnome-session << 49~alpha，纯打包口径，可被自建件绕开）；schema 迁移 `sm.puri.phosh* → mobi.phosh*` 要同批改仓内 15 处引用；gsd 49 与 mutter/gnome-shell 48 的 power/screensave schema 共存未上机验证 | 低；剩一个「phoc 0.59 新 wlroots 对 trixie 运行库（xkbcommon/wayland/pixman）符号缺失」须冒烟或随包携带（lane K §6 已列） |
| 回滚 | — | 需同事务回退 gsd+phosh+schemas（Breaks 链） | 单件替换即回滚 |
| 收益 | 无工程量，但零推进 | 完整 0.59 UX + phosh 0.59 上游贡献可在本机复现 | stevia 补全器框架 / phoc 新协议 / 本机 = 0.59 基线的一半 |

**判定**：B 可行（技术前置本轮全部打通），A 不必要也不建议作为唯一路径，C 仍是上游化目标下性价比最高的动作且与 B 不互斥（C 先行，B 需要时在其上追加）。

## 5. 推荐与前置

**推荐：维持 lane N/K 的双轨——上游化主线 = C（不动版本栈，直接对 main 投递）；「要在设备上跑 phosh 0.59」时走 B，且不必等 forky。** B 的启动前置（按序）：
1. phosh 0.59 本体交叉编（Build-Depends trixie 全满足，lane K §4 实查，本轮未编）；
2. gsd 49.1 deb 化（复用本轮 /tmp/gsd49-b 产物；连同 `-common`，Depends 按 §1 表可全落 trixie）；
3. sid arch:all 两件：`gsettings-desktop-schemas_51.0-2`、`gnome-shell-common_51.0-4`（phosh Depends 硬项；arch:all 零链险）；
4. 自建 phosh deb 的 control 把 `Breaks: gsd (<<49)` 与 `Depends: g-s-d (>=49)` 保持一致口径，避免 apt 在混合版本上死锁；
5. 上机门：`ime-single-stack.sh --check` + `deploy-desktop-shell.sh --check` + `systemctl --failed` 空 + 夜灯/亮度/蓝牙 rfkill/触屏旋转四条 gsd 面行为判据；schema 迁移当天同批改仓内 `sm.puri.phosh*` 引用。

## 6. 复现命令

```sh
# sysroot 增补（已做，幂等）
SYSROOT=$PWD/out/sysroot-sid-arm64 LOCK=$PWD/out/sysroot-sid-arm64/sysroot-sid.lock \
  bash scripts/sysroot-add.sh --add libgnome-desktop-4-dev libgweather-4-dev libgeoclue-2-dev \
  libgeocode-glib-dev libcanberra-dev libcolord-dev libasound2-dev libcups2-dev \
  libibus-1.0-dev libnotify-dev systemd-dev libsystemd-dev libltdl-dev libvorbis-dev libtdb-dev
# 编译
curl -sfO https://download.gnome.org/sources/gnome-settings-daemon/49/gnome-settings-daemon-49.1.tar.xz
tar xf gnome-settings-daemon-49.1.tar.xz && cd gnome-settings-daemon-49.1
ELDEN_AARCH64_SYSROOT=$PWD/../out/sysroot-sid-arm64 meson setup /tmp/gsd49-b \
  --cross-file /tmp/gsd49-cross.ini -Dgcr3=true   # cross file 同 rootfs/cross-aarch64-phoc.ini，pkg_config_libdir 指 sid sysroot
cd /tmp/gsd49-b && ELDEN_AARCH64_SYSROOT=<sysroot> ninja -j4
# 门
for b in $(find . -path ./po -prune -o -type f -executable -print); do
  file $b | grep -q aarch64 || continue
  objdump -T $b | grep -o 'GLIBC_[0-9.]*' ; objdump -p $b | awk '/NEEDED/{print $2}'
done | sort -Vu | tail
```

---

**结论（3–5 行）**：gsd 49.1 在 trixie 运行库基座上交叉编 **全绿**（setup + 全量 ninja 126/126，max GLIBC 2.38，NEEDED 缺失 0），「自建 gsd 49」成立，**不必等 forky**。phosh 0.59 对 gsd 是真调用（session RequiredComponents 15 插件 + Color/Rfkill D-Bus，`build/sync-phosh-20261129/src/monitor-manager.c:28,1312`、`src/bt-manager.c:24`、`data/meson.build:7`），但其消费的接口 gsd 48 也有，`Breaks: <<49` 本质是打包/schemas 耦合。推荐：上游化主线仍为 C；B 的全部技术前置已打通，需要 phosh 0.59 时按 §5 五步启动。
产物：`/home/xuqianhui/y700-elden/archive/20261219-reports-old/phosh059-gsd49-feasibility-20261129.md`
Verify：`grep -c "✅" /home/xuqianhui/y700-elden/archive/20261219-reports-old/phosh059-gsd49-feasibility-20261129.md`（依赖表 ≥15 行）＋ `ls /tmp/gsd49-b/plugins/rfkill/gsd-rfkill && file /tmp/gsd49-b/plugins/rfkill/gsd-rfkill`（aarch64 ELF）＋ `build-slot list | grep gsd49`（应无残留）。
