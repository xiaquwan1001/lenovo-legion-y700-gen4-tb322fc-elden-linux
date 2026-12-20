# #942 wlr_allocator_create_buffer 返回的 buffer 是 drop 不是 lock（n_locks=0）⇒ 误用 wlr_buffer_unlock 会触发断言 abort

- **场景**：phoc 旋转过渡动画 WIP（`phoc_output_snapshot_scene()`）为离屏快照调用 `wlr_allocator_create_buffer()`，随后对返回 buffer 写了 `wlr_buffer_unlock(buffer)`（r116 草案 3 处）。
- **事实（wlroots 0.20.2）**：`wlr_allocator_create_buffer()` 走 `wlr_buffer_init()`，返回时 `n_locks = 0`——调用者持有的是 **drop**（生命周期引用），不是 lock。`wlr_renderer_begin_buffer_pass()` 加锁、`wlr_render_pass_submit()` 解锁后归零；`wlr_texture_from_buffer()` 再加锁（+1），草案随即 `wlr_buffer_unlock()`（−1）归零并释放，动画结束 `wlr_texture_destroy()` 再 unlock 即触发 `phoc: types/buffer/buffer.c:65: wlr_buffer_unlock: Assertion 'buffer->n_locks > 0' failed.`（SIGABRT；两条错误路径也在 n_locks=0 时 unlock）。
- **判据/修法**：`wlr_allocator_create_buffer()` 的产物用 `wlr_buffer_drop()` 释放（与 wlroots `wlr_texture_from_dmabuf()` 的 `dmabuf_buffer_drop()` 同型；r117 修订 3 处 unlock→drop 后真机稳定，10 次旋转 + 约 14 min 观察 0 崩溃）；`wlr_swapchain_acquire()` 返回的已加锁 buffer 才用 `wlr_buffer_unlock()`，两者别混。
- **账**：`reports/t136-rot-anim-device-r117-20261216.md`、`patches-userland/phoc-rotation-anim-r117-20261216/README.md`、`out/t136-rot-anim-r117-20261216/logs/journal-v1-crash.txt`。
