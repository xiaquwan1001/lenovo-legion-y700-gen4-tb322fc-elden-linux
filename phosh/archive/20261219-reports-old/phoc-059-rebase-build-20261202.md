# T88-P4 · phoc 0.59.0 补丁 rebase + sid sysroot 交叉编（lane F，2026-12-02）

> 边界遵守：未 ssh 设备、未跑 adb、未 commit 到共享树（worktree 内本地 commit）、未改 SSOT；
> 只写了 `out/sysroot-sid-arm64`（本 lane 为其唯一写者）与 `out/phoc-059-rebase-20261202/`、本报告。

## 0. 三行数字

- **补丁 rebase：7 枚全成功，0 失败**（1 处 hunk 手工裁决，见 §2）；TSV 五行（honor-any-mode / ime-popup×3 / edge-swipe / syncobj / 拖拽补偿）全部落地。
- **产件**：`phoc` sha256 前 8 位 **`80ae101c`**（839,520 B）+ `libwlroots-0.20.so` **`49eaa821`**（1,737,056 B，内嵌 wlroots 0.20.2+补丁）。
- **max GLIBC = 2.38**（phoc 与 libwlroots 均 2.38；设备 forky glibc 2.43，余量 5 个 minor）。

## 1. sysroot 补齐（`out/sysroot-sid-arm64`，唯一写者）

- 前置记录：加包前 lock 快照 = `out/sysroot-sid-arm64/sysroot-sid.lock.pre-phoc059-20261202`（402 条）；`--check` 基线全绿（glib 2.90.1 / wlroots-0.18 0.18.2 / xkbcommon 1.7.0 / gmobile 0.3.1…）。
- `SYSROOT=$PWD/out/sysroot-sid-arm64 SUITE=sid LOCK=<sysroot>/sysroot-sid.lock bash scripts/sysroot-add.sh --add …`，三批：
  1. `libwlroots-0.20-dev libgtk4-layer-shell-dev libgmobile-dev libxkbcommon-dev`（闭包 355 包，全部下载解包；唯一失败 = `xkb-data` tar 报 `./usr/share/X11/xkb：文件已存在`——纯运行时数据、链接不需要，**放弃该件**，xkbcommon-dev 头文件/库已就位）
  2. `hwdata`（wlroots 子项目 **DRM 后端硬依赖 hwdata.pc**，缺它 wlroots 子项目静默去掉 drm backend ⇒ phoc 链接 `wlr_output_is_drm` undefined——这是本轮唯一的隐蔽坑，meson-log.txt:2330 "Required for the DRM backend."）
  3. 手工补 `xwayland_24.1.15-1_arm64.deb`（sid 主仓 pool 直下；wlroots 子项目 xwayland=auto 需要 `xwayland.pc`）——deb 已复制进 `debs/`，与 hwdata 一起进了 `--lock-only` 重写的 lock。
- 新增 .pc 的 `prefix=/usr` 全部按既有口径重写为 sysroot 绝对路径（117 个文件）；新 lock = 697 条，`--check` 复跑：lock↔debs 一致、关键 .pc 全 [ok]（wlroots-0.20 0.20.2 / gtk4-layer-shell-0 1.3.0 / gmobile 0.7.5 / xkbcommon 1.13.1）。
- 构建期发现 sysroot `usr/bin` 内的 arm64 binutils 会经 PATH 遮蔽宿主 x86 工具（qemu-aarch64 报 `Could not open '/lib/ld-linux-aarch64.so.1'`）⇒ PATH 必须**追加**而非前缀 sysroot/bin；sysroot 的 arm64 `wayland-scanner` 已换成转发宿主 /usr/bin/wayland-scanner 的 sh 包装（原 ELF 保留为 `wayland-scanner.arm64`）。

## 2. 补丁 rebase（worktree，不改 build/phoc-baseline-20261129 本体）

- worktree：`git -C build/phoc-baseline-20261129 worktree add … -b phoc-059-rebase v0.59.0` → 实际落 `/home/xuqianhui/elden-cache/wt/phoc-059-rebase-20261202`（build/ 是 elden-cache 的符号链接）。
- `git am -3` 成功 5 枚：ime-popup 0001/0002/0003、edge-swipe 0001、拖拽补偿 0002（=!828 回移）。
- 2 枚无邮件头、`git am` 拒收 → `git apply -3`：
  - honor-any-mode：干净应用，commit `694a557`。
  - syncobj：4 hunk 中第 3 枚拒绝（`src/desktop.c` 私有结构体成员上下文行漂移）——**手工裁决**：在 `screencopy_manager_v1` 与 `gamma_control_set_gamma` 之间插入 `struct wlr_linux_drm_syncobj_manager_v1 *linux_drm_syncobj_manager_v1;`（与补丁语义一致，成员归属「Protocols from wlroots」组），commit `0edc953`，裁决已写进 commit message。
- ime-popup 三枚依赖 wlroots 的 text-input-v2 补丁面（`wlr_text_input_manager_v3_create(display, version)`、`show/hide_input_panel` 信号）⇒ **必须 `-Dembed-wlroots=enabled`**（wrap 自带 0.20.2 + text-input-v2 四枚 + layer-shell revert）。对 Debian 系统 libwlroots-0.20 编不过（先试了 disabled，报 too-many-arguments / no-member，原文见 §5）。

## 3. 构建

- 槽位：`build-slot take y700-elden:cos-phoc --jobs 8`（id 225915-51171-y700-elden_cos-phoc；`pi-load --brief` 现查 busy=37%、建议 -j14，取 8 留余量）→ 收工 `build-slot drop`。
- meson 1.10.1，cross 文件 = `rootfs/cross-aarch64-phoc.ini` sed 成 sid sysroot（两处 pkg_config_libdir 都要 `s|…|…|g`，首跑只换了第一处被 meson 拒）。
- 配置：`-Dembed-wlroots=enabled -Dxwayland=enabled -Dtests=false -Dgtk_doc=false -Ddtrace=disabled`；摘要：wlroots 0.20.2 as subproject YES、Xwayland YES、sysprof/dtrace NO。
- 编译零 error（警告若干：`vsscanf` 重声明、`phoc_input_popup_create` redundant-decls——均为补丁固有，非本轮引入）。
- 产物后处理：`patchelf --set-rpath '$ORIGIN:/usr/local/lib/elden/phoc-059' phoc`。原因：内嵌 wlroots 的 SONAME = `libwlroots-0.20.so`，与 Debian `libwlroots-0.20` 包**同名**；设备装了 Debian 件（phoc 0.59.0-1 的依赖），若 RUNPATH 命中 /usr/lib 会加载无 text-input-v2 的原件 ⇒ lib 必须放 `/usr/local/lib/elden/phoc-059/` 并让 RUNPATH 先命中。

## 4. 验证（原始输出）

- `objdump -p phoc`：NEEDED 18 项（libc 2.43 面均设备已有；libwlroots-0.20.so 由 RUNPATH 解析）。
- `objdump -T phoc | grep -o GLIBC_… | sort -Vu | tail -1` = **GLIBC_2.38**；libwlroots 同 2.38 ≤ 设备 2.43 ✅。
- 补丁标记（`grep -qa`，与 phoc-install.sh --check 同口径）：`phoc-gesture-edge-swipe` / `linux_drm_syncobj` / `input_popup` / `edge_swipe` **全部 present**。
- SHA256（全文见产物 SHA256SUMS）：phoc `80ae101c2a59677b…`、libwlroots `49eaa821b0c4fe24…`。

## 5. 卡点与诚实记录

- **xkb-data 解包失败**（tar 文件冲突）——未解决但确认非必需；若后续要 sysroot 跑 arm64 程序需手工处理。
- 两次试错如实记录：① `-Dembed-wlroots=disabled` 对 Debian wlroots 编不过（`wlr_text_input_manager_v3_create` too many arguments、`show_input_panel` no member——ime-popup 补丁依赖 wrap 补丁面，属预期内取舍）；② hwdata 缺失导致 wlroots 无 DRM 后端，一次链接失败后补包重configure 解决。
- meson 1.10 已移除 `build.rpath` 内建选项 ⇒ 改用宿主 patchelf 后设 RUNPATH（方案等价，已验证 objdump 读回）。

## 6. 产物清单（`out/phoc-059-rebase-20261202/`）

- `phoc`、`libwlroots-0.20.so`、`SHA256SUMS`、`meta.txt`（meson 摘要/补丁列表/NEEDED/GLIBC/大小）、`phoc-059-rebase-install-draft.sh`（dpkg-divert + apt-mark hold 两层防护的安装/回滚草案，**未上机执行**）。

## 7. 残余风险

- 安装草案未上机验证：RUNPATH/`$ORIGIN` 解析、divert --rename 在 forky 上的行为需上机时用 `--check` 核一遍再实装。
- ime-popup 三枚只在「wrap 补丁过的内嵌 wlroots」上编过/链过；**运行面行为**（IME 弹窗/边缘手势/非 preferred 刷新率）需上机行为验证，本轮只有符号/标记级证据。
- `phoc` 与 Debian `phoc 0.59.0-1` 同占 `/usr/bin/phoc`：divert + hold 是硬要求（PITFALLS #654），草案已含；若设备 apt 升级 phoc 而 hold 被人工解除，会回到上游件。
- xkb-data 在 sysroot 未解包（不影响链接；若以后要 sysroot 内跑 arm64 程序需补）。
- wlroots 内嵌版与 Debian libwlroots-0.20 同 SONAME 共存：本方案靠 `/usr/local` + RUNPATH 先命中，任何把本机 lib 拷进 `/usr/lib/aarch64-linux-gnu` 的操作都会污染 Debian 件，草案已明令禁止。

## 8. 复现命令（关键步）

```sh
# sysroot（唯一写者 = 本 lane）
SYSROOT=$PWD/out/sysroot-sid-arm64 SUITE=sid LOCK=$PWD/out/sysroot-sid-arm64/sysroot-sid.lock \
  bash scripts/sysroot-add.sh --add libwlroots-0.20-dev libgtk4-layer-shell-dev libgmobile-dev libxkbcommon-dev
# （随后补 hwdata；手工 dpkg-deb -x xwayland_24.1.15-1 并复制 deb 进 debs/；--lock-only 重写 lock）

# worktree + 补丁
git -C build/phoc-baseline-20261129 worktree add $PWD/wt/phoc-059-rebase-20261202 -b phoc-059-rebase v0.59.0
# 5 枚 git am -3 + 2 枚 git apply -3（顺序见 meta.txt）

# 编译（PATH 追加 sysroot/bin；不设 PKG_CONFIG_SYSROOT_DIR，.pc 已绝对前缀）
ELDEN_AARCH64_SYSROOT=$PWD/out/sysroot-sid-arm64 PKG_CONFIG_ALLOW_CROSS=1 PATH=$PATH:$PWD/out/sysroot-sid-arm64/usr/bin \
  meson setup /tmp/phoc059-build <worktree> --cross-file <sed 后的 sid cross> \
  --buildtype=release -Dembed-wlroots=enabled -Dxwayland=enabled -Dtests=false -Dgtk_doc=false -Ddtrace=disabled
ninja -C /tmp/phoc059-build src/phoc
patchelf --set-rpath '$ORIGIN:/usr/local/lib/elden/phoc-059' <产物>/phoc
```