# GTK !10837 / issue #8610 — arm64 chroot 构建与真机（TB322FC）运行时验证（2026-12-26，批次 D3）

状态：**arm64 chroot 两套 libgtk-4 均构建成功（patched / base，各 1868 / 1872 步全绿）；设备侧（arm64 sid,
phoc 合成器）做到改前/改后对照：未打补丁 base 弹窗高度在 `228 ↔ 268` 之间抖动（10 s 内 25/27 次变化），
patched 稳定在 `258`（1 次变化）。系统库 0 改动（sha 前后一致），设备 `/tmp/gtk10837` 已清理。**
**未证实项见 §6**：headless weston 下弹窗不 mapped、设备 stock GTK 4.24.1 基线不可比、chroot 缺 sassc/cargo
（本轮用宿主交叉编译的 arm64 grass 绕开，属需登记的人工门）。

## 0. 数字结论

| 项 | 值 |
|---|---|
| chroot | `/opt/elden/arm64-sid`（Debian sid arm64, glibc 2.43, gcc 16.2, meson 1.12.1, ninja 1.13.2） |
| 设备 | TB322FC `root@192.168.7.1`，aarch64，**glibc 2.44-6**，`libgtk-4-1 4.24.1+ds-1`，Linux b 槽 |
| 构建入口 | `sudo -n /usr/local/sbin/elden-chroot-build <src> --name <n> -- <meson args>`（NOPASSWD 生效） |
| patched 产物 | `/opt/elden/arm64-sid/build-gtk10837-arm64-patched/build/gtk/libgtk-4.so.1.2502.0`，17,307,864 B，sha256 `ce2466469779848fc8ca39e1c4b838a5f19c522e06a18d728e53f3faccd4faba` |
| base 产物 | `/opt/elden/arm64-sid/build-gtk10837-arm64-base/build/gtk/libgtk-4.so.1.2502.0`，17,242,328 B，sha256 `272de7e354219c9a50f0ec438af0e07013053d9dc3ea62c708c9e026b3c0097d` |
| 两套 NEEDED | 完全一致（`diff` 空） |
| 设备系统 libgtk（每进程 `LD_LIBRARY_PATH` 隔离，未替换） | `de51a7cec8056d4d7ead6b8d6c4bec24fdf563109589ca0431d8b659aa0d0948`（前后一致） |

设备侧运行时对照（`EC_MS=8000/10000`、11 匹配项、**phoc 合成器**、`FONTCONFIG_FILE=/etc/fonts/fonts.conf`、
`GSK_RENDERER=cairo`、uid 1001，`EC_FONT` 显式指定）：

| libgtk-4（arm64） | 字体 | 采样 | popup 尺寸变化次数 | 结局 |
|---|---|---:|---:|---|
| base（main `9fae511e77`，无该 hunk） | `DejaVu Sans 11` | 27 帧 / 10 s | **25** | `228 ↔ 268` 交替（`minch 220 ↔ 260`，`cg 26,26 ↔ 22,22`，`lastrow 8 ↔ 10`），`rowcalls` 80→1568 自激 |
| main + !10837（patched） | `DejaVu Sans 11` | 35 帧 / 10 s | **1** | 稳定 `258`（`minch=250=10*ceil(274/11)`，`cg=26,26`，`rowcalls=106`） |
| base | `Cantarell 11` | 34 帧 / 10 s | **27** | 同 `228 ↔ 268`，`rowcalls` 102→1714 |
| patched | `Cantarell 11` | 30 帧 / 10 s | **1** | 稳定 `258`（`minch=250`，`rowcalls=84`） |
| 设备默认字体 `Adwaita Sans 11`（gsettings） | — | base 14 / patched 15 帧 | base 1 / patched 1 | 两套都稳（`minch=240`，`tv_measure=264`，ASCII/CJK 行高同为 24）⇒ 默认字体下不可复现 |
| 设备 stock GTK 4.24.1（sys） | `DejaVu Sans 11` | 8 帧 / 8 s | 0 | **popup 未 mapped**（`mapped_samples=1`），基线不可比（§6） |

与宿主 x86_64 结论（同补丁、Xvfb 1200x800、`Ubuntu 11`：base 473 次 / patched 1 次，patched 稳定 252=250+2 边框）
在数值上一致：本机 patched `minch` 同为 `250`，设备 CSS 边框 8 px ⇒ `258`；base 同样是「两态翻转」（设备 220↔260，
宿主 210↔260），差异只来自字体度量（DejaVu ASCII 22 / CJK 26，宿主 Ubuntu ASCII 21 / CJK 26）。

## 1. arm64 chroot 构建（patched + base）

### 1.1 源树准备（宿主 `/tmp`，不改仓内源码）

`/tmp/gtk10837-rework/repo` = patched（4.25.2 + `f9e07ddc77`），`/tmp/gtk10837-rework/wt-main` = 干净 main `9fae511e77`；
`diff -rq --exclude=.git --exclude=subprojects` 只差 `gtk/deprecated/gtkentrycompletion.c`（12+1 行 hunk，与
`../drafts/gtk-10837-rework-20261226/0001-...patch` 一致）。

```sh
mkdir -p /tmp/gtk10837-arm64
rsync -a --exclude=.git /tmp/gtk10837-rework/repo/    /tmp/gtk10837-arm64/src-patched/
rsync -a --exclude=.git /tmp/gtk10837-rework/wt-main/ /tmp/gtk10837-arm64/src-base/
# base 树补齐 subproject 备料（上游源码，不含补丁）：pango/subprojects/fontconfig、tiff-4.7.0、libjpeg-turbo-3.1.1、packagecache
```
验证：`grep -c "stable row height"` patched=1 / base=0；`md5sum` base 与 wt-main 的 `gtkentrycompletion.c` 相同
（`8a2ce472c7f338b260b232c982b11988`）。

### 1.2 首轮 setup 失败（chroot 缺 sassc 与 cargo）

```
Program sassc found: NO
Program grass found: NO
Fallback to subproject grass which provides program grass
grass| Program cargo found: NO
subprojects/grass/meson.build:3:8: ERROR: Program 'cargo' not found or not executable
RESULT: FAIL (rc=1)
```

`gtk/theme/Default/meson.build`：`find_program('sassc', native:true, required:false)` 失败即 `find_program('grass',
native:true, required:true)`；chroot 既无 `sassc` 也无 `cargo`/`rustc`（宿主 x86 构建能过是因为宿主
`~/.cargo/bin/cargo` 编了 grass）。**本机不能装包（需 root chroot ⇒ 人工门）**，改用「宿主交叉编译同一上游
grass 作为构建工具」：

```sh
# 宿主：rustc 1.100.1，已装 target aarch64-unknown-linux-gnu
cd /tmp/gtk10837-arm64/src-patched/subprojects/grass
CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc \
  cargo build --release --target aarch64-unknown-linux-gnu --target-dir /tmp/gtk10837-arm64/grass-target
# 首轮未设 LINKER 时 rustc 用宿主 cc + rust-lld 报 "--fix-cortex-a53-843419 is only supported on AArch64"（rc=101），设 LINKER 后 rc=0
# → /tmp/gtk10837-arm64/grass-target/aarch64-unknown-linux-gnu/release/grass（21,385,576 B，aarch64 ELF）
```
- 产物落 `src-*/tools/grass-arm64`（rsync 进 chroot），并用 meson **native file** `[binaries] grass=` 提供
  （`program_from_file_for → ExternalProgram.from_bin_list`，meson 1.12.1 实测生效）。
- **工具正确性对照**：用该 arm64 grass 编译 `gtk/theme/Default/Default-light.scss`
  → sha256 `51091736acc3bd503a1c3d8afd938d5b8d5c7fc1e7b65dda74676edcdb96cb58`，与宿主 x86_64 grass 产物
  `/tmp/gt10837-build/gtk/theme/Default/Default-light.css` **逐字节一致**（156,100 B）。

### 1.3 依赖组合（chroot 系统库 vs subproject）

- 系统可用：glib 2.90.1（≥2.89.3 ✓）、cairo 1.18.4、gdk-pixbuf 2.44.8、harfbuzz 14.4.0、fribidi 1.0.16、
  epoxy 1.5.10、graphene 1.10.8、xkbcommon 1.13.1、wayland 1.26、libX11 等（设备同/更新版本）。
- 系统**不够**：pango 1.58.2（GTK 4.25.2 要 ≥1.59）⇒ meson 自动回落 subproject pango 1.59.1；
  fontconfig 2.17.1 满足 pango 的 `>=2.17` 但编不过 2.19 新 API ⇒ 必须 `--force-fallback-for=fontconfig`
  （已在宿主先验证该 flag 会传进 pango 子项目：日志 `pango| Looking for a fallback subproject for the dependency fontconfig`）。
- 缺 dev 包：`libjpeg.pc`、`libtiff-4.pc` 不存在（只有运行时 so）⇒ 回落 subproject libjpeg-turbo 3.1.1 /
  tiff 4.7.0 ⇒ **`libgtk-4.so.1` 的 NEEDED 里出现 in-tree `libjpeg.so.8.3.2`**（设备只有 `libjpeg.so.62`，见 §2.1）；
  `wayland-protocols` 走 subproject 1.48。
- `--wrap-mode=nodownload` 禁止网络拉取；全部 subproject 均在源树内。

### 1.4 实际命令与 rc

```sh
sudo -n /usr/local/sbin/elden-chroot-build /tmp/gtk10837-arm64/src-patched \
  --name gtk10837-arm64-patched -- \
  --native-file=/build-gtk10837-arm64-patched/src/tools/native-arm64.ini \
  -Dbuildtype=plain -Dx11-backend=true -Dwayland-backend=true -Dbroadway-backend=false \
  -Dwin32-backend=false -Dmacos-backend=false -Dandroid-backend=false \
  -Dmedia-gstreamer=disabled -Dprint-cpdb=disabled -Dprint-cups=disabled -Dvulkan=disabled \
  -Dcloudproviders=disabled -Dsysprof=disabled -Dtracker=disabled -Dcolord=disabled \
  -Daccesskit=disabled -Dintrospection=disabled -Ddocumentation=false -Dman-pages=false \
  -Dbuild-demos=false -Dbuild-testsuite=false -Dbuild-examples=false -Dbuild-tests=false \
  -Df16c=disabled -Dpango:build-testsuite=false -Dpango:build-examples=false \
  -Dlibjpeg-turbo:simd=disabled -Dlibjpeg-turbo:tests=disabled \
  --force-fallback-for=fontconfig --wrap-mode=nodownload
# 日志 /tmp/gtk10837-arm64/build-patched.log：meson setup 汇总 → ninja [1868/1868] → RESULT: PASS（rc=0）

sudo -n /usr/local/sbin/elden-chroot-build /tmp/gtk10837-arm64/src-base \
  --name gtk10837-arm64-base -- （同一组参数，仅 native-file 路径换成 ...-base/...）
# ninja [1872/1872] → RESULT: PASS（rc=0）
```

耗时：setup ~4-5 min，ninja ~5-7 min（arm64 经 qemu binfmt 模拟，每轮全程 <13 min）。

## 2. 设备运行时对照（未替换系统库）

### 2.1 隔离方案（等价可逆，无需 divert/hold）

**没有**替换/覆盖/软链 `/usr/lib/aarch64-linux-gnu/libgtk-4.so.1`，也没有 `dpkg-divert`/`apt install`——只做
**per-process `LD_LIBRARY_PATH` bundle**（验证计划 §5.1 的方案 B，与 §5.2 硬边界一致）：

```
/tmp/gtk10837/lib-{patched,base}/   # 6 个文件，soname 命名
  libgtk-4.so.1          (自编 4.25.2)
  libpango-1.0.so.0 / libpangocairo-1.0.so.0 / libpangoft2-1.0.so.0  (in-tree pango 1.59.1)
  libfontconfig.so.1     (in-tree 2.19.0)
  libjpeg.so.8.3.2       (in-tree libjpeg-turbo 3.1.1，因 GTK NEEDED 该 soname)
/tmp/gtk10837/ec-repro-arm64        # 宿主交叉编译的 C 复现程序（见 §2.2）
```
两个 bundle 的 pango/fontconfig 之外的 5 个文件 `cmp` 相同；`libfontconfig.so.1` 仅 build-id 差异（各用各自构建的）。

设备侧校验（`ldd`，rc=0）：
```
libgtk-4.so.1        => /tmp/gtk10837/lib-patched/libgtk-4.so.1
libpangocairo-1.0.so.0 => /tmp/gtk10837/lib-patched/libpangocairo-1.0.so.0
libfontconfig.so.1   => /tmp/gtk10837/lib-patched/libfontconfig.so.1
libpango-1.0.so.0    => /tmp/gtk10837/lib-patched/libpango-1.0.so.0
libpangoft2-1.0.so.0 => /tmp/gtk10837/lib-patched/libpangoft2-1.0.so.0
libjpeg.so.8.3.2     => /tmp/gtk10837/lib-patched/libjpeg.so.8.3.2
（其余 tiff/glib/cairo/gdk-pixbuf/harfbuzz/X11… 走 /usr/lib/aarch64-linux-gnu，无 "not found"）
```
运行时实际加载路径（`LD_DEBUG=libs`，rc=0）：
```
442225: calling init: /tmp/gtk10837/lib-base/libgtk-4.so.1
442284: calling init: /tmp/gtk10837/lib-patched/libgtk-4.so.1
```
⇒ 进程内加载的是自编库，系统 libgtk 未被触碰。

### 2.2 C 复现程序（arm64）

沿用验证计划附录 A 的 `ec-repro.c`（宿主 x86_64 同源），用 `aarch64-linux-gnu-gcc 15.2` + chroot 头/库交叉编译
（设备无 `libgtk-4-dev`，且 AGENTS 禁止在平板编译）：

```sh
PKG_CONFIG_LIBDIR=/opt/elden/arm64-sid/usr/lib/aarch64-linux-gnu/pkgconfig:/opt/elden/arm64-sid/usr/share/pkgconfig \
PKG_CONFIG_SYSROOT_DIR=/opt/elden/arm64-sid \
aarch64-linux-gnu-gcc --sysroot=/opt/elden/arm64-sid -O0 -g -Wno-deprecated-declarations \
  -DGDK_DISABLE_DEPRECATION_WARNINGS -DGTK_DISABLE_DEPRECATION_WARNINGS \
  ec-repro.c -o ec-repro-arm64 $(pkg-config --cflags gtk4) $(pkg-config --libs gtk4)   # rc=0
# ELF 64-bit LSB pie, ARM aarch64；NEEDED: libgtk-4.so.1 libgio-2.0.so.0 libgobject-2.0.so.0 libglib-2.0.so.0 libc.so.6
```

### 2.3 headless weston：弹窗不 mapped（结构性，见 §6）

`weston 16.0.2 --backend=headless --no-config --shell={desktop,kiosk} --width=1200 --height=800`（uid 1001）：
帧时钟 60 Hz（5 s 内 299-300 帧）但 `mapped_samples=0, changes=0`。原因：`gtk_entry_completion_popup()`
在 `gtk/deprecated/gtkentrycompletion.c:1208` 先判 `gtk_widget_has_focus(text)`；headless weston 无输入设备
⇒ 新 toplevel 不会被 activate ⇒ entry 无 `has_focus` ⇒ popup 永不 present。
（同一 bundle 在设备合成器 phoc 下正常 mapped，见 §2.4。）

### 2.4 设备合成器（phoc，live phosh session，uid 1001）结果

执行方式（`device/scripts/device-lock.sh -w …` 内，`timeout -k` 包裹；均在锁内）：

```sh
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 HOME=/home/xuqianhui1001 \
  WAYLAND_DISPLAY=wayland-0 GDK_BACKEND=wayland GSK_RENDERER=cairo \
  FONTCONFIG_FILE=/etc/fonts/fonts.conf LD_LIBRARY_PATH=/tmp/gtk10837/lib-<base|patched> \
  EC_MS=10000 EC_FONT='DejaVu Sans 11' timeout -k 5 30 /tmp/gtk10837/ec-repro-arm64
```

关键 STATE（base，DejaVu Sans 11）：
```
STATE 1.294 w=956 h=228 mapped=1 minch=220 sw_h=220 tv_h=220 sw_measure=220/220 tv_measure=274/274 cg=26,26 lastrow=8  rowcalls=80
STATE 1.692 w=956 h=268 mapped=1 minch=260 sw_h=260 tv_h=260 sw_measure=260/260 tv_measure=274/274 cg=22,22 lastrow=10 rowcalls=146
STATE 2.151 w=956 h=228 mapped=1 minch=220 ... cg=26,26 lastrow=8  rowcalls=204
...
STATE 9.828 w=956 h=268 ... rowcalls=1510
STATE 10.188 w=956 h=228 ... rowcalls=1568
SUMMARY n_items=11 samples=27 mapped_samples=26 changes=25 last=956x228
```
patched（DejaVu Sans 11）：
```
STATE 0.643 w=956 h=258 mapped=1 minch=250 sw_h=250 tv_h=250 sw_measure=250/250 tv_measure=274/274 cg=26,26 lastrow=9 rowcalls=106
SUMMARY n_items=11 samples=35 mapped_samples=29 changes=1 last=956x258
```
- 尺寸分布：base-dejavu `h=228` 13 次 / `h=268` 12 次（25 次变化）；base-cantarell `h=228` 14 次 / `h=268` 13 次
  （27 次变化）。patched 两字体都只有 1 次（初始 → 258）。
- 机理与宿主一致：base 的 `gtk_tree_view_column_cell_get_size()` 在 CJK 行（26）与 ASCII 行（22）之间翻转
  （`lastrow 8 ↔ 10`），`min_content_height = 10*height` 在 220↔260 之间自激（`rowcalls` 线性增长到 1568/1714）；
  patched 用 `ceil(274/11)=25` ⇒ 恒 250，10 行完整可见。
- 设备默认字体 `Adwaita Sans 11`（gsettings 默认值）：base 与 patched 都 `changes=1, h=248/minch=240`
  （`tv_measure=264`，ASCII/CJK 行高同为 24）⇒ **默认字体下不触发抖动**，需显式字体（DejaVu/Cantarell/Lato/Inter/ Liberation）。
- 采样率说明：phoc 帧时钟由合成器驱动（无 damage 不重绘），稳定态约 3 帧/s（patched 35 帧/10 s 含打开阶段），
  抖动态自激 damage 把样本推到 25-27 帧/10 s。判据仍是 `changes` 与 `rowcalls` 增长，不是 60 Hz 帧数。

### 2.5 收尾：恢复与读回校验

- 设备 `/tmp/gtk10837` 整目录 `rm -rf`（含 bundle、repro、脚本、日志），`ls` 确认不存在；`ps -eo comm | grep -cx
  weston` = 0、`grep -cx ec-repro-arm64` = 0。
- 系统库 sha256（**运行前 = 运行后**，逐条一致）：

| 文件 | sha256 |
|---|---|
| `/usr/lib/aarch64-linux-gnu/libgtk-4.so.1` | `de51a7cec8056d4d7ead6b8d6c4bec24fdf563109589ca0431d8b659aa0d0948` |
| `/usr/lib/aarch64-linux-gnu/libpango-1.0.so.0` | `b42889b99ca1990ec963057da5041bba509cc4ffe58f822e8ffcade53e498069` |
| `/usr/lib/aarch64-linux-gnu/libfontconfig.so.1` | `98e848108a3b17df6c53e11c0e6dd5481cedecbfb2ec78ce6ecca5599551c4c7` |
| `/usr/lib/aarch64-linux-gnu/libjpeg.so.62` | `cb5ea34aa44a2451ee7172f904eaa7d5f93dff3a25ff644eadba743e5e23c1ad` |
| `/usr/lib/aarch64-linux-gnu/libharfbuzz-subset.so.0` | `5eae092c87d8ae2675e67def19aaf19d7a6a361b9615ce5ebaa6cab0e2ef5d09` |

⇒ 没有发生任何「替换系统库」的动作，因此不需要备份原路径/divert/hold 恢复；等价可逆方案 = per-process
`LD_LIBRARY_PATH` + sha 前后比对 + `/tmp` 全清。

## 3. 每一步命令 / rc（汇总）

| # | 命令（要点） | rc |
|---|---|---:|
| 1 | `rsync` 两棵源树 + 补 base 的 subproject 备料 | 0 |
| 2 | 宿主 `cargo build --target aarch64-unknown-linux-gnu`（grass，未设 LINKER） | 101 |
| 3 | 同上设 `CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc` | 0 |
| 4 | `qemu-aarch64 -L /opt/elden/arm64-sid grass --style expanded Default-light.scss` → 与宿主 CSS 同 sha | 0 |
| 5 | chroot 首轮 setup（无 sassc/cargo） | 1 |
| 6 | `sudo -n elden-chroot-build … --native-file=… -patched` | 0（1868/1868 PASS） |
| 7 | `sudo -n elden-chroot-build … --native-file=… -base` | 0（1872/1872 PASS） |
| 8 | `aarch64-linux-gnu-gcc --sysroot=/opt/elden/arm64-sid` 编 `ec-repro-arm64` | 0 |
| 9 | `device-ctl who`（锁内）| 0（在线/Linux/b 槽） |
| 10 | `scp` bundle+repro+脚本到设备 `/tmp/gtk10837`（锁内） | 0 |
| 11 | `ldd`（带 `LD_LIBRARY_PATH`）确认 6 个文件走 bundle、无 not found | 0 |
| 12 | headless weston（desktop / kiosk）跑 sys/base/patched | 0（但 popup mapped=0） |
| 13 | live phoc：sys / base / patched × 默认字体、Noto Sans 11、DejaVu Sans 11、Cantarell 11、位移 0..13、scale 0.75..1.5 | 0（全部） |
| 14 | `LD_DEBUG=libs` 确认 base/patched 各加载 `/tmp/gtk10837/lib-*/libgtk-4.so.1` | 0 |
| 15 | `rm -rf /tmp/gtk10837` + 进程/`sha256sum` 读回 | 0 |

## 4. 未证实 / 已知局限

1. **设备 stock GTK 4.24.1（sys）基线不可比**：同条件下 popover 未 mapped（`mapped_samples=1, changes=0`，
   只有初始 `STATE 0.302 w=0 h=0 mapped=0`），原因未定（4.24.1 的 popup 路径/focus 语义与 4.25.2 不同？）。
   ⇒ issue 里「4.18.5 复现」在本机 4.24.1 上**未证实**；本报告只给 base(main 9fae511e77) vs patched 的对照。
2. **headless weston 不可用**（结构性）：需激活/输入；设备有 `wtype`/`ydotool` 但 headless weston 无 libinput
   设备、也无 zwp_virtual_keyboard。要 headless 复现需装带 test-plugin 的 weston 或换 wlroots 合成器（未做）。
3. **帧率语义不同**：设备采样由 phoc 帧时钟驱动（~3 帧/s 稳定态），不像宿主 Xvfb 恒定 60 Hz；因此
   「变化次数」不可与宿主 473 直接比绝对值，只能比「是否自激翻转 + rowcalls 增长」。
4. **窗口在用户会话中短暂出现**：每轮 3-10 s，共约 20 轮（无键盘/指针注入，只 present 一个 `ECREPRO`
   窗口 + popup）。是否被锁屏/其他窗口完全遮挡未单独确认（popup 能 mapped 说明 toplevel 已 activate）。
5. **未做的验证**：真实用户键盘输入路径（issue 原始 `ec_repro.py`/Nautilus）、`-O2`/安装态构建、GTK 测试套件、
   Wayland-only 构建（本轮 X11+Wayland 双后端）、clang-format。
6. **构建侧的人工门（见 §5）**：chroot 缺 `sassc`/`cargo`、缺 `libjpeg-dev`/`libtiff-4-dev`、缺 pango≥1.59 与
   fontconfig≥2.19——本轮全部用「subproject + 宿主交叉编译的 arm64 grass」绕开，不是旧件绕过，但需在
   chroot 补齐（需 root ⇒ 人工门）才算长期可复现。

## 5. 人工门（需用户/root 交互，本轮未硬闯）

- `sudo chroot /opt/elden/arm64-sid apt-get install sassc`（或 `cargo`/`rustc`）—— 让 chroot 不再依赖
  宿主交叉编译的 grass；当前绕法需要 `budget: 每次构建前手工重新交叉编译 grass + 写 native file`。
- `sudo chroot /opt/elden/arm64-sid apt-get install libjpeg-dev libtiff-dev` —— 避免 GTK 链到 in-tree
  `libjpeg.so.8.3.2`（与设备 `libjpeg.so.62` 不同 soname，bundle 必须多带一个文件）。
- chroot 里 pango/fontconfig 若升到 ≥1.59/≥2.19，可去掉 `--force-fallback-for=fontconfig` 与 in-tree
  pango/fontconfig bundle（否则设备端必须带 `FONTCONFIG_FILE=/etc/fonts/fonts.conf`，因为 subproject
  fontconfig 的默认配置前缀不是 `/etc`）。

## 6. 证据落盘路径

宿主 `/tmp/gtk10837-arm64/evidence/`：

- 构建：`build-patched.log`（1868/1868 PASS）、`build-base.log`（1872/1872 PASS）、`grass-build2.log`（rc=0）、
  `grass-build.log`（首轮 rc=101）
- 设备运行时（phoc，主判据）：`final-base-dejavu.log`、`final-patched-dejavu.log`、`final-base-cantarell.log`、
  `final-patched-cantarell.log`、`final-sys-dejavu.log`
- 设备运行时（phoc，辅证/扫描）：`lv-{sys,base,patched}-def.log`、`lv-{base,patched}-noto.log`、
  `live-{sys,base,patched}.log`、`probe-{sys,base,patched}.log`（位移/字体/scale 扫描的末次结果）
- headless weston（不 mapped）：`out-base.log`、`out-sys.log`
- 脚本：`run.sh`、`run-headless.sh`、`probe2.sh`、`scan1.sh`

其他宿主产物（未入仓）：
- chroot 构建树：`/opt/elden/arm64-sid/build-gtk10837-arm64-{patched,base}/build/gtk/libgtk-4.so.1.2502.0`
- 源树与 bundle：`/tmp/gtk10837-arm64/src-{patched,base}/`、`/tmp/gtk10837-arm64/bundle/{patched,base}/`
- 交叉编译的 arm64 grass：`/tmp/gtk10837-arm64/grass-target/aarch64-unknown-linux-gnu/release/grass`
（设备侧 `/tmp/gtk10837` 已删除，设备无残留。）

## 7. 判据结论（给 reviewer/主会话）

- ARM64 构建：既证（两套都过，NEEDED 一致，sha 已记）。
- 改前/改后运行时：既证（base 自激 220↔260，25-27 次/10 s；patched 恒 250，1 次），且与宿主 x86_64 结论
  （base 473 次 / patched 1 次，`minch=250`）一致。
- 设备 stock 4.24.1、headless weston、WIP 项：未证实（§4）。
- 变更面：仅本报告 1 个新文件；设备 0 系统改动（sha 前后一致）；仓内无 commit/push/外发。

## 8. MR 描述同步（2026-12-27）

`phosh/gtk/gtk-10837/drafts/gtk-10837-rework-20261226/MR-DESC.md` 的 `Verification scope` 已从旧口径（仅 x86_64 compile-check / no device testing）更新为本报告读数：x86_64 4.25.2 patched/base + arm64 chroot 构建 + live phoc 设备运行时对照，并保留未证实边界（stock GTK 4.24.1 不可比、headless weston 不 mapped、真实键盘输入未测）；未 push/外发。
