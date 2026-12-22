# phoc 旋转过渡动画 — 纯 wlroots render_pass 快照草案（r116，2026-12-16）

报告：`reports/t136-rot-anim-r116-20261216.md`
状态：**草案（draft），未构建/未部署/未上机/未 push**。

## 基座

- 在役基座 = phoc 0.59.0 + 本地补丁（t125/t132）+ r113 已部署的 freeze 档 0001–0003
  （`/tmp/r96-phoc-src` → `/tmp/t136-phoc-src`，HEAD `5f666ae5a2bda1f7dc872979d9a288696c0f2e61`）。
- 本补丁 **是增量**：`0001-output-rotation-animation-render-pass.patch`（仅改 `src/output.c`，+293 行），
  必须叠在 r113 freeze 档（`patches-userland/phoc-rotation-anim-20261215/0001..0003`）之上。
- `git apply --check` 实跑记录：`out/t136-rot-anim-r116-20261216/logs/git-apply-check.log`（rc=0）。
- 交叉语法门（aarch64-linux-gnu-gcc -fsyntax-only，含 -Wall/-Wshadow/-Wstrict-prototypes 等）：
  `out/t136-rot-anim-r116-20261216/logs/syntax-check.log`（rc=0；仅 1 条既有头文件 `-Wredundant-decls` 告警，与本补丁无关）。
- 补丁 sha256：`8a6d85a13f273c810fa94609c5a57e359a71f45e2bcefbea57117c8552187488`。

## 做什么

1. `phoc_output_begin_rotation()`（`src/output.c`，`output_manager_apply_config()` 提交 TRANSFORM 之前调用）：
   用 `phoc_output_snapshot_scene()` 把**当前画面**渲染进离屏 buffer 并包成 `struct wlr_texture *`（`rot_old_tex`）。
   全程只用 wlroots render pass API：
   - buffer 优先取 `wlr_output_get_primary_formats()` 的扫描格式（失败才退回 LINEAR），不再写死 LINEAR dma-buf；
   - `wlr_renderer_begin_buffer_pass()` + `phoc_renderer_render_output()` + `render_cutouts()` + `wlr_render_pass_submit()`；
   - `wlr_texture_from_buffer()` 拿纹理（wlroots 会对 buffer 加锁，纹理存活期间 dmabuf 不会被释放）。
   - damage 用 `wlr_output_transformed_resolution()` 的**逻辑分辨率**（照抄社区 0005 的修正；WIP 用 buffer 尺寸会裁掉一半）。
2. 提交新 transform 后，0001 的 `modeset_freeze` 冻结上一帧（不变），layout transaction 结束解冻。
3. `phoc_output_draw_rotation()`（`phoc_output_draw()` 最前面调用）：
   - phase 1：`modeset_freeze` 期间返回 TRUE（保持冻结帧）。
   - phase 2 开头：`phoc_output_snapshot_scene()` 抓**新布局**一次（`rot_new_tex`），开始 350 ms（`PHOC_ROTATION_ANIM_MS` 可调）缓动。
   - 每帧：`wlr_output_configure_primary_swapchain()` + `wlr_swapchain_acquire()` + `wlr_renderer_begin_buffer_pass()`；
     `wlr_render_pass_add_rect()` 清黑；`wlr_render_pass_add_texture()` 画新快照（底层、alpha=1、`WL_OUTPUT_TRANSFORM_NORMAL`）；
     再画旧快照（上层、alpha=1-ease、`dst_box` 从满屏缩到 0.94 的居中框）。
     扫描端在 transform 提交时已经切到新方向，所以旧冻结帧在物理屏上就是"随屏幕旋转后的旧画面"，再交叉淡出到新布局。
   - `p >= 1.0` 或超 `ROT_TIMEOUT_US`：清状态（销毁两张纹理）、whole damage、回正常 `phoc_output_draw()`。
   - `PHOC_ROTATION_ANIM=0` 关闭（退化为 0001 冻结档）。
4. `phoc_output_finalize()` 里 `phoc_output_rotation_reset()` 释放纹理；commit 失败时也清掉 pending 动画。

## 与 WIP 0004 的关键差别（为何不再走 GPU lockup 那条路）

| 项 | WIP 0004（已随 `phoc-r113-rotation` 上机，触发 hangcheck 后回滚） | 本草案 |
|---|---|---|
| 快照目标 buffer | `wlr_allocator_create_buffer(ARGB8888, LINEAR)` 新离屏 dma-buf | 优先输出 primary（扫描）格式；仅兜底 LINEAR |
| 快照取回 | 原生 GL：`glGenTextures` + `glTexImage2D(1904x3040)` + `glCopyTexSubImage2D`（render pass 内） | `wlr_texture_from_buffer()`，无 `glCopy*`、无原生纹理分配 |
| 快照 buffer 生命周期 | `wlr_render_pass_submit()`（只 `glFlush`）后立刻 `wlr_buffer_drop()` | `wlr_texture_from_buffer()` 自动 `wlr_buffer_lock`，动画结束 `wlr_texture_destroy()` 才释放 |
| 动画绘制 | 自写 GLES2 shader（`glUseProgram`/`glVertexAttribPointer`/`glDrawArrays` + 客户端顶点数组，绕开 wlroots 状态机） | `wlr_render_pass_add_texture()`，与普通画面同一套 shader/混合状态 |
| 旋转角 | 任意角 `atan2` 连续插值（需自写 shader） | 扫描端 transform 已完成 90° 旋转；动画层做"冻结帧→新布局"交叉淡出 + 轻微缩放收拢（wlroots 0.20 的 `wlr_render_texture_options.transform` 只接受 90° 枚举，任意角需自写 shader，见报告 §4 Plan B） |

## 构建（草案验证用；本轮未执行）

```sh
# 以 r96+0001..0003 为基座打上本补丁后，沿用 r113 README 的免密入口
sudo -n /usr/local/sbin/<chroot-build-wrapper> /tmp/r116-phoc-src --name t136-rotation-anim-r116 \
  --subprojects-from /opt/elden/arm64-sid/build-phoc-src0580/phoc -- \
  -Dbuildtype=release -Dembed-wlroots=enabled -Dgtk_doc=false -Dman=false \
  -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled
```

## 上机验证 / 回滚（**本轮未执行**，留待父会话裁定后设备窗）

- 回滚件：当前在役 freeze 档 `out/phoc-rotation-anim-20261215/phoc-r113-freeze`
  （sha256 `8e8b72197b32d3acb9f4586d61eaa88d8d083532c0765bad25320d884ecb3c95`），
  r96 基线 `/root/phoc-current-r96`（`ac514cf3…`）；安装走 `scripts/phoc-install.sh`（divert+hold），重启走 `systemctl stop greetd; sleep 3; systemctl start greetd`。
- 先 `scripts/device-lock.sh -w 1200` 取设备锁；先 QEMU 或离线构建门。
- 验证脚本草案：`out/t136-rot-anim-r116-20261216/test-rotation-anim.sh`（不在本轮执行）。

## 来源与许可证

- 思路来源（冻结上一帧、布局事务、folded margin、快照 damage 修正）：`https://github.com/alex-kish/begonia-droidian`
  `patches/phoc/0001..0005`（commit `83631ab1` / `af3f672b`，patch 头注明作者 Alex，部分 `Co-Authored-By: Claude Opus 5.5`）。
  该仓 **无 LICENSE 文件**（GitHub API `license: null`）；补丁改的是 phoc 源码，phoc 为 **GPL-3.0-or-later**，
  因此这些补丁与本文档的适配件按 GPL-3.0-or-later 同源处理（r113 README 写"Apache/GPL 同源"不准确，已在本轮报告记录）。
- 上游可复用的部分：phoc MR !619（已并入 0.59，提供 layout transaction + shield 框架；**无旧帧动画**）。
- 本草案的 `phoc_output_snapshot_scene()` / `phoc_output_draw_rotation()` 为新写，只复用 phoc 自身公开/私有 API。
