# GTK !10837 / issue #8610 运行时验证与设备低风险方案（2026-12-26）

状态：**x86_64 宿主上已实际构建 patched / 未打补丁两套 `libgtk-4.so.1.2502.0`，并在 Xvfb 上做出改前/改后运行时对照**；
**chroot/arm64 与真机运行时未做**（原因见 §4、§5）。全程：设备 0 写入、0 外发/评论/push、仓内除本报告外 0 文件改动，产物只在 `/tmp`。

## 0. 数字结论

- 先报告记录的链接阻塞**已解除**：host 系统 fontconfig 2.17.1 不满足 subproject pango ≥2.19；
  把 pango 的 fontconfig 依赖强制落到 **subproject fontconfig 2.19.0** 后，meson setup rc=0、ninja 全绿、链接成功：
  - patched（`f9e07ddc77` + `gtkentrycompletion.c` 改动）：
    `/tmp/gt10837-build/gtk/libgtk-4.so.1.2502.0`，18,126,472 B，
    sha256 `2db0b5067745e32052eb9020f8481a38f03bf7c213c87fdba896e7255e6ca13c`；
  - 未打补丁对照（`wt-main` = main `9fae511e77`，无该 hunk）：
    `/tmp/gt10837-base-build/gtk/libgtk-4.so.1.2502.0`，18,130,568 B，
    sha256 `1e3ff4b43a1cd490cd8e9fecada9b400ff2a3d43cab7b354b16e0f55d63f0ce7`。
- 运行时复现（`EC_FONT="Ubuntu 11"`、Xvfb 1200x800、11 个匹配项、3 秒计时；对应 issue 表 11 行）：

| libgtk-4 | 采样帧 | popup 尺寸变化次数 | 行为 |
|---|---:|---:|---|
| main `9fae511e77`（未打补丁） | 480（8 s） | **473** | 每帧在 `212 ↔ 262` 之间翻转（`min_content_height 210 ↔ 260`，`cell_get_size 26 ↔ 21`，最后校验行 `9 ↔ 10`） |
| main + !10837 补丁 | 480（8 s） | **1** | 稳定 `252`（`min_content_height=250`，10 行完全可见） |

- 10 行 / 30 行旁证（2 s）：N=10 时改前改后都稳定（1 次事件），但改后高度 `262 → 252`（见 §3 观察）；
  N=30 时改前 `113/120` 帧在抖（210↔260），改后 `1/120` 稳定在 `242`。
- 宿主系统自带 GTK **4.22.4** 用 issue 原始 `ec_repro.py`（只读下载到 `/tmp/ec_repro.py`）复现成功：
  3 s / 427 个状态，popup 在 `228 ↔ 268` 交替 —— 证明本机环境与 issue 报告的 4.22.4 现象一致。
- 设备侧**未做任何实测**；仅给出最低风险方案与硬边界（§5）。

## 1. 构建环境复核与可执行命令（host x86_64）

### 1.1 环境事实

- 宿主：Ubuntu / gcc 15.2.0 / ccache；系统 `fontconfig 2.17.1`、`pango 1.57.0`、系统 GTK `4.22.4`；
  `/tmp/meson111` 提供 meson **1.12.1**（系统 meson 1.10.1 不够 subproject fontconfig 2.19 的 `meson_version >= 1.10`，
  但注意 `/tmp/meson111` 是既有备料）；ninja 1.13.2；`Xvfb`/`xvfb-run` 可用；python3-gi + 系统 GTK4 可用。
- `/tmp/gtk10837-rework/repo` = patched 树（branch commit `f9e07ddc77`，基于 `9fae511e77`），
  `subprojects/` 已含 glib/pango/cairo/gdk-pixbuf/fontconfig 2.19.0 等源码。
- `/tmp/gtk10837-rework/wt-main` = 干净 main `9fae511e77` 的 git worktree（未打补丁）；
  `subprojects` 指向 `repo/subprojects`（`ln -sfn`），`pango/subprojects/fontconfig` 在 setup 时由 wrap 拉取为 2.19.0。
  两棵树的 `GTK_SOURCE` 差异只有 `gtk/deprecated/gtkentrycompletion.c` 的 12+1 行 hunk（与
  `../drafts/gtk-10837-rework-20261226/0001-...patch` 一致；`diff -u` 只差 diff 头路径）。

### 1.2 解除 fontconfig 阻塞的关键点

pango subproject 的 `dependency('fontconfig', version: '>=2.17.0', fallback: 'fontconfig')` 会优先命中系统 `.pc`
（2.17.1），然后编译 `pangofc-fontmap.c:798` 时缺 2.19 的 `FcSortedFontSet`。
修正组合：**建一个不含 `fontconfig.pc` 的 pkg-config 库目录，让 meson 走 pango 自带的 fontconfig wrap**（版本 2.19.0）。

```sh
# 1) 不含 fontconfig.pc 的 pkg-config 目录（其余系统 .pc 用软链保留）
rm -rf /tmp/gt10837-pc && mkdir -p /tmp/gt10837-pc
for d in /usr/lib/x86_64-linux-gnu/pkgconfig /usr/share/pkgconfig; do
  for f in "$d"/*.pc; do
    [ "$(basename "$f")" = fontconfig.pc ] || ln -sf "$f" /tmp/gt10837-pc/
  done
done

# 2) pango 的 fallback 目录：把 GTK 顶层 subprojects/fontconfig 放到 pango/subprojects 下
cp -a /tmp/gtk10837-rework/repo/subprojects/fontconfig \
      /tmp/gtk10837-rework/repo/subprojects/pango/subprojects/fontconfig

# 3) 配置 patched 构建（X11+Wayland 都开，其余按 rework 报告裁剪）
cd /tmp
PYTHONPATH=/tmp/meson111 PKG_CONFIG_LIBDIR=/tmp/gt10837-pc \
python3 -m mesonbuild.mesonmain setup /tmp/gt10837-build /tmp/gtk10837-rework/repo \
  -Dbuildtype=plain -Dx11-backend=true -Dwayland-backend=true -Dbroadway-backend=false \
  -Dwin32-backend=false -Dmacos-backend=false -Dandroid-backend=false \
  -Dmedia-gstreamer=disabled -Dprint-cpdb=disabled -Dprint-cups=disabled -Dvulkan=disabled \
  -Dcloudproviders=disabled -Dsysprof=disabled -Dtracker=disabled -Dcolord=disabled \
  -Daccesskit=disabled -Dintrospection=disabled -Ddocumentation=false -Dman-pages=false \
  -Dbuild-demos=false -Dbuild-testsuite=false -Dbuild-examples=false -Dbuild-tests=false \
  -Df16c=disabled -Dpango:build-testsuite=false -Dpango:build-examples=false

# 4) 构建
cd /tmp/gt10837-build
PYTHONPATH=/tmp/meson111 PKG_CONFIG_LIBDIR=/tmp/gt10837-pc \
  ninja -j16 gtk/libgtk-4.so.1.2502.0
# 读数：wayland-only 首轮 1855/1855 rc=0；加 -Dx11-backend=true 重配后全量 3312/3312 rc=0
# （本文 2db0b506… 是 X11+Wayland 版；最初 wayland-only 版另有 sha 26de7870…，勿混用）
```

未打补丁对照（`/tmp/gt10837-base-build`，源树 `/tmp/gtk10837-rework/wt-main`）用同一组参数
（`-Dx11-backend=true`、`PKG_CONFIG_LIBDIR=/tmp/gt10837-pc`、meson 1.12.1），
`ninja -j24 gtk/libgtk-4.so.1.2502.0` → 1887/1887 rc=0，
sha `1e3ff4b4…`；该版本 `subprojects` 里的 fontconfig 也为 2.19.0（wrap 拉取）。

`ldd` 确认两套产物均链到各自 build 树里的
`subprojects/pango/pango/libpango-1.0.so.0`（1.59.1）与 `subprojects/pango/subprojects/fontconfig/libfontconfig.so.1`（2.19.0），
不依赖系统 2.17.1 链接期库。

### 1.3 仓库/其他环境检查

- `phosh/scripts/build-phosh-fork-tests.sh`：走 `sudo -n /usr/local/sbin/elden-chroot-build`，只面向 phosh 源树
  （硬编码 `meson.build` 检查 + `--subprojects-from` 默认 `/opt/elden/arm64-sid/.../phosh`，并 `--test` phosh 两个单测），
  不能直接拿来构建 GTK 树；但 dispatcher 本身免密可用：`sudo -n /usr/local/sbin/elden-chroot-build` 返回
  `elden-chroot-build: 缺源树路径`（说明 NOPASSWD 规则生效，未发生任何写入）。
- `/opt/elden/arm64-sid`（root 只读可查，不进入）：meson 1.12.1-2、ninja 1.13.2、gcc 16.1、
  `libglib2.0-dev 2.90.1`、`libwayland-dev 1.26`、`libx11-dev 1.8.14`、`libcairo2-dev 1.18.4`、
  `libgdk-pixbuf-2.0-dev 2.44.8`、`libepoxy 1.5.10`、`libgraphene 1.10.8`、`libgtk-4-dev 4.24.1+ds-1` 都在，
  **但 `libpango1.0-dev 1.58.2`、`libfontconfig-dev 2.17.1` 不满足 GTK 4.25.2 main 的要求**
  （pango 需 ≥1.59、subproject pango 需 fontconfig ≥2.19）⇒ chroot 里同样是「子项目组合」才能过，系统库不够。
- `/opt/elden/arm64-sid` 内无 `qemu-aarch64*`；宿主 `/usr/bin/qemu-aarch64` 存在（`-L /opt/elden/arm64-sid` 可跑 arm64 用户态）。
- 设备 sysroot 账（`distro/rootfs/sysroot-trixie.lock`）：`libgtk-4-1=4.18.6+ds-2`、`libgtk-4-dev=4.18.6+ds-2`、
  `libpango-1.0-0=1.56.3-1`、`libfontconfig1=2.15.0-2.3`、`libglib2.0-0t64=2.84.4-3~deb13u5`；
  即设备现态 GTK 是 4.18.6（issue 里 4.18.5 已确认复现；4.18.6 未实测）。任务背景说「设备缺 libgtk-4-dev」与
  lockfile 有 dev 包不一致，可能 live rootfs 裁剪过——本次未连设备复核。

## 2. 最小 GTK4 复现程序与运行方式

### 2.1 复现要点（踩过的坑）

1. 直接照 issue 附件的 `ec_repro.py`（只读拉到 `/tmp/ec_repro.py`，sha256 `231ca598…`）移植成 C（无需 PyGObject）：
   `GtkEntry` + `GtkEntryCompletion`，`set_text_column(0)` 后再 `pack_start` 一个 `xpad=6` 的
   `GtkCellRendererText`（注意：C 里**不要**对 pack 进去的 renderer `g_object_unref`，pack_start 的
   `g_object_ref_sink` 只吸收 floating 引用，多 unref 会悬空，表现为 `GTK_IS_CELL_RENDERER` critical）。
2. 条目必须是**行高不一致的混合文本**（issue 用 11 条含中文目录名 `/home/xuqianhui/桌面/` 等）：
   改前 `gtk_tree_view_column_cell_get_size()` 返回的是「当前最后校验行的 cell 高度」，
   视口高度变化时会选到 CJK 行（高）或末尾 ASCII 行（矮），于是 `min_content_height = items * height`
   在 `210 ↔ 260`（11 行时）之间翻转并反馈到 entry 重分配。
   纯 ASCII 短条目不会复现（我们最初用 `"item 00"` 时 base 也稳定 180）。
3. 字体必须让上述行高差踩到 10 行视口边界：本机构建里 GTK 默认字体配置下 base 也不抖（`minch=180/cg=18`）；
   显式 `gtk-font-name="Ubuntu 11"`（接近系统 `Adwaita Sans 11`）后 100% 复现。
   这说明**复现条件不是单一「行数>10」**，而是「行数>10 + 混合行高 + 恰好跨过视口边界的字体度量」；
   issue 的 4.22.4/Ubuntu 桌面默认字体天然满足。
4. 我们先用 Python 原脚本在**系统 GTK 4.22.4** 上复现（Xvfb、X11 也复现，非仅 Wayland）：
   `xvfb-run -a -s "-screen 0 1200x800x24" python3 /tmp/ec_repro.py 11 3 auto` →
   `samples=427`，popup `228↔268`。

### 2.2 C 复现程序编译（host x86_64）

源码见附录 A（文件 `/tmp/gt10837-repro/ec-repro.c`，sha256 `c97f8b3e…`）。可选环境变量：
`EC_N`（匹配数，默认 11）、`EC_MS`（采样时长 ms，默认 3000）、`EC_FONT`（如 `Ubuntu 11`）、
`EC_ALL_CJK` / `EC_ALL_ASCII` / `EC_OFFSET`（诊断行高用）。

```sh
cd /tmp/gt10837-repro
for v in base patched; do
  b=/tmp/gt10837-build; [ "$v" = base ] && b=/tmp/gt10837-base-build
  cflags=$(PKG_CONFIG_PATH=$b/meson-uninstalled PKG_CONFIG_LIBDIR=/tmp/gt10837-pc \
           pkg-config --cflags gtk4-uninstalled)
  gcc -O0 -g -Wno-deprecated-declarations \
      -DGDK_DISABLE_DEPRECATION_WARNINGS -DGTK_DISABLE_DEPRECATION_WARNINGS \
      ec-repro.c -o ec-repro-$v $cflags \
      -L$b/gtk -lgtk-4 \
      -L$b/subprojects/glib/glib -lglib-2.0 \
      -L$b/subprojects/glib/gobject -lgobject-2.0 \
      -L$b/subprojects/glib/gio -lgio-2.0
done
```

### 2.3 在宿主 xvfb/headless 运行（实际执行）

```sh
# 先导出各 build 的 meson devenv 环境（LD_LIBRARY_PATH 指向 build 树里的 in-tree glib/pango/cairo/gtk）
PYTHONPATH=/tmp/meson111 python3 -m mesonbuild.mesonmain devenv -C /tmp/gt10837-build --dump /tmp/gt10837-devenv-patched.sh
PYTHONPATH=/tmp/meson111 python3 -m mesonbuild.mesonmain devenv -C /tmp/gt10837-base-build --dump /tmp/gt10837-devenv-base.sh

for v in base patched; do
  ( . /tmp/gt10837-devenv-$v.sh
    export PKG_CONFIG_LIBDIR=/tmp/gt10837-pc FONTCONFIG_FILE=/etc/fonts/fonts.conf EC_MS=8000
    env 'EC_FONT=Ubuntu 11' GDK_BACKEND=x11 GSK_RENDERER=cairo \
      timeout 35 xvfb-run -a -s "-screen 0 1200x800x24" /tmp/gt10837-repro/ec-repro-$v ) \
      > /tmp/ec-$v-8s.log 2>&1
done
grep SUMMARY /tmp/ec-base-8s.log /tmp/ec-patched-8s.log
```

实测输出：
```
base:    SUMMARY n_items=11 samples=480 mapped_samples=474 changes=473 last=1000x212
patched: SUMMARY n_items=11 samples=480 mapped_samples=474 changes=1   last=1000x252
```
base 的逐帧状态（前几行）：
```
STATE 0.419 w=1000 h=212 mapped=1 minch=210 sw_h=210 tv_h=210 tv_measure=271/271 cg=26,26 lastrow=9
STATE 0.435 w=1000 h=262 mapped=1 minch=260 sw_h=260 tv_h=260 tv_measure=271/271 cg=21,21 lastrow=10
STATE 0.452 w=1000 h=212 ... cg=26,26 lastrow=9
```
patched：`STATE 0.419 w=1000 h=252 mapped=1 minch=250 ... tv_measure=271/271 cg=21,21` 之后无变化。
（`tv_measure=271` = 3 条 ASCII×21 + 8 条 CJK×26；补丁 `height=(271+11-1)/11=25`，`10×25=250`，
10 行完整可见、无半截行，与 issue 所说「258 px = 250+8 边框」数量级一致，本机 CSS 边框为 2 px。）

其他行数（2 s，同一字体）：
```
N=10 base:    changes=1 last=1000x262  (minch=260=10*26)
N=10 patched: changes=1 last=1000x252  (minch=250=10*25)
N=30 base:    changes=113/120 last=1000x212 (minch 210↔260)
N=30 patched: changes=1 last=1000x242  (tree_measure=710, height=ceil(710/30)=24, 10*24=240)
```

### 2.4 在 chroot / qemu-aarch64 运行的路线（未执行，只给命令）

前置：chroot 系统 pango 1.58.2/fontconfig 2.17.1 不够，需与 host 同样强制 fontconfig 走 subproject
（dispatcher 不能注入 `PKG_CONFIG_LIBDIR`，可在源树副本的 meson 参数加 `--force-fallback-for=fontconfig`；
该 flag 在 meson 1.12.1 `setup --help` 存在，但**未在 chroot 实测**）：

```sh
# 1) 在 chroot 里构建 arm64 patched libgtk（注意：dispatcher 会写 /opt/elden/arm64-sid/build-<name>，不在 /tmp）
sudo -n /usr/local/sbin/elden-chroot-build /tmp/gtk10837-rework/repo \
  --name gtk10837-arm64 -- \
  -Dx11-backend=true -Dwayland-backend=true -Dbroadway-backend=false \
  -Dmedia-gstreamer=disabled -Dprint-cpdb=disabled -Dprint-cups=disabled -Dvulkan=disabled \
  -Dcloudproviders=disabled -Dsysprof=disabled -Dtracker=disabled -Dcolord=disabled \
  -Daccesskit=disabled -Dintrospection=disabled -Ddocumentation=false -Dman-pages=false \
  -Dbuild-demos=false -Dbuild-testsuite=false -Dbuild-examples=false -Dbuild-tests=false \
  -Df16c=disabled -Dpango:build-testsuite=false -Dpango:build-examples=false \
  --force-fallback-for=fontconfig

# 2) 宿主 Xvfb 起 X11（arm64 客户端可跨架构连云 X server）
Xvfb :99 -screen 0 1200x800x24 & XPID=$!
# 3) 用 aarch64 交叉编译器编 ec-repro（sysroot 指向 chroot），再用 qemu 跑
aarch64-linux-gnu-gcc --sysroot=/opt/elden/arm64-sid ... ec-repro.c -o ec-repro-arm64 ...
LD_LIBRARY_PATH=/opt/elden/arm64-sid/build-gtk10837-arm64/gtk:... \
DISPLAY=:99 GDK_BACKEND=x11 GSK_RENDERER=cairo \
  qemu-aarch64 -L /opt/elden/arm64-sid ./ec-repro-arm64
```
风险/限制：`--force-fallback-for=fontconfig` 在子项目嵌套下是否按预期触发未验证；chroot 里无 qemu-aarch64；
构建产物落 `/opt` 而非 `/tmp`，与本任务「产物只放 /tmp」冲突，因此本次**没有执行**。

## 3. 源码级/单元级替代验证（设备也能用的最低证据）

- 补丁表达式对 fix 值做直接验算（无需 GTK 运行时）：
  - 11 行：`matches=11, tree_req.height=271 → (271+11-1)/11 = 25`，`items=min(11,10)=10`，
    `min_content_height = 10*25 = 250`（常数）；改前 `cell_get_size` 的两态为 `21/26` → `210/260`（翻转）。
  - 10 行：`matches=10, tree_req.height=250 → ceil(250/10)=25`，结果 `250`；
    改前 `cell_get_size=26` → `260`。两者都稳定，但**改后 10 行弹窗比改前矮 10 px**（本机观测 262→252）。
    这是补丁用 `ceil(树高/行数)` 取代 `cell` 高度的必然副产物，issue 只验证了「不抖」，没断言 ≤10 行高度不变；
    属行为差异，review 时应知悉。
- 源码改动等价性：`diff -u wt-main/gtk/deprecated/gtkentrycompletion.c repo/gtk/deprecated/gtkentrycompletion.c`
  与 `../drafts/.../0001-...patch` 逐行一致（仅 diff 头路径不同）；目标对象重编 rc=0 无 warning（见 rework 报告）。
- 运行期日志（`/tmp/ec-base-8s.log`、`/tmp/ec-patched-8s.log`）无 `CRITICAL/WARNING`（仅 Xvfb 的 MESA DRI3 提示）。

## 4. 未证实 / 阻塞证据（不猜）

- **未证实：chroot arm64 与 qemu 运行**。阻塞证据：chroot 系统库 pango 1.58.2/fontconfig 2.17.1 不满足；
  需额外 subproject 强制开关（未实测）；且 dispatcher 写 `/opt` 违反本任务产物只放 `/tmp` 约束。
- **未证实：真机运行时**（本任务禁写设备）。设备 GTK 4.18.6（sysroot-trixie.lock）；issue 报告 4.18.5 复现，
  4.18.6 未上机；Wayland 下行为是否与 Xvfb/X11 同（issue 只在 Wayland 测过）未在设备证实。
- **未证实：MR 描述里的 Verification scope**。`gtk-10837-rework-20261226/MR-DESC.md` 现在仍写着
  「只做过编译检查，未链接/未跑」；本报告证明 x86_64 已能链接并跑改前/改后对照，但按任务约束**未改任何现有文件**
  （是否更新 MR 描述由主会话/用户决定）。
- 未测：`-O2`/安装态构建、GTK 测试套件、clang-format（同 rework 报告）。
- 小样本提醒：Xvfb/llvmpipe、无真实合成器/WM；`focus=False`（`entry.has_focus()`）在 Xvfb 下与 issue 日志一致
  （issue 的 PROBE 也是 `focus=False, delegate dfocus=True`），弹窗仍 mapped，不影响度量。

## 5. 设备上安全验证的最低风险方案（仅方案，本次 0 执行）

### 5.1 推荐方案（不替换系统 libgtk-4.so.1）

默认选项仍是**不写设备**：x86_64 改前/改后对照 + §3 单元级验算已足够证明补丁行为。
若需设备侧证据，最低风险路径：

1. **隔离运行（per-process `LD_LIBRARY_PATH`）**，绝不装/替换系统库：
   - 方案 A（推荐，链匹配设备 4.18.6）：拿 GTK 4.18.6 源码（trixie 版本，sysroot 有对应 dev 头/库）打同一 hunk，
     用 arm64 交叉/容器构建只有 `libgtk-4.so.1.1806.0`（与设备 pango 1.56/fontconfig 2.15/glib 2.84 直接链），
     bundle 约 18 MB；把 bundle + 复现程序放设备 `/tmp/gtk10837/`（**唯一允许写的位置**）。
   - 方案 B（不推荐但可行）：用本报告的 4.25.2 patched + in-tree pango/fontconfig/glib/cairo/gdk-pixbuf 整套
     放 `/tmp` bundle；体积大、只在复现进程内生效，但 ABI 与设备系统栈完全隔离。
2. 以普通用户（uid 1001，`HOME=/home/xuqianhui1001`、`XDG_RUNTIME_DIR=/run/user/1001`、
   `WAYLAND_DISPLAY=wayland-0`）**只对该进程**注入 `LD_LIBRARY_PATH=/tmp/gtk10837/lib` 运行复现程序；
   运行前/后用 `/proc/self/maps` 或 `/proc/<pid>/maps` 确认加载的是 `/tmp/gtk10837/lib/libgtk-4.so.1`（不是系统路径），
   并记录输出（`changes=1|473` 判据）；跑完删 `/tmp/gtk10837`。
3. 运行前后 `sha256sum /usr/lib/aarch64-linux-gnu/libgtk-4.so.1` 对比，证明系统库未动；
   不执行 `ldconfig`、不写 `/etc/ld.so.conf.d`、不把 `LD_LIBRARY_PATH` 导出到 `~/.profile`/phoc/systemd 用户环境。
4. 测试窗口会短暂出现在正在使用的 phosh 会话里（一个 `GtkApplicationWindow` + entry popup），
   仅影响该进程；崩溃也只死复现进程，phoc/phosh 不加载该 bundle。

### 5.2 硬边界（明确不做）

- **禁止**替换/覆盖/软链 `/usr/lib/aarch64-linux-gnu/libgtk-4.so.1`、**禁止** `dpkg-divert`/apt install/reinstall
  `libgtk-4-1`/`libgtk-4-dev`（phoc/phosh 依赖系统 GTK，替换会连带整桌面，且违反「自编件替包必须 divert+hold」规则；
  本验证不需要）。
- **禁止** kill/restart `phoc`/`phosh`/`phosh-osk-stevia` 或改 phosh 会话服务。
- **禁止**在平板上编译（AGENTS：慢，一律交叉/宿主构建后 scp 到 `/tmp`）。
- **禁止**为验证动内核/fastboot/槽位（本问题纯用户态 GTK，与设备控制面无关）。
- 若 bundle 无法产出或 `/proc/self/maps` 证实仍加载了系统 libgtk，**停止并上报**，不得退化为替换系统库。

## 6. 建议下一步

1. 主会话/用户决定是否将本报告 §0 的 x86_64 运行时数字补进 MR 描述（`MR-DESC.md` 的 Verification scope）。
2. 若需 arm64 证据：先在**宿主 `/tmp`** 用 `aarch64-linux-gnu-gcc` + chroot sysroot 交叉构建（或经用户同意用
   dispatcher 在 chroot 构建并将 `libgtk-4.so` 复制到 `/tmp`），再按 §2.4 的 Xvfb+qemu 跑对照；仍不碰设备。
3. 设备验证只在用户明确放行后按 §5.1 方案 A 做，并保留系统库 sha 前后对照。

---

## 附录 A：最小复现程序 `ec-repro.c`（实测版本）

```c
/* C port of the GNOME/gtk#8610 ec_repro.py harness.
 * GtkEntry + GtkEntryCompletion configured like Nautilus' location entry:
 * set_text_column(0) (which adds one text cell renderer with expand=TRUE)
 * plus an extra GtkCellRendererText with xpad=6, inline-selection TRUE,
 * popup-single-match TRUE, inline-completion FALSE.
 * Typing text triggers a 30 ms debounced store populate + completion.complete().
 * A tick callback samples the popover width/height every frame.
 */
#include <gtk/gtk.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static GtkWidget *entry;
static GtkWidget *popover;
static GtkEntryCompletion *comp;
static GtkListStore *store;
static int sample_count, change_count, mapped_samples;
static int last_w = -1, last_h = -1;
static double t0;
static int run_ms = 3000;
static int n_items = 11;
static int item_offset = 0;
static int all_cjk = 0;
static int all_ascii = 0;
static char last_row_path[32] = "?";
static int row_calls = 0;

static void
log_cell_data (GtkTreeViewColumn *col, GtkCellRenderer *cell,
               GtkTreeModel *model, GtkTreeIter *iter, gpointer data)
{
  GtkTreePath *p = gtk_tree_model_get_path (model, iter);
  g_snprintf (last_row_path, sizeof last_row_path, "%s", gtk_tree_path_to_string (p));
  gtk_tree_path_free (p);
  row_calls++;
  (void) col; (void) cell; (void) data;
}

static const char *base_items[] = {
  "/home/xuqianhui/netease-mini-player/",
  "/home/xuqianhui/android-dev/",
  "/home/xuqianhui/桌面/",
  "/home/xuqianhui/下载/",
  "/home/xuqianhui/模板/",
  "/home/xuqianhui/公共/",
  "/home/xuqianhui/文档/",
  "/home/xuqianhui/音乐/",
  "/home/xuqianhui/图片/",
  "/home/xuqianhui/视频/",
  "/home/xuqianhui/opt/",
  "/home/xuqianhui/bin/",
  "/home/xuqianhui/build/",
  "/home/xuqianhui/Mail/",
};
static const int n_base = G_N_ELEMENTS (base_items);

static GtkWidget *
find_popover (GtkWidget *parent)
{
  for (GtkWidget *c = gtk_widget_get_first_child (parent); c; c = gtk_widget_get_next_sibling (c))
    {
      if (GTK_IS_POPOVER (c))
        {
          GtkWidget *ch = gtk_popover_get_child (GTK_POPOVER (c));
          if (ch && GTK_IS_SCROLLED_WINDOW (ch))
            return c;
        }
      GtkWidget *r = find_popover (c);
      if (r)
        return r;
    }
  return NULL;
}

static gboolean
on_tick (GtkWidget *widget, GdkFrameClock *clock, gpointer data)
{
  (void) widget; (void) clock; (void) data;
  if (popover)
    {
      int w = gtk_widget_get_width (popover);
      int h = gtk_widget_get_height (popover);
      if (last_w != w || last_h != h)
        {
          GtkWidget *sw = gtk_popover_get_child (GTK_POPOVER (popover));
          GtkWidget *tv = sw ? gtk_scrolled_window_get_child (GTK_SCROLLED_WINDOW (sw)) : NULL;
          int minch = -1, minh = 0, nath = 0, tv_min = 0, tv_nat = 0;
          if (sw)
            g_object_get (sw, "min-content-height", &minch, NULL);
          if (sw)
            gtk_widget_measure (sw, GTK_ORIENTATION_VERTICAL, -1, &minh, &nath, NULL, NULL);
          if (tv)
            gtk_widget_measure (tv, GTK_ORIENTATION_VERTICAL, -1, &tv_min, &tv_nat, NULL, NULL);
          int cg1 = -1, cg2 = -1;
          if (tv && GTK_IS_TREE_VIEW (tv))
            {
              GtkTreeViewColumn *col = gtk_tree_view_get_column (GTK_TREE_VIEW (tv), 0);
              int hh;
              if (col)
                {
                  gtk_tree_view_column_cell_get_size (col, NULL, NULL, NULL, &hh);
                  cg1 = hh;
                  gtk_tree_view_column_cell_get_size (col, NULL, NULL, NULL, &hh);
                  cg2 = hh;
                }
            }
          int sw_h = sw ? gtk_widget_get_height (sw) : -1;
          int tv_h = tv ? gtk_widget_get_height (tv) : -1;
          printf ("STATE %.3f w=%d h=%d mapped=%d minch=%d sw_h=%d tv_h=%d sw_measure=%d/%d tv_measure=%d/%d cg=%d,%d lastrow=%s rowcalls=%d\n",
                  g_get_monotonic_time () / 1e6 - t0, w, h,
                  gtk_widget_get_mapped (popover), minch, sw_h, tv_h, minh, nath, tv_min, tv_nat, cg1, cg2,
                  last_row_path, row_calls);
          fflush (stdout);
          if (last_w != -1)
            change_count++;
          last_w = w; last_h = h;
        }
      sample_count++;
      if (gtk_widget_get_mapped (popover))
        mapped_samples++;
    }
  return G_SOURCE_CONTINUE;
}

static gboolean
populate (gpointer data)
{
  GtkTreeIter iter;
  int count = n_items;

  (void) data;
  gtk_list_store_clear (store);
  for (int i = 0; i < count; i++)
    {
      const char *item;
      if (all_cjk)
        item = base_items[2 + (i % 8)];
      else if (all_ascii)
        item = base_items[i % 2];
      else
        item = base_items[(i + item_offset) % n_base];
      gtk_list_store_insert_with_values (store, &iter, -1, 0, item, -1);
    }
  gtk_entry_completion_complete (comp);
  return G_SOURCE_REMOVE;
}

static gboolean scheduled = FALSE;

static void
on_changed (GtkEditable *e, gpointer data)
{
  (void) e; (void) data;
  if (scheduled)
    return;
  scheduled = TRUE;
  g_timeout_add (30, populate, NULL);
}

static gboolean
go (gpointer data)
{
  (void) data;
  popover = find_popover (GTK_WIDGET (entry));
  printf ("popover=%p\n", (void *) popover);
  if (popover)
    {
      GtkWidget *sw = gtk_popover_get_child (GTK_POPOVER (popover));
      GtkWidget *tv = sw ? gtk_scrolled_window_get_child (GTK_SCROLLED_WINDOW (sw)) : NULL;
      if (tv && GTK_IS_TREE_VIEW (tv))
        {
          GtkTreeViewColumn *col = gtk_tree_view_get_column (GTK_TREE_VIEW (tv), 0);
          GList *cells = gtk_cell_layout_get_cells (GTK_CELL_LAYOUT (col));
          for (GList *l = cells; l; l = l->next)
            gtk_tree_view_column_set_cell_data_func (col, l->data, log_cell_data, NULL, NULL);
          g_list_free (cells);
        }
    }
  gtk_widget_grab_focus (entry);
  gtk_widget_add_tick_callback (GTK_WIDGET (gtk_widget_get_root (entry)),
                                on_tick, NULL, NULL);
  gtk_editable_set_text (GTK_EDITABLE (entry), "/home/xuqianhui/");
  return G_SOURCE_REMOVE;
}

static gboolean
stop (gpointer data)
{
  (void) data;
  printf ("SUMMARY n_items=%d samples=%d mapped_samples=%d changes=%d last=%dx%d\n",
          n_items, sample_count, mapped_samples, change_count, last_w, last_h);
  g_application_quit (G_APPLICATION (data));
  return G_SOURCE_REMOVE;
}

static void
activate (GtkApplication *app, gpointer user_data)
{
  GtkWidget *win, *box;
  GtkCellRenderer *cell;

  (void) user_data;
  if (g_getenv ("EC_N"))
    n_items = atoi (g_getenv ("EC_N"));
  if (g_getenv ("EC_MS"))
    run_ms = atoi (g_getenv ("EC_MS"));
  if (g_getenv ("EC_OFFSET"))
    item_offset = atoi (g_getenv ("EC_OFFSET"));
  if (g_getenv ("EC_ALL_CJK")) all_cjk = 1;
  if (g_getenv ("EC_ALL_ASCII")) all_ascii = 1;

  if (g_getenv ("EC_FONT"))
    g_object_set (gtk_settings_get_default (), "gtk-font-name", g_getenv ("EC_FONT"), NULL);
  if (g_getenv ("EC_SCALE"))
    {
      char *f = g_strdup_printf ("%.1f", atof (g_getenv ("EC_SCALE")));
      g_object_set (gtk_settings_get_default (), "gtk-xft-dpi", (int)(96*1024*atof (f)), NULL);
      g_free (f);
    }
  win = gtk_application_window_new (app);
  gtk_window_set_title (GTK_WINDOW (win), "ECREPRO");
  gtk_window_set_default_size (GTK_WINDOW (win), 1000, 600);
  box = gtk_box_new (GTK_ORIENTATION_VERTICAL, 0);
  gtk_window_set_child (GTK_WINDOW (win), box);

  entry = gtk_entry_new ();
  gtk_widget_set_hexpand (entry, TRUE);
  gtk_box_append (GTK_BOX (box), entry);

  store = gtk_list_store_new (1, G_TYPE_STRING);
  comp = gtk_entry_completion_new ();
  gtk_entry_completion_set_model (comp, GTK_TREE_MODEL (store));
  gtk_entry_completion_set_text_column (comp, 0);
  gtk_entry_completion_set_inline_completion (comp, FALSE);
  gtk_entry_completion_set_inline_selection (comp, TRUE);
  gtk_entry_completion_set_popup_single_match (comp, TRUE);
  cell = gtk_cell_renderer_text_new ();
  g_object_set (cell, "xpad", 6, NULL);
  gtk_cell_layout_pack_start (GTK_CELL_LAYOUT (comp), cell, FALSE);
  gtk_cell_layout_add_attribute (GTK_CELL_LAYOUT (comp), cell, "text", 0);
  gtk_entry_set_completion (GTK_ENTRY (entry), comp);
  g_signal_connect (entry, "changed", G_CALLBACK (on_changed), NULL);

  gtk_window_present (GTK_WINDOW (win));
  t0 = g_get_monotonic_time () / 1e6;
  g_timeout_add (300, go, NULL);
  g_timeout_add (300 + run_ms, stop, app);
}

int
main (int argc, char **argv)
{
  GtkApplication *app = gtk_application_new ("org.example.ec",
                                             G_APPLICATION_NON_UNIQUE);
  int status;
  (void) argc; (void) argv;
  g_signal_connect (app, "activate", G_CALLBACK (activate), NULL);
  status = g_application_run (G_APPLICATION (app), argc, argv);
  g_object_unref (app);
  return status;
}
```

