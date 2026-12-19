# phosh 系 0.59 对齐可行性（lane K，实测，2026-11-29）

**一句话结论：可行——phoc 0.59（静态嵌入 wlroots 0.20.2）、stevia 0.59、gmobile 0.7.5 三件全部交叉编出可上机的 aarch64 件（GLIBC ≤ 2.38 ≤ 2.41，NEEDED 缺失 0）；phosh 0.59 本体卡在 GNOME 49 运行时栈（gsettings-desktop-schemas / gnome-settings-daemon / gnome-shell-common ≥ 49），建议走 B 案（分层对齐），A 案待 sid deb 试装验证后再议。**

任务简报两处事实修正（以本报告实测为准）：
1. **stevia 0.59 不依赖 gtk4/libadwaita/librime**——它是 **GTK3 + libhandy**（`meson.build:116/126`，`debian/control` Build-Depends 同）；中文输入走 uim（可选），不是 librime。
2. **stevia 的 speech 支持不需要编期开关也不需要 vosk 库**——`pos-speech-input.c` 无条件编入，vosk 指 **vosk-server 的 WebSocket**（libsoup，`src/pos-speech-input.c:17,27,79`）。

产物位置：`build/sync-{phoc,stevia,gmobile}-20261129/_b-cross/`；每树附 `_lane-k-result.txt`（worker 全过程记录，含逐条 NEEDED 对照）。

---

## 0. sysroot 溯源（应父代理要求，单列）

- 本轮前期曾向共享 `out/sysroot-trixie-arm64` 写入以下内容（**命令**：先 `apt-get -o Dir=<sysroot>/.apt … download`（suite=sid 与 trixie 各一）取 deb，再 `dpkg-deb -x` 解包；另跑过一次 `bash scripts/sysroot-add.sh --add libfeedback-dev libdconf-dev libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev libsoup-3.0-dev`（trixie，闭包 248 包，中途因 `/lib` 符号链接 tar 报错死在解包步，后手动补解））：
  - sid 层：libdrm2/-common/-dev **2.4.134-3**；libxkbcommon0/-dev **1.13.1-1**；libwayland-{client0,server0,cursor0,egl1,dev} **1.26.0-1**；libsoup-3.0-{0,common,dev} **3.8.1-1**；libdconf1/-dev **51.0-2**；libfeedback-0.0-0/-dev **0.8.11-1**
  - trixie 层（sysroot-add 闭包）：libfeedback-dev/libdconf-dev/libgstreamer1.0-dev/libgstreamer-plugins-base1.0-dev/libsoup-3.0-dev 及其依赖（gstreamer 1.26.2、dconf 0.40.0 等）
  - 未改 `rootfs/sysroot-trixie.lock`（父代理后来更正：wayland/xkbcommon 漂移系 11-28 历史遗留叠加，**不需要本 lane 恢复**）。
- **收口后**：本 lane 全部构建/校验改用**独立 sysroot `out/sysroot-sid-arm64`**（1.6G；基座 = trixie 662 deb 全量解包 + 上述 sid 层 + trixie gstreamer 1.26.2；溯源文件 `out/sysroot-sid-arm64/SYSROOT-PROVENANCE.md`）。后续任何轮次请勿再往共享 trixie sysroot 写本 lane 的 sid 层。
- **各产物的 sysroot 归属**：三件产物均编于/校验于「trixie 基座 + sid 库层」的混合 sysroot（phoc 另嵌 lane 内自编 pixman 0.46.2 / Xwayland 24.1.9）。GLIBC/NEEDED 判据按此口径解读，见 §1–3。

---

## 1. phoc 0.59（embed-wlroots=enabled, --default-library=static）— PASS

- 方法 = Debian 打法（`debian/rules:1-10` 的 pkg.phoc.embedwlroots profile）；交叉文件 `rootfs/cross-aarch64-phoc.ini`；wlroots 0.20.2 预置 `subprojects/wlroots-0.20.x`（gitlab.freedesktop.org tag 0.20.2），phoc 自带 5 个 wlroots 补丁（text-input-v2 ×4 + layer-shell revert）**全部 apply 成功**；gmobile 以 subprojects/gmobile（v0.7.5）满足 phoc 的 `>=0.6.0` fallback。
- 实测数字（本人复测）：
  - `file` → `ELF 64-bit LSB pie executable, ARM aarch64`；**体积 2,176,032 B**（未 strip）
  - **max GLIBC = GLIBC_2.38**（≤ 2.41 ✓）
  - **NEEDED 37 项，对 sysroot 缺失 0**；无 `libwlroots*.so`（静态嵌入 ✓）
  - 关键 NEEDED：libinput.so.10, libdrm.so.2, libwayland-server/client.so.0, libxkbcommon.so.0, libpixman-1.so.0, libseat.so.1, libdisplay-info.so.2, libliftoff.so.0, liblcms2.so.2, libvulkan.so.1, libgbm.so.1, libEGL/GLESv2, libudev, libjson-glib, libgnome-desktop-3.so.20, xcb 系, libc
- 编期阻塞点（全部就地解决，细节在 `build/sync-phoc-20261129/_lane-k-result.txt`）：
  1. **wayland-protocols**：sysroot 1.44 < wlroots 0.20.2 要求 ≥1.47 → lane 内供 1.50 并重新生成 55 个 `*_enum.h`
  2. **pixman**：sysroot 0.44 < 要求 ≥0.46 → 就地交叉编 pixman 0.46.2
  3. **Xwayland**：sysroot 无 `Xwayland.pc` → 就地交叉编 Xwayland 24.1.9（含 libfontenc/libxfont2/libxkbfile/libxcvt 小链）
  4. **libdrm 2.4.134 / xkbcommon 1.13.1 / wayland 1.26.0**（wlroots 要求 ≥2.4.129 / ≥1.8.0 / ≥1.24.0，trixie 均 <）→ 由 sid 层满足（见 §0）
- 上机部署注意（判定 = 静态比对，非运行验证）：
  - 设备侧需 **libdrm2/libxkbcommon0/libwayland-\* ≥ sid 版或随包携带**（wlroots 0.20 按新 API 编译；这些库无符号版本化，soname 未变，但新符号在 trixie 旧运行库上缺失会段错误——未实测，列为必须冒烟项）
  - 设备侧 pixman ≥ 0.46（trixie 0.44.0）或随包 0.46.2；Xwayland 二进制 + 依赖随包（若用 xwayland）
  - libseat/libdisplay-info2/libliftoff0/liblcms2/vulkan trixie 均有

## 2. stevia 0.59 — PASS

- 方法：`meson setup _b-cross --cross-file cross-aarch64-phoc.ini -Dtests=false -Dgtk_doc=false -Dman=false`（completer 可选项 disabled；hunspell 由 trixie libhunspell-1.7 提供）。
- 实测数字（本人复测）：
  - 主件 `_b-cross/src/phosh-osk-stevia`：`ELF 64-bit LSB pie executable, ARM aarch64`；**体积 1,086,648 B**；**max GLIBC = GLIBC_2.34**（≤2.41 ✓）；**NEEDED 22 项缺失 0**（libdconf.so.1, libgtk-3, libhandy-1, libfeedback-0.0, libsoup-3.0, libgstreamer-1.0, libgstapp-1.0, libhunspell-1.7, libgnome-desktop-3, libsystemd, wayland-client…）
  - 附带 `tools/pos-speech-test`（748,872 B）同判据过
- speech 核查（判据原文见 `_lane-k-result.txt`）：
  - **`pos-speech-input.c` 无条件编入**（`src/meson.build:88-89`，无 speech option，`meson.options` 无相关项）
  - vosk = **vosk-server WebSocket**（`pos-speech-input.c:27` 注释、`:79 soup_websocket_connection_send_text`）；两条结论：① **不开/不用 speech 也能编**（无需任何开关，编进去了也只是不连服务器）；② **启用 speech 运行时只需** 一个 vosk-server 的 WebSocket 端点（用户侧配置），**不需要本地 vosk 库**、不需要重编。

## 3. gmobile 0.7.5 — PASS（一条上游未合项）

- 实测数字（本人复测）：
  - `_b-cross/src/libgmobile.so.0`：`ELF 64-bit LSB shared object, ARM aarch64`；**体积 85,392 B**；**max GLIBC = GLIBC_2.38**；**NEEDED 7 项缺失 0**
  - **soversion 仍为 '0'**（`src/meson.build:50`；盘上只产 `libgmobile.so` / `libgmobile.so.0`）→ 对 trixie 设备侧 libgmobile0（0.3.1）**ABI 同 soname、只增不改，可原位替换/共存**
  - **`display-panels` 无 `lenovo,elden`，无任何 `lenovo,*.json`** → 上游核对：GitLab API（project 22559）`MR !131 "display-panels: Add Lenovo Legion Y700 Gen4"` **state=opened, merged_at=None** → **MR !131 尚未合入**，0.7.5 不含；上 0.7.5 后仍需 lane 内补 panel json（或 rebase 我方 MR）
- 编期坑（已解决）：meson `gnome.compile_resources` 经 gio-2.0.pc 取到 sysroot 的 aarch64 `glib-compile-resources` → 交叉文件 `[binaries]` override 为宿主原生（`build/sync-gmobile-20261129/_cross-aarch64-sid.ini`）。

## 4. phosh 0.59 在 trixie 基础上的依赖闭包

依据：`build/sync-phosh-20261129/debian/control`（runtime Depends/Recommends/Breaks）+ apt-cache（trixie / sid / trixie-backports 三面实测，2026-11-29）。

| 包 | phosh 0.59 要求 | trixie 现值 | sid 值 | trixie-backports | 缺口性质 |
|---|---|---|---|---|---|
| gsettings-desktop-schemas | **Depends ≥ 49** | 48.0-1 | 51.0-2 | **无** | 硬缺口（arch:all，可单抓 sid） |
| gnome-settings-daemon | Recommends ≥49 + **Breaks << 49** | 48.1-1 | 51.0-2 | **无** | 硬缺口（装 0.59 必须升它，arm64 deb） |
| gnome-shell-common | **Depends ≥ 49** | 48.7-0+deb13u2 | 51.0-4 | **无** | 硬缺口（arch:all） |
| gnome-session-bin/common | Recommends ≥ 49 | 48.0-1+deb13u1 | 51.0-2 | 无 | 软缺口（不解锁功能就不升） |
| phoc | **Depends ≥ 0.52.0** | 0.46.0（设备） | — | — | 本 lane 已编 0.59 ✓ |
| gmobile | meson ≥ 0.1.0 | 0.3.1 | 0.7.5-1 | 无 | 已编 0.7.5 ✓（运行库 ABI 兼） |
| xdg-desktop-portal-phosh | Breaks << 0.44~ | 0.46.0-2 | 0.59.0-1 | 无 | trixie 已满足 |
| gnome-control-center | Breaks << 42 | 1:48.4 | 1:51.1 | — | trixie 已满足 |
| feedbackd | Recommends ≥ 0.5.0 | 0.8.2-1 | 0.8.11-1 | — | trixie 已满足 |
| 自编 phosh 0.59 的 Build-Depends | gtk3/libhandy/gcr-3/evince/nm/mm/pulse/pipewire/upower/secret/callaudio/appstream/polkit… | 全部有（libmm ≥1.24 恰好=1.24.0；libadwaita/gtk4 仅 docs/plugins 面） | — | — | **triXie 可自编**（本轮未编 phosh 本体，超 lane 预算） |

**升 phosh 0.59 的最小代价估算**：
- 自编 **1 件**：phosh 0.59 本体（Build-Depends trixie 全满足；工作量 ≈ 本轮 phoc/stevia 同级）。
- sid 单抓 **~3-4 个 deb**（不拉整链）：`gsettings-desktop-schemas_51.0-2_all`、`gnome-shell-common_51.0-4_all`、`gnome-settings-daemon_51.0-2_arm64` + `-common`。arch:all 两个零风险；**g-s-d arm64 deb 是唯一未验证链**（其 Depends 可能拉 gnome-desktop-4 等较新库——需真机/`apt install -s` 试装，本轮未做，属 lane H「吃 sid 包不可行」结论的细分例外：**不需要吃整个 sid，只需试装这 3-4 个**）。backports 面实测为空，无替代。

## 5. 两案对比与推荐

| 维度 | A 全对齐（phosh+phoc+stevia 0.59 / gmobile 0.7.5） | B 分层对齐（phoc 0.59 + stevia 0.59 + gmobile 0.7.5，phosh 留 0.46） |
|---|---|---|
| 前置 | 自编 phosh 0.59 + sid 单抓 gsettings-desktop-schemas/gnome-shell-common/g-s-d（§4）；phoc/stevia/gmobile 三件（已编出） | 三件（**全部已编出**，本轮交付） |
| 接口/协议兼容 | 官方组合，无 | phosh 0.46 `Depends: phoc (>= 0.45.0)`（lane H 实查）→ 0.59 ✓；phoc NEWS 里唯一 dropped protocol = org_kde_kwin_idle（0.34 就掉了，0.46 不用）；phoc 0.58/0.59 新增（layer-shell-effects v4、phosh-private thumbnail、ti-v3 v2 兜底、foreign-toplevel-identifier）都是**增量**，0.46 不消费无害；且 ti-v2 补丁按 Debian 口径保留，老 phosh 的 text-input-v2 面不受损 |
| 风险 | g-s-d 51 依赖链未验证；GNOME 49 栈与 trixie 会话组件混跑的未知数；phosh 0.59 gsettings schema 迁移 `mobi.phosh.*`（NEWS）需迁移用户配置 | 低：三件皆可独立回滚（phoc 换回 0.46 件、stevia 换回 osk-stub、gmobile soversion=0 可原位退回）；**唯一须冒烟**=phoc 新 wlroots 对旧 phosh 的 phosh-private/层壳路径（协议向后兼容，理论安全，未上机） |
| 工作量 | 1 自编 + 3-4 deb 试装 + schema 迁移验证 + 全链冒烟（估 1-2 轮） | 部署 3 件 + 冒烟（估半轮） |
| 回滚 | 需回退 GNOME 栈（麻烦） | 单件替换即回滚 |

**推荐：先 B 后 A。** B 案三件已在本轮全部编出且判据全绿，收益（新协议/崩溃修复/Xu Qianhui 上游贡献已在 0.59 里、stevia speech/gmobile 新机表）立取；A 案等 g-s-d 51 试装验证（一条 `apt-get install -s` + 真机冒烟）与 schema 迁移确认后单独立项。

## 6. 未闭环 / 诚实边界

- 三件产物**未上机**（lane 硬边界）：GLIBC/NEEDED 为静态判定；wlroots 新 API 对 trixie 运行库（libxkbcommon0/libwayland-*/pixman）的符号缺失风险须上机冒烟或随包携带 sid 运行库。
- phosh 0.59 本体未编（超本轮预算）；g-s-d 51 deb 的依赖闭包未试装。
- MR !131 未合（state=opened）：0.7.5 上机仍需 lane 内 `lenovo,elden.json`（或催并上游）。
- Xwayland 24.1.9 自编件仅构建级验证（NEEDED 自查未做全），仅 xwayland=enabled 面需要。
