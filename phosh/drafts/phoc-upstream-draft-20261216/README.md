# phoc 旋转过渡动画 — 上游 draft 补丁序列（T136，2026-12-16）

上游 issue：`World/Phosh/phoc#438`（https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/438）
方案/查重账：`reports/t136-upstream-draft-20261216.md`

## 基座与形态

- 基座：`World/Phosh/phoc` main `51808950fc`（2026-11-27，= 0.59.0 + hide-cursor/move-protos 等少量提交；wlroots 0.20.2）。
- 形态：4 枚 `git format-patch` 序列（recipe 顺序），每枚带 `Signed-off-by:` + `Assisted-by: pi coding agent (LLM)`。
- 来源：本地在役件 `patches-userland/phoc-rotation-anim-20261215/`（freeze 档 0001–0003）+ `patches-userland/phoc-rotation-anim-r119-20261216/`（动画），已 rebase 到 main 并做两项清理：
  - 去掉 `PHOC_MODESET_SHIELD` 环境变量逃生口（freeze 为默认行为；`modeset_shield` 字段/分支一并删，shield 函数仍留给 server.c 的会话切换）；
  - 去掉 `PHOC_ROTATION_ANIM` / `PHOC_ROTATION_ANIM_MS` 调试 env（时长/缩放改为编译期常量 `ROTATION_ANIM_MS=350.0`、`ROTATION_ANIM_ZOOM=0.06`；若维护者要 GSettings 再改）。
- 顺序注意：0002 的 output.c hunk 以 0001 清理后的代码为上下文，必须按 0001→0002→0003→0004 叠。

## 序列

| # | 文件 | 角色 | 说明 |
|---|---|---|---|
| 0001 | `series/0001-output-Freeze-last-frame-instead-of-raising-shield-o.patch` | feature（freeze） | `output: Freeze last frame instead of raising shield on modeset`：布局事务期间保留上一帧（不再 raise 黑 shield），事务结束 damage whole 重绘 |
| 0002 | `series/0002-layout-transaction-Don-t-wait-for-configures-that-ne.patch` | prep | `layout-transaction: Don't wait for configures that never get acked`：未 map/destroy 的 layer surface 不拖事务；abort 时 generation++ 丢弃 stale ack；只有事务真正 active 才按 configure 触发布局过渡 |
| 0003 | `series/0003-layer-shell-effects-Keep-folded-drag-surfaces-folded.patch` | prep（可拆独立 MR） | `layer-shell-effects: Keep folded drag surfaces folded on size change`：折叠态 drag surface 在旋转/尺寸变化时跟新的 folded margin |
| 0004 | `series/0004-output-Add-rotation-transition-animation.patch` | feature（动画） | `output: Add rotation transition animation`：render-pass 快照旧/新场景，旧帧交叉淡出 + 轻微缩放（350 ms）；零原生 GL/readback；快照 buffer 用 `wlr_buffer_drop`（allocator create 返回 drop 不是 lock，`PITFALLS #942`） |

验证：

- 在干净 main `51808950fc` 上按序 `git apply --check` + `git apply` 4/4 通过（本地 worktree 实测）；合计 `6 files changed, 407 insertions(+), 17 deletions(-)`。
- aarch64 chroot 构建（`<chroot-build-wrapper>`，`--name t136-upstream-draft-20261216`，`-Dembed-wlroots=enabled -Dwlroots:renderers=gles2 -Dtests=false -Dxwayland=disabled`）：**RESULT: PASS**，712 targets，无新告警（仅既有 gvdb `-fanalyzer` 输出）。
- 本序列**尚未开 MR**（等 #438 维护者回帖确认落点/形态后再推 fork）。
