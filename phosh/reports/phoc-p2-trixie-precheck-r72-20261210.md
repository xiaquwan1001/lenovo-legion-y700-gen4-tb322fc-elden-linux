# phoc IM popup（P2）— trixie sysroot 重编预检（第七十二轮，2026-12-10）

> 性质：**主机侧预检记录**。零上机、零外发、未碰设备、未改补丁文件、未改 `TASKS/**`。
> 唯一写入 = `out/phoc-p2-trixie-r72/`（构建树/日志/脚本）与本报告。
> 对应 `TASKS/UPSTREAM.md` §7 行「phoc: zwp_input_popup_surface 实现（P2）」的下一步 = 「先按 trixie sysroot
> 重编预检（PITFALLS #782），再按 §7 投」。

## 0. 结论（一句话）

**P2 件现在可以上机试（形态必须仍是私有 bundle + wrapper，与在役 phoc059 同款），不需要再改补丁**：
三枚补丁（0001 / 0001+0002 / 0001+0002+0003）**自身零高版本 wayland-server 符号**，全件仅 2 个
1.26-only 符号且都来自**嵌入的 wlroots 0.20.2**（0001 之前就存在的依赖）；纯 trixie 1.23.1 链接**结构性不可行**
（wlroots 0.20.2 硬要 `>=1.24.0`），PITFALLS #782 的两条判据本轮均复现且判定为「bundle 形态下已闭」。

## 1. 三块读数摘要

| # | 判据 | 读数 |
|---|---|---|
| ① | 构建入口与 rc | 纯 trixie `meson setup` **rc=1**（wayland-server 1.23.1 < 1.24）；lane/1.26 环境 `meson setup` rc=0 + `ninja src/phoc` **rc=0（559/559）**，三变体全绿 |
| ② | 高版本 wayland-server 符号数（对设备 1.23.1） | 全件 UND∩libwayland-server(1.26) = 69，其中 **不在 1.23.1 = 2**（`wl_resource_get_interface`、`wl_resource_post_error_vargs`）；**三变体完全相同，phoc 自有对象贡献 = 0** |
| ③ | qemu 预检 | bundle 形态 `qemu-aarch64 … phoc --version` → `Phoc 0.59.0 - Phone compositor`，**rc=0**（v1 / v12 / v2 全部）；纯 trixie 形态 → `symbol lookup error: … wl_resource_post_error_vargs`，rc=127（#782 原样复现） |

## 2. 环境与基线

- 基线树：phoc 上游 main `51808950fc4fb2cf3fc4c22d1d608b5ee9038fe9`（`v0.59.0-8-g5180895`），
  由现有 worktree `out/phoc-stack-r65/phoc-src` 用 `git archive 5180895` 导出（只读，不写 git 仓）。
- 补丁：`patches-userland/phoc-ime-popup-20261129/000{1,2,3}-*.patch`，**未改一字**；
  `patch -p1 --fuzz=0` 三枚全 CLEAN（日志 `logs/01-patch-v1.log`、`02-patch-v12.log`、`02-patch-v2.log`）。
- trixie sysroot：`out/sysroot-trixie-arm64`（1.8 GB，仓内既有，未新建大 sysroot）；
  `wayland-server.pc` = **1.23.1**、`libwayland-server.so.0.23.1`（134 792 B，导出 **118** 个函数，全部无版本标签/Base）。
- 对照 1.26：`build/sync-phoc-20261129/_opt/wayland/lib/libwayland-server.so.0.26.0`（导出 **125** 个）。
- 三变体（独立源树、互不污染）：
  `v1-src` = 0001 only；`v12-src` = 0001+0002（任务书口径的「两枚 P2 补丁」）；`v2-src` = 0001+0002+0003（交付目录全量）。

## 3. ① 构建入口与 rc

### 3.1 纯 trixie sysroot：不可行（根因定位，不是补丁问题）

```sh
cd /home/xuqianhui/y700-elden/out/phoc-p2-trixie-r72
# 只从 trixie sysroot 解析 pkg-config（无 lane _pkggen / _opt 覆盖）
meson setup pre-trixie v2-src --cross-file tools/cross-trixie.ini \
  -Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled --default-library=static
# rc=1
```
读数（`logs/04-meson-trixie-only.log`）：

```
Dependency gmobile found: NO. Found 0.3.1 but need: '>= 0.6.0'
wlroots| Dependency wayland-server found: NO found 1.23.1 but need: '>=1.24.0'
v2-src/meson.build:65:4: ERROR: Problem encountered: Wlroots subproject not found but enabled
MESON_RC=1
```

**定因隔离**（把 gmobile/pixman/wp-protocols 换回 lane 版，只留 wayland 走 trixie）：

```sh
meson setup pre-hybrid v2-src --cross-file tools/cross-hybrid.ini \
  -Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled --default-library=static
# rc=1 → 唯一缺项 = wayland-server >=1.24.0
```
读数（`logs/03-meson-hybrid.log`）：

```
wlroots| Dependency wayland-server found: NO found 1.23.1 but need: '>=1.24.0' (cached)
wlroots| v2-src/subprojects/wlroots-0.20.x/meson.build:96:17: Exception: Dependency 'wayland-server' is required but not found.
v2-src/meson.build:65:4: ERROR: Problem encountered: Wlroots subproject not found but enabled
MESON_RC=1
```

即：phoc 0.59 的 `meson.build:72` 硬要 `wlroots-0.20 >= 0.20.2`，trixie 系统 wlroots 是 **0.18.2**（不满足）；
嵌入的 wlroots 0.20.2 又硬要 `wayland-server >= 1.24`。**1.23.1 在数学上编不出这条链**，与 P2 补丁无关。

### 3.2 lane 环境（1.26 私有 wayland）：三变体构建 rc=0

复用现成 lane 交叉文件 `build/sync-phoc-20261129/_cross-aarch64-phoc-lane.ini`
（`_opt/wayland` = 1.26.0 私有 wayland + libdrm 2.4.134 + xkbcommon 1.13.1；pixman 0.46.2；wp-protocols 1.47；
交叉编译器 `build/tools/cc-aarch64-trixie.sh`，`--sysroot=out/sysroot-trixie-arm64`）：

```sh
cd /home/xuqianhui/y700-elden/out/phoc-p2-trixie-r72
for v in v1 v12 v2; do
  meson setup b-$v $v-src --cross-file /home/xuqianhui/y700-elden/build/sync-phoc-20261129/_cross-aarch64-phoc-lane.ini \
    -Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled --default-library=static
  ninja -C b-$v -j8 src/phoc
done
```

| 变体 | meson setup rc | ninja rc | 目标数 | 日志 |
|---|---|---|---|---|
| v1（0001） | 0 | **0** | 559/559 | `logs/05-meson-v1-lane.log`、`06-ninja-v1.log` |
| v12（0001+0002） | 0 | **0** | 559/559 | `logs/05b-meson-v12-lane.log`、`06b-ninja-v12.log` |
| v2（0001+0002+0003） | 0 | **0** | 559/559 | `logs/05-meson-v2-lane.log`、`06-ninja-v2.log` |

（并发度 `-j8`；本件是小 C 构建、时长 <2 min，按项目规范未取构建槽位，未手写 `-j28`。）

### 3.3 产物

| 变体 | `file` | 字节（未 strip） | sha256 | NEEDED | 缺失 | max GLIBC | RUNPATH |
|---|---|---|---|---|---|---|---|
| v1 | ELF 64-bit aarch64 pie, dynamically linked, for GNU/Linux 3.7.0 | 8 766 112 | `47ac5a9a99a16f8c747beb8d92008ae4ed278c20c327fe4d85f38cc99f750bb6` | 39 | **0** | 2.38 | 构建目录 RUNPATH（部署前 `patchelf --remove-rpath`，见 §5） |
| v12 | 同上 | 8 769 416 | `e8c67efb…` 同 v2 量级（见下行注） | 39 | **0** | 2.38 | 同上 |
| v2 | 同上 | 8 769 096 | `e8c67efb5d745f772fec9a149cc04218ab261521549cc7e2b9e679d60c0c71f0` | 39 | **0** | 2.38 | 同上 |

> 上表 sha256 全部是 `b-*/src/phoc`（未 strip、仍带构建 RUNPATH）。部署形态的 `patchelf --remove-rpath` 副本另算：
> `bundle-v1/phoc` = `46c5f168…b05c637`、`bundle-v2/phoc` = `e7231687…cae365`、`bundle-v12/phoc` = `b99a6cdf…193351`
> （`sha256sum bundle-v{1,2,12}/phoc`，`logs/07-artifact-basic.log`）。
NEEDED 解析来源逐项见 `logs/10-needed-v1.log` / `10-needed-v2.log`（bundle 命中 8 项、其余 31 项命中 trixie sysroot，
`libwlroots*` 不在 NEEDED = 静态嵌入 ✓）。`strings | grep -c sysroot-sid` = **0**（`logs/12-misc-readings.log`）。

## 4. ② 符号版本表（对设备 wayland-server 1.23.1）

判据 = **在 trixie sysroot 的 `libwayland-server.so.0` 里 `objdump -T` 能查到同版本符号**（1.23.1 的导出全部无
`@@` 版本标签，故「版本需求 ≤ 1.23.1」等价于「符号在 1.23.1 导出表里存在」）。

### 4.1 1.26 独有导出（125 − 118 = 7 个）

```sh
objdump -T out/sysroot-trixie-arm64/usr/lib/aarch64-linux-gnu/libwayland-server.so.0        # 118 条
objdump -T build/sync-phoc-20261129/_opt/wayland/lib/libwayland-server.so.0                 # 125 条
```
```
wl_display_remove_socket_fd        wl_global_set_withdrawn_listener   wl_resource_post_error_vargs
wl_fixes_handle_ack_global_remove  wl_resource_get_interface          wl_shm_buffer_ref
wl_shm_buffer_unref
```
（`logs/08-symbol-audit.log`）

### 4.2 三变体的二进制级需求（完全相同）

```sh
python3 out/phoc-p2-trixie-r72/tools/symbol-audit.py v1 v12 v2
```
| 变体 | UND 动态符号总数 | 其中属 libwayland-server(1.26) 导出集 | **不在 1.23.1** |
|---|---|---|---|
| v1（0001） | 1363 | 69 | **2** |
| v12（0001+0002） | 1363 | 69 | **2** |
| v2（0001+0002+0003） | 1363 | 69 | **2** |

v1 与 v2 的 UND 符号集**逐一相同**（`tools/dynsym-diff.sh` → 两个方向的差集都为空，`logs/13-dynsym-diff.log`）：
**补丁加上去的两半没有引入任何一个新的外部符号**。

### 4.3 那 2 个高版本符号的归属 —— 全部来自嵌入的 wlroots，不是 P2 代码

| 符号 | 1.23.1 导出 | 1.26 导出 | 引用它的对象 | 上游来源 |
|---|---|---|---|---|
| `wl_resource_post_error_vargs` | **无** | 有 | `subprojects/wlroots-0.20.x/libwlroots-0.20.a.p/types_wlr_compositor.c.o` | wlroots `types/wlr_compositor.c:884` |
| `wl_resource_get_interface` | **无** | 有 | `subprojects/wlroots-0.20.x/libwlroots-0.20.a.p/xwayland_xwm.c.o` | wlroots xwm |

```sh
python3 out/phoc-p2-trixie-r72/tools/obj-attribution.py v1 v12 v2   # phoc-own 对象 102 个，wlroots 对象 510 个
```

**phoc 自有对象（含三个补丁动过的 5 个文件）合计需要 42 个 libwayland-server 符号，逐一对 1.23.1 全命中**
（`logs/09-obj-attribution.log`）；补丁动到的对象只用到 1.23.1 早就有的 API：

| 补丁动到的对象 | 需要的 wayland-server 符号 | 1.23.1 有 |
|---|---|---|
| `src/input-method-relay.c`（0001） | `wl_list_init`、`wl_list_insert`、`wl_list_remove`、`wl_resource_get_client`、`wl_resource_get_version` | 5/5 yes |
| `src/input-popup.c`（0001，新文件） | `wl_list_insert`、`wl_list_remove` | 2/2 yes |
| `src/output.c`（0002+0003） | `wl_list_empty`、`wl_list_init`、`wl_list_insert`、`wl_list_remove` | 4/4 yes |
| `src/render.c`（0002） | `wl_list_init`、`wl_list_insert`、`wl_list_remove` | 3/3 yes |

### 4.4 「哪一半引入了高版本符号」的回答

**哪一半都没有。** 0001-only、0001+0002、0001+0002+0003 三个变体的高版本符号集合**恒等于**
{`wl_resource_get_interface`, `wl_resource_post_error_vargs`}，且这两个都由 **wlroots 0.20.2** 引入 ——
它是 phoc 0.59 在 P2 之前就有的依赖（`phoc meson.build:72` 硬要 `wlroots-0.20 >=0.20.2`），
换掉 P2 补丁也不会消失。⇒ **PITFALLS #782 对 P2 件的判据已闭**：P2 补丁不增加「必须更高 wayland-server」的要求，
上机前置条件只有一条 —— **必须走 bundle 形态**（#782 正文与「2026-11-29 晚更正」已把边界写成
「依赖非 trixie 库的件不许单文件装 `/usr/bin`、`/usr/lib`」）。

## 5. ③ qemu 预检

前置：`patchelf --remove-rpath`（上线形态也要求清 RUNPATH），bundle 库目录 = `bundle-<v>/`
（`libwayland-{server,client,cursor,egl}` + `libdrm.so.2` + `libxkbcommon.so.0`，均 1.26/2.4.134/1.13.1，
与在役 `/usr/local/lib/phoc-059/` 同款形态）：

```sh
cd /home/xuqianhui/y700-elden/out/phoc-p2-trixie-r72
for v in v1 v12 v2; do
  cp b-$v/src/phoc bundle-$v/phoc && patchelf --remove-rpath bundle-$v/phoc
  qemu-aarch64 -L /home/xuqianhui/y700-elden/out/sysroot-trixie-arm64 \
    -E LD_LIBRARY_PATH=$PWD/bundle-$v $PWD/bundle-$v/phoc --version
done
```

| 变体 | 正例（bundle）rc | 输出原文 | 反例（纯 trixie，无 bundle）rc | 反例输出 |
|---|---|---|---|---|
| v1 | **0** | `Phoc 0.59.0 - Phone compositor` | 127 | `symbol lookup error: … undefined symbol: wl_resource_post_error_vargs` |
| v12 | **0** | `Phoc 0.59.0 - Phone compositor` | 127 | 同上 |
| v2 | **0** | `Phoc 0.59.0 - Phone compositor` | 127 | 同上 |

（`logs/11-qemu-precheck.log`；反例即 #782 上机故障的原样复现，证明该判据这次确实有判别力 = 阴性对照有效。）

库命中审计：

```sh
qemu-aarch64 -L out/sysroot-trixie-arm64 -E LD_LIBRARY_PATH=$PWD/bundle-v2 -E LD_DEBUG=libs \
  $PWD/bundle-v2/phoc --version 2>&1 | grep "calling init"
```
```
calling init: …/bundle-v2/libxkbcommon.so.0
calling init: …/bundle-v2/libdrm.so.2
calling init: …/bundle-v2/libwayland-server.so.0
```
零 `sysroot-sid` 路径（`logs/12-misc-readings.log`）。`--version` 里 popup 证据串：
`strings bundle-v2/phoc | grep -c zwp_input_popup_surface_v2` = **9**（v1 同为 9）。

## 6. 复现清单（§2–§5 每条读数的命令）

```sh
cd /home/xuqianhui/y700-elden
T=out/phoc-p2-trixie-r72
# 基线源树（只读导出，不写 git）
mkdir -p $T/src-pristine && GIT_OPTIONAL_LOCKS=0 git -C out/phoc-stack-r65/phoc-src archive 5180895 | tar -x -C $T/src-pristine
rsync -a --exclude .git out/phoc-stack-r65/phoc-src/subprojects/ $T/src-pristine/subprojects/
# 三变体
for v in v1 v12 v2; do cp -a $T/src-pristine $T/$v-src; done
P=/home/xuqianhui/y700-elden/patches-userland/phoc-ime-popup-20261129
( cd $T/v1-src  && patch -p1 --fuzz=0 -i $P/0001-*.patch )
( cd $T/v12-src && for f in $P/0001-*.patch $P/0002-*.patch;         do patch -p1 --fuzz=0 -i "$f"; done )
( cd $T/v2-src  && for f in $P/000{1,2,3}-*.patch;                    do patch -p1 --fuzz=0 -i "$f"; done )
# trixie 不可行（两条）
meson setup $T/pre-trixie $T/v2-src --cross-file $T/tools/cross-trixie.ini -Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled --default-library=static
meson setup $T/pre-hybrid $T/v2-src --cross-file $T/tools/cross-hybrid.ini -Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled --default-library=static
# 实建
for v in v1 v12 v2; do
  meson setup $T/b-$v $T/$v-src --cross-file build/sync-phoc-20261129/_cross-aarch64-phoc-lane.ini \
    -Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled --default-library=static
  ninja -C $T/b-$v -j8 src/phoc
done
# 读数
cd $T && ./tools/needed-check.sh b-v2/src/phoc bundle-v2
python3 tools/symbol-audit.py v1 v12 v2
python3 tools/obj-attribution.py v1 v12 v2
./tools/dynsym-diff.sh
```
脚本（全部在 `out/phoc-p2-trixie-r72/tools/`，可重复跑，无硬编码日期）：
`trixie-pkg-config.sh`、`hybrid-pkg-config.sh`、`cross-trixie.ini`、`cross-hybrid.ini`、
`symbol-audit.py`、`obj-attribution.py`、`table.py`、`needed-check.sh`、`dynsym-diff.sh`。

## 7. 边界 / 风险 / 未做

- **未上机**（本轮硬约束）：qemu 只能证「能起、能报版本」，不能证 popup 定位/渲染/协议时序；TESTPLAN 的
  T0/T2–T6/T8 仍需设备窗。
- **上机形态不能退回单文件**：§3.1 已证纯 trixie 编不出，§5 反例已证「链到 1.26 却装 `/usr/bin`」必炸。
  上机前 `patchelf --remove-rpath` + bundle + wrapper 三步一件不能少（PITFALLS #782 更正段）。
- 本轮构建**未取构建槽位**（小 C 构建、`-j8`、总时长 <2 min），符合项目规范里「小小的 phoc 构建可不拿」。
- 补丁 0001 的 `Assisted-by` 已在位；`-Wredundant-decls` 双声明、0003 的 `Fixes:` sha 等**文字级**遗留
  （`archive/20261219-reports-old/phoc-input-popup-mr-prep-20261202.md` §4）本轮未动 —— 投递前整理，不影响上机判据。
- 三变体产物未 strip（8.7 MB）；上线前 strip 与否按在役件形态，本轮未改。
