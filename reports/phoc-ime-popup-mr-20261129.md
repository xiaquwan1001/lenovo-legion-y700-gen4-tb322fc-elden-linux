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

## 复现命令

```sh
git -C build/phoc-mr-20261128 worktree add /tmp/phoc-pristine 4931414
cd /tmp/phoc-pristine && git am ../../patches-userland/phoc-ime-popup-20261129/*.patch
meson setup _b --cross-file ../../build/sync-phoc-20261129/_cross-aarch64-phoc-lane.ini \
  -Dtests=false -Dgtk_doc=false -Dman=false -Dembed-wlroots=enabled --default-library=static
ninja -C _b src/phoc   # rc=0
file _b/src/phoc && readelf -d _b/src/phoc | grep NEEDED
```
