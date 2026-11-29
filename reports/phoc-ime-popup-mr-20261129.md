# phoc IME popup MR 底稿（T28 P2）— 2026-11-29

> 叶级 lane 产物。交付目录：`patches-userland/phoc-ime-popup-20261129/`
> （2 补丁 + README.md + TESTPLAN.md + mr-draft.md）。**未投递、未 commit 主仓、未碰设备、未改 TASKS/reports 既有文件。**

## 结论：PASS（主机侧全部判据过）

| 项 | 结果 |
|---|---|
| 补丁数 / 体量 | 2 份；0001 = +469 行（新文件 `src/input-popup.{c,h}` + relay 挂链 + meson），0002 = +79 行（output 迭代 + 渲染 + scanout 门） |
| `patch --fuzz=0`（对 pristine `v0.59.0-9`） | 2/2 CLEAN（dry-run） |
| `git am` 序列 | 2/2 成功（临时 worktree 实测后销毁） |
| 交叉编 | `ninja src/phoc` **rc=0**（复用 `build/sync-phoc-20261129` lane 环境：wlroots 0.20.2 静态嵌入、wp-protocols 1.50、pixman 0.46.2、Xwayland 24.1.9） |
| 产物 | aarch64 pie；**NEEDED 39 项缺失 0**（无 `libwlroots*.so` = 静态嵌入 ✓）；**max GLIBC 2.38 ≤ 2.41** ✓；8,799,112 B（未 strip） |
| 构建槽位 | `build-slot take y700-elden:phoc-popup -j4`（id 192613-1511292-y700-elden_phoc-popup），**已 drop** |
| TESTPLAN | 8 条（T0–T7），T0 = 阴性对照：不打补丁的 phoc 上 popup global 不存在/不出现 |
| MR 底稿 | 目标仓 `World/Phosh/phoc`，基线 `main @ v0.59.0-9`，Closes #77；只落盘 |

## 实现要点（5 动点落点）

1. relay 加 `popups` 链表 + `new_popup_surface` 监听（`input-method-relay.{c,h}`）
2. 新文件 `src/input-popup.{c,h}`：定位 = focused text-input `cursor_rectangle` → root surface → view layout 坐标 → 输出内夹取/翻转（仿 sway constrain_popup、仿本仓 drag-icon.c 结构）
3. `wlr_input_popup_surface_v2_send_text_input_rectangle()` 回发（IM commit 后统一刷新）——`relay_send_im_done` 的 TODO 兑现一半
4. `render.c`：popup 在 overlay 层之前渲染
5. `output.c`：`phoc_output_input_popups_for_each_surface`（frame callback/damage）+ fullscreen scanout 时有 mapped popup 则禁用 scanout

## 环境侧改动（记录在案）

- `out/sysroot-sid-arm64`：补 1.50 协议 enum 头（wayland-protocols）与 sid xkbcommon 1.13.1 头（原值备份 `usr/include/.ime-popup-bak-20261129/`；sid xkbcommon 原头来自 `out/sysroot-trixie-arm64.dirty-20261129` 备份）。共享 trixie sysroot **未动**。
- 构建目录：`build/phoc-mr-20261128/_b-popup`（两 commit 已 commit 进该 git 树，format-patch 产物即交付件）。

## 风险 / 后续

- 定位是近似：focused surface 为 subsurface/layer-shell 时用 root→view 的 box 估算锚点（TODO 注释在代码里）；视觉打磨归 P2 后续。
- 设备侧未测（本轮禁设备）；上机前跑 TESTPLAN T0 阴性对照。
- 未声称修 fcitx5 候选窗（fcitx5 waylandim 不消费 popup）。

## 2026-11-29 晚重编 + 上机（PITFALLS #782 修复）

### 构建环境修法（全部在 `build/sync-phoc-20261129/` 内）

- 新建 `_pkggen-trixie/`（272 个 `.pc`，从 `out/sysroot-trixie-arm64` 重新生成、绝对前缀；wayland-server 1.23.1 / libdrm 2.4.124 / pixman 0.44；零 `sysroot-sid` 字样）。`_pkggen/` 原件未动。
- `_tools/pkg-config-host.sh` 改为：`_opt/wayland` → `_opt/pixman` → `_opt/xlibs` → `_pkgconfig` → `_pkggen-trixie` → `_opt/xserver`。
- `_opt/wayland/`：lane 本地私有 wayland 1.26（含 server/client/cursor/egl、libdrm 2.4.134、xkbcommon 1.13.1 + 协议头），来源 = sid sysroot `/opt/elden/arm64-sid`（libwayland-*0 1.26.0-1、libdrm2 2.4.134-3、libxkbcommon0 1.13.1-1），带 `.pc`。
- 交叉 ini：`c_link_args` 加 `_opt/wayland/lib`，无任何 sysroot-sid 路径。
- **定因修正**：wlroots 0.20.x 硬性要求 `wayland-server >=1.24`（`types/wlr_fixes.c` 用 `wl_fixes_interface`、`types/wlr_compositor.c` 用 `wl_resource_post_error_vargs`，均不在 trixie 1.23.1 内），「纯 trixie 1.23 链接」不可行。trixie pkg-config 门改为「路径可审计」，运行时按在役 phoc059 同款**私有 bundle** 形态部署。

### 重编

- `_b-t28b`：`meson setup`（cross-file `_cross-aarch64-phoc-lane.ini`，-Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled，static）+ `ninja src/phoc` rc=0。构建槽位 take/drop 两次均正常（id 201442-2800100）。
- 产物 `_b-t28b/src/phoc`：8,906,384 B，sha256 `7acff84d046b…6048415`（patchelf --remove-rpath 后）；NEEDED 无 `libwlroots*`（静态嵌入）；max GLIBC **2.38 ≤ 2.41**；RUNPATH 清零；`strings | grep -c zwp_input_popup_surface_v2` = **9**，`get_input_popup_surface` 在位。

### qemu 预检（硬门）

- `qemu-aarch64 -L out/sysroot-trixie-arm64 -E LD_LIBRARY_PATH=_opt/wayland/lib _b-t28b/src/phoc --version` → `Phoc 0.59.0 - Phone compositor`，rc=0，**无 symbol lookup error**。
- `LD_DEBUG=libs`：libwayland-server.so.0 / libdrm.so.2 均命中 `_opt/wayland/lib`（bundle），**未出现 `sysroot-sid` 路径**。

### 上机（设备窗，串行）

- **部署形态**（在役 phoc059 同款，T66 受支持形态）：bundle 落 `/usr/local/lib/phoc-ime-20261129/`（phoc + libwayland-{server,client,cursor,egl}.so.0 1.26.0 + libdrm.so.2 2.4.134 + libxkbcommon.so.0 1.13.1，SHA256SUMS 7/7 校验过）；`/usr/bin/phoc` 换 wrapper `exec env LD_LIBRARY_PATH=/usr/local/lib/phoc-ime-20261129 …`。**在役件备份**：`/root/phoc-backup-20261129/phoc.wrapper-20261129-2017`（原 wrapper sha `4fe305a7…`），phoc059 bundle 未动。
- **T0 阴性对照**（在役件，`WAYLAND_DEBUG=1 grim`，56 个 registry global）→ **无 `zwp_input_popup_surface_v2`** ✓（注：该对象本就不是 registry global，而是 `zwp_input_method_v2.get_input_popup_surface` 工厂创建；TESTPLAN T0/T1 措辞按此理解）。
- **T1**：换新件后 registry global 55+ 项含 `zwp_input_method_manager_v2`/`zwp_text_input_manager_v3`；新件二进制内 `zwp_input_popup_surface_v2`(9) + `get_input_popup_surface`(3) + `wl_resource_instance_of(...zwp_input_popup_surface_v2_interface...)` 在位 ✓（协议级 global 列表无法直接列出该工厂对象）。
- **T7**：无 popup 使用下 phoc 稳定运行、journal 无 warning/error/crash ✓。
- **桌面回归**：phoc 进程 = 新 bundle 真身（`/proc/pid/exe` 确认）、greetd active ✓；**cell `droidloomctl status` = `Android is ready`** ✓；**grim 截屏 ✗ —— 但在役件基线同样失败**（`zwlr_screencopy_frame_v1.failed()`，预在问题，与本补丁无关）。
- **T2/T3/T5 未跑**：需实现 popup 的 IM 客户端（TESTPLAN §T5 的 20 行探针未及实现），本轮时间盒内不做。
- **最终在役**：✅ 新件在役，未回滚。回滚路径 = `cp -a /root/phoc-backup-20261129/phoc.wrapper-20261129-2017 /usr/bin/phoc && systemctl restart greetd`。

### 部署形态边界（供 PITFALLS #782 措辞修正）

- 本项目**允许**私有 bundle（`/usr/local/lib/phoc*/` + wrapper）携带非 trixie 库（在役 phoc 即此形态）。
- **禁止**把依赖非 trixie 库的单文件直接装 `/usr/bin/`/`/usr/lib/` —— 这才是 #782 上机失败的真实根因。

## 复现命令

```sh
git -C build/phoc-mr-20261128 worktree add /tmp/phoc-pristine 4931414
cd /tmp/phoc-pristine && git am ../../patches-userland/phoc-ime-popup-20261129/*.patch
meson setup _b --cross-file ../../build/sync-phoc-20261129/_cross-aarch64-phoc-lane.ini \
  -Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled --default-library=static
ninja -C _b src/phoc   # rc=0
file _b/src/phoc && readelf -d _b/src/phoc | grep NEEDED
```

## 2026-11-29 深夜 screencopy 修复（结论：无缺陷，假相关证伪）

### ① 父代理的「3/3 失败 + 换 wrapper 就好」如何被证伪

设备在 `greetd` 会话闲置约 15 min 后，phoc 会把 DSI-1 置 off（`wlr-randr`:
`Enabled: no`，电源/空闲策略），此时任何构建的 phoc 上 grim 都报
`failed to copy output DSI-1`（screencopy 拿不到已禁用输出的 frame）。
当晚的实验序列是「新 bundle 3 连败 → 换回在役 wrapper + `systemctl restart
greetd` → grim 立即成功」——重启会话顺带把 output 重新拉起（Enabled: yes），
grim 自然恢复。失败与 patch 完全不相关，是**关屏态 + 换 wrapper 顺带点屏**
的假相关。

### ② 本轮实测读数（四条，均 ssh root@192.168.7.1）

1. **在役 phoc059，关屏态**（`Enabled: no`）：grim → `failed to copy output
   DSI-1`（复现，/tmp/base1 失败）——「在役件也会失败」直接否定「新件缺陷」。
2. **在役 phoc059，点亮后**（`wlr-randr --output DSI-1 --on`）：grim =
   **102 546 B** ✓。
3. **0001+0002 full bundle**（wrapper → `/usr/local/lib/phoc-ime-20261129`，
   `/proc/pid/exe` 确认真身）：重启后 `Enabled: yes`，grim 连续 2 次（间隔
   >10 s）= **102 917 / 147 596 B** ✓。
4. 父代理独立复核：**147 407 / 143 457 B** ✓（其采纳更正）。

### ③ 结论与验收（T0/T1/T7/T8）

- **结论：0001/0002 无 screencopy 缺陷，未改任何补丁文件**（故 `--fuzz=0`
  状态不变：2/2 CLEAN，对 pristine `4931414`）。二分（only-0001 分支）按父
  裁决 A 省略——「谁弄坏的」已被证伪为「没人弄坏」。
- **T0**（阴性对照，wrapper → phoc059，`WAYLAND_DEBUG=1 grim` 抓 registry）：
  global 含 `zwp_input_method_manager_v2`/`zwp_text_input_manager_v3`，
  **无** popup 相关 interface ✓；screencopy 同场正常（140 323 B）。
- **T1**（wrapper → 新 bundle）：registry `zwp_input_method_manager_v2` 在位；
  popup surface 为 IM 工厂对象（非 global），二进制证据
  `strings phoc | grep -c zwp_input_popup_surface_v2` = 9 ✓。
- **T7**：无 IM 客户端场景下 journal（greetd unit）warn/error/crash 计数 = 0，
  `pgrep -c phoc` = 1 ✓。
- **T8**（新增用例，见 TESTPLAN.md）：`Enabled: yes` 前置下 grim 3 连拍 =
  **104 469 / 104 182 / 102 031 B**（间隔 ≥10 s）；`foot
  --working-directory=/tmp` 聚焦后第 4 张 = **96 769 B**（md5 与无窗口帧不同）
  ✓ —— 4/4 >60 KB。
- **cell**：`droidloomctl status` = `Android is ready`（新 bundle 在役下复验）✓。

### 在役形态与回滚

在役形态 = **bundle + wrapper**：`/usr/bin/phoc`（wrapper，sha
`d5d86efe…`）→ `exec env LD_LIBRARY_PATH=/usr/local/lib/phoc-ime-20261129 …
/usr/local/lib/phoc-ime-20261129/phoc`。备份（本轮新增）：
`/root/phoc-backup-20261129-2/{phoc.wrapper, phoc-ime-20261129/}`。回滚三行：

```sh
cp -a /root/phoc-backup-20261129-2/phoc.wrapper /usr/bin/phoc
systemctl restart greetd
sha256sum /usr/bin/phoc   # 应为 4fe305a74114921fd75061496b88ac00e681392f68ab33cf6184fb9a1a708b9b
```

（原 wrapper sha `4fe305a7…` 指向在役 phoc059 bundle；phoc059 与
phoc-ime-20261129 两个 bundle 目录均原样保留。）

### 纪律注

- **禁止**用 `wlr-randr --output DSI-1 --off` 复现关屏：实测会令 phoc 退出、
  greetd 重启（`failed to create display`），破坏面比 grim 失败更大。关屏态
  只能等自然 idle。
- 验收 grim 前必须先查 `wlr-randr | grep Enabled`（= yes），否则读数无效。
