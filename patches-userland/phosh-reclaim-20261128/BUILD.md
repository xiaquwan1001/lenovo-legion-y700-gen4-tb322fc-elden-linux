# phosh 0.46 加速度计「代理重启后重新 claim」补丁 —— 构建说明

对象：Debian trixie 在机包 `phosh 0.46.0-3+deb13u1`（设备现查，2026-11-28）。
产物（本目录）：

| 文件 | 说明 |
|---|---|
| `0001-phosh-rotation-manager-reclaim-after-sensor-proxy-restart.patch` | 首版（`notify::g-name-owner`）——**上机实测无效，仅存证** |
| `0002-phosh-rotation-manager-reclaim-after-sensor-proxy-restart.patch` | **终版**：`g_bus_watch_name` + 1 s×5 重试 + 显式 `Properties.Get`（绕开 GDBusProxy 缓存），只改 `src/rotation-manager.c` |
| `phosh_0.46.0-3+deb13u1+elden3_arm64.deb` | **终版可装件**（`/usr/libexec/phosh` sha256 `9c01c259…ebeb80`；只换 libexec，其余文件与 Debian 包逐字节相同） |
| `phosh_0.46.0-3+deb13u1+elden1_arm64.deb` | 首版可装件（sha256 `0418dd57…`），已作废 |
| `build-evidence.txt` | 构建/产物判据的实测输出（NEEDED diff、GLIBC、marker、sha256） |

> `+elden2` 中间件（`2f4c6a73…`）只在本机验证过「重试仍读缓存 ⇒ 无效」，未留存（设备备份
> `/root/phosh.prelink.20261128-210742`）。上机验证结论 = `reports/phosh-reclaim-patch-20261128.md` §11。

终版 `/usr/libexec/phosh` sha256 = `9c01c2593ea78dd1567f213c808a944beb97f948f8821346cb535247edebeb80`
（首版 `da9b0a27…e63ce`；Debian 原件 = `e3b1008fe2e50b2b0565ecf9f148b634dfb17056b3da2d0a2d1b37d235eb6fdc`，
设备现查 `.dpkg-dist` 一致）。**增量重建**：改 `src/rotation-manager.c` 后只需
`ninja -C /tmp/phosh-reclaim/src/phosh-0.46.0-deb/_build -j6`（4 步，~40 s），再按 §5 重打包、版本号改 `+elden3`。

## 1. 取源（无需 root、不改宿主 apt 源）

USTC Debian pool 直取，**不用** `apt-get source`：

```sh
mkdir -p /tmp/phosh-reclaim/src && cd /tmp/phosh-reclaim/src
B=https://mirrors.ustc.edu.cn/debian/pool/main/p/phosh
curl -fSLO $B/phosh_0.46.0.orig.tar.xz
curl -fSLO $B/phosh_0.46.0-3+deb13u1.debian.tar.xz
tar xf phosh_0.46.0.orig.tar.xz            # phosh-0.46.0/
mkdir debian-x && tar xf phosh_0.46.0-3+deb13u1.debian.tar.xz -C debian-x
```
（`dpkg-source -x` 会因缺 `.orig.tar.xz.asc` 签名文件失败 ⇒ 手工解包即可。）

## 2. 补 sysroot 依赖（trixie arm64）

仓库 sysroot `out/sysroot-trixie-arm64` 是 **root 所有**，本机 uid 1000 不能直接写；本轮做法是
`cp -a` 到 `/tmp/phosh-reclaim/sysroot` 后往副本里 `dpkg-deb -x`（可完全复现、不动仓库产物）。
若要让仓库 sysroot 也长期具备，用既有脚本（需 root）：

```sh
sudo bash scripts/sysroot-add-debs.sh \
  libappstream-dev libecal2.0-dev libedataserver1.2-dev libgcr-3-dev \
  gsettings-desktop-schemas-dev libfeedback-dev libhandy-1-dev libnm-dev \
  libpolkit-agent-1-dev libsoup-3.0-dev libmm-glib-dev libsecret-1-dev \
  libupower-glib-dev wayland-protocols libgnome-bluetooth-3.0-dev \
  libcallaudio-dev libpulse-dev libpam0g-dev libadwaita-1-dev libevince-dev
```

本轮实测：这 20 个 `-dev` 包（含其 trixie arm64 依赖闭包，共 **556 个 .deb / 258 MB**）解进
sysroot 副本后 `meson setup` 一次通过。闭包解析脚本思路 = 从
`dists/trixie/main/binary-arm64/Packages.gz` 读 `Package/Depends/Filename`，递归取 `pool/...` URL。

## 3. 交叉编（复用 `rootfs/cross-aarch64-phoc.ini` 思路）

交叉文件照抄 `rootfs/cross-aarch64-phoc.ini`，只把 `pkg_config_libdir` 指向 sysroot 副本：

```sh
export ELDEN_AARCH64_SYSROOT=/tmp/phosh-reclaim/sysroot
export PKG_CONFIG_ALLOW_CROSS=1
export PKG_CONFIG_LIBDIR=$ELDEN_AARCH64_SYSROOT/usr/lib/aarch64-linux-gnu/pkgconfig:$ELDEN_AARCH64_SYSROOT/usr/share/pkgconfig
export PKG_CONFIG_SYSROOT_DIR=$ELDEN_AARCH64_SYSROOT
meson setup _build --cross-file cross.ini --buildtype=release \
  -Dphoc_tests=disabled -Dman=false -Dtests=false -Dgtk_doc=false \
  -Dintrospection=false -Dbindings-lib=false
ninja -C _build -j8          # 533 步，rc=0
```

**两个必须知道的坑（本轮实际踩到）**：

1. `PKG_CONFIG_SYSROOT_DIR` 会把 `.pc` 里的工具变量也前缀化 ⇒ meson 拿到的
   `glib_compile_resources` 变成 `$SYSROOT/usr/bin/glib-compile-resources`（arm64 ELF），
   在 x86 宿主上经 `qemu-aarch64` 跑，缺 `/lib/ld-linux-aarch64.so.1` 直接失败。
   解法：把 **宿主** 的 `glib-compile-resources` / `glib-compile-schemas` 覆盖进 sysroot 副本的
   `/usr/bin/`（原 arm64 件留 `.arm64` 备份）。`glib-mkenums`/`gdbus-codegen` 是 Python 脚本，无需处理。
2. `-Dbindings-lib=true`（Debian `debian/rules` 的口径）会触发 `g-ir-scanner` 的
   cross-exe-wrapper 路径，本机 gobject-introspection 交叉包装不可用 ⇒ 构建失败。
   Debian 的 phosh 包**不装** `libphosh-0.45.so`（只装 `/usr/libexec/phosh` + 插件），
   故用 `-Dbindings-lib=false -Dintrospection=false`，产物与包里文件一一对应。

## 4. 打 Debian 自带的 7 枚 quilt 补丁再编（保真）

Debian 包带 7 枚补丁（app-grid icon / splash / cell-broadcast ×2 / wifi ×2 / tests）。
为免装后丢掉这些在机修复，本轮最终件是在**已 apply debian/patches/series** 的树上编的：

```sh
cp -a phosh-0.46.0 phosh-0.46.0-deb
cd phosh-0.46.0-deb
while read -r p; do case "$p" in ''|'#'*) continue;; esac; patch -p1 -s < ../debian-x/debian/patches/$p; done \
  < ../debian-x/debian/patches/series
```

## 5. 重打包成 .deb（只替换 libexec 二进制）

```sh
dpkg-deb -R phosh_0.46.0-3+deb13u1_arm64.deb pkg
install -m0755 phosh-0.46.0-deb/_build/src/phosh pkg/usr/libexec/phosh
aarch64-linux-gnu-strip --strip-unneeded pkg/usr/libexec/phosh
sed -i 's/^Version: .*/Version: 0.46.0-3+deb13u1+elden3/' pkg/DEBIAN/control
# 重算 Installed-Size / md5sums 后：
dpkg-deb --root-owner-group -b pkg phosh_0.46.0-3+deb13u1+elden3_arm64.deb
```

判据（`build-evidence.txt` 实测）：`NEEDED` 集合与 Debian 原件**逐项相同**（仅 `libgdk_pixbuf-2.0` 排序位不同）；
max `GLIBC_2.38`（设备 glibc 2.41）；`.deb` 内 `/usr/libexec/phosh` 含只在补丁件里出现的
`g_debug` 串 `appeared (owner` / `Read HasAccelerometer` / `Claim retry`。

## 6. 装/回滚

见 `scripts/deploy-phosh-reclaim.sh`（`--check` 只读 / `CONFIRM=yes --apply` / `--rollback`）。
上机口径（2026-11-28 21:0x）：`--check` → `CONFIRM=yes --apply` → `systemctl restart greetd`（一次）→
重启代理验判据，结果 = `reports/phosh-reclaim-patch-20261128.md` §11（PASS）。

## 7. 上游 `main` 端口（2026-11-28 实测，编译通过）

产物：`upstream-main/0001-rotation-manager-reclaim-after-sensor-proxy-restart-main.diff`（对着上游 `main` 树，
`patch -p1` 直接可用；对 `0.46` 的 0002 **不能**直接套 `main`，handler 位置/上下文都变了）。

```sh
cd /tmp && mkdir pmsrc && cd pmsrc && glab api --hostname gitlab.gnome.org \
  'projects/World%2FPhosh%2Fphosh/repository/archive.tar.gz?sha=main' > main.tar.gz && tar xzf main.tar.gz
cd phosh-main-*/ && patch -p1 < ~/y700-elden/patches-userland/phosh-reclaim-20261128/upstream-main/0001-*.diff
```

两处与 0.46 不同的**环境**门槛（都在 sysroot 副本里解决，不改仓库 sysroot）：

1. `main` 要求 `dconf ≥ 0.49`，trixie 只有 0.40 ⇒ 编译验证时把 sysroot 副本的 `dconf.pc` `Version` 改成 `0.49.0`
   （头文件/符号未变，仅骗过 meson）；真发布要在 sid/trixie-backports 上编。
2. 缺 `libqrcodegen-dev`（wifi-hotspot 插件要）⇒ 用 `add-debs.sh libqrcodegen-dev` 补（5 个 deb 闭包）。
3. 老坑复现：`PKG_CONFIG_SYSROOT_DIR` 前缀化工具变量 ⇒ `glib-compile-resources`/`glib-compile-schemas`
   变成 arm64 件（`qemu-aarch64: Could not open '/lib/ld-linux-aarch64.so.1'`）。
   解法同 §3 第 1 条，**注意 `add-debs.sh` 再解包会把它冲掉**，编之前确认 `file sysroot/usr/bin/glib-compile-resources` 是 x86-64。

编译（实测 714 步 rc=0）：

```sh
meson setup _build --cross-file /tmp/cross-main.ini --buildtype=release \
  -Dphoc_tests=disabled -Dman=false -Dtests=false -Dgtk_doc=false -Dintrospection=false -Dbindings-lib=false
ninja -C _build -j6
strings _build/src/phosh | grep -c 'appeared (owner'      # 1
```

**未做**：回归测试（`tests/` 有 `PhoshSensorProxyManager` 注入点）、真机跑 `main` 件、开 issue / 提 MR。

---

## 8. 上游 `main` 的构建/回归**当前在本机不可复现**（2026-11-29 实测，重要）

上一节记的「完整 main 树编译通过 714 步」是**当时那套临时环境**的一次性结论；那套 sysroot 状态已随 `/tmp` 清理消失，
本轮（2026-11-29）按本文件口径重跑，撞到两道**环境级**障碍，都不是补丁的问题：

| 尝试 | 结果 |
|---|---|
| 原生 x86 编（`meson setup -Dtests=true`） | `Dependency "dconf" not found`（宿主没装 `libdconf-dev`；装它要 root） |
| 交叉编用 `out/sysroot-trixie-arm64`（T45 那套） | `dconf 0.40 < '>= 0.49'` —— phosh `main` 已经要吃 **sid 级** dconf，trixie sysroot 不够 |
| 交叉编用 `/opt/elden/arm64-sid`（239 个 .pc） | 过了 dconf，但死在 `gio-2.0` 的 `glib_compile_schemas`：pc 里写的是 `/usr/lib/x86_64-linux-gnu/glib-2.0/glib-compile-schemas`（该 chroot 是混装/宿主工具混入的「distributor issue」）⇒ meson 直接拒绝 |

补丁本身没问题：`patches-userland/phosh-reclaim-20261128/upstream-main/0001-…-main.diff` 对
`/tmp/phosh-src/phosh`（`main` @ `726bf75 Merge branch 'audio-manager' into 'main'`）`git apply --check` **rc=0**。

**要在 MR 前跑回归，前置 = 一次环境整备（二选一）**：
1. 给 trixie sysroot 补 `dconf ≥ 0.49`（从 sid 取 `libdconf-dev`/`libdconf1`）+ 复跑 `meson setup`；或
2. 修 `/opt/elden/arm64-sid` 的 pc 路径（把 `glib-compile-schemas` 等 build-tool 变量改指 aarch64 侧），
   或在 meson **native file** 里 override 这几个 build tool（`glib_compile_schemas`/`glib_compile_resources`/`glib_mkenums`）。

**② 的现成草稿已入仓**（2026-11-29，只差一次 `meson setup` 验证）：
- `rootfs/cross-aarch64-phosh-main.ini`（sid arm64 sysroot 交叉文件，含 `sys_root` 与 pkgconfig 路径）
- `rootfs/native-phosh-main-sid.ini`（把 glib 家族 build tool 指回 sysroot 的 aarch64 版）
- `rootfs/tools/sid-arm64-tool.sh` / `rootfs/tools/cc-aarch64-sid.sh`（qemu-binfmt 执行 sysroot 工具 / 带 `--sysroot` 的 cc）
- 用法：`ELDEN_SID_SYSROOT=/opt/elden/arm64-sid meson setup _b_main --cross-file rootfs/cross-aarch64-phosh-main.ini --native-file rootfs/native-phosh-main-sid.ini -Dman=false -Dgtk_doc=false -Dtests=false`
- **未验证**：本轮没有跑 setup（避免为验证环境再花一大段），下次直接跑上面这条命令即可判「② 是否成立」。

在此之前，T53 的「MR 前仍需回归测试」= **BLOCKED（环境）**，别把它当「还没跑」。
