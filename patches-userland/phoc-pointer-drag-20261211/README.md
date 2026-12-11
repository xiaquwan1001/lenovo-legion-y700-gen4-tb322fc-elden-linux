# phoc 本地补丁：相对指针运动喂进手势 + 拖拽延后到指针真的移动（T125，2026-12-11）

> 基线源码树 = `~/elden-cache/wt/phoc-pointer-drag-r77`（`branch phoc-pointer-drag-r77`，
> 基 = `phoc-059-rebase` 的 `0edc953` + `phoc-t98-20261203/0001` + `phoc-t114-tap-r72/0001`，
> 即**设备在役件 345d1e64… 的同一源状态**，只少了当年遗留的 `t92dbg` 调试打印）。
> 定因与上机读数 = `reports/t125-pointer-drag-r77-20261211.md`。

## 1 问题（一行）

鼠标**能点不能拖**：顶/底栏抽屉拖不到中间态，因为 phoc 只把**绝对**指针运动喂进手势系统，
真实鼠标（含触摸板）报的是**相对**运动 ⇒ 拖拽手势永远收不到 `update`。

## 2 两处改动（都在 `src/cursor.c`）

| # | 位置（改前行号） | 改动 | 为什么 |
|---|---|---|---|
| 1 | `handle_pointer_motion_relative()` :1505 | 把 `(cursor->x+dx, cursor->y+dy)` 作为 `PHOC_EVENT_MOTION_NOTIFY` 喂给 `handle_gestures_for_event_at()` | 绝对路径 :1533 早就有这一句，相对路径缺；触摸板同理 |
| 2 | `on_drag_begin()` / `on_drag_update()` / `on_drag_end()` / `on_drag_cancel()` | press 时只记下触发点（`drag_pending`），指针移动超过 `PHOC_POINTER_DRAG_SLOP`（4 px）才调 `phoc_draggable_layer_surface_drag_start()` | 触摸是「按住即手势」，指针按下可能是**点击**。不延后的话一次单击会走完 PENDING→END 一拍，`drag_end` 会把客户端刚切过去的 folded/unfolded 又改回来 |
| 3 | `on_drag_update()` 的 DRAGGING 分支 | 序列为 NULL（指针）时不发 `send_touch_cancel` | 指针拖拽没有 touch 序列；原来的 `GPOINTER_TO_INT(NULL)=0` 会去取消**别人的** touch point 0 |

`drag_start` 用的仍是 **press 时的坐标**（`drag_pending.x/y`），所以起始 margin、动画接管判定（"caught during animation"）与触摸路径语义一致。

## 3 门（2026-12-11 现跑）

| 门 | 命令 | 读数 |
|---|---|---|
| G1 编译 | `meson setup … --cross-file /tmp/cross-phoc-sid.ini -Dembed-wlroots=enabled -Dxwayland=enabled` + `ninja src/phoc` | rc=0，546 步；`cursor.c.o` 复编 0 warning |
| G2 依赖/ABI | `objdump -p` / `objdump -T` | NEEDED 18 项与在役件同（含 `libwlroots-0.20.so`），max GLIBC 2.38（设备 2.43） |
| G3 打补丁可复现 | `git apply` 于上述基线 | rc=0（`reports/t125-pointer-drag-r77-20261211.md` §4） |
| G4 上机 | 件 `acfd3d9e…`（839 656 B，`patchelf` rpath `$ORIGIN:/opt/elden-phoc-059`），divert+hold 未破，`dpkg -V` 空，会话 1×phoc/1×phosh | 已装；**行为待 H40 用户验收** |
| G5 回滚 | `/usr/bin/phoc.dpkg-dist` 仍在 + 旧件 `345d1e64…` 本仓可重建 | 见报告 §6 |

## 4 不改变什么

- 触摸路径语义不变：只是把 `drag_start` 从 touch-down 挪到第一次「真的动了 >4 px」的 touch-update；
  手指轻点顶栏本来就不触发点击动作（`phosh` 的 `released_cb` 只在非 touch 时发 `activated`）。
- 协议层零改动（`zphoc_draggable_layer_surface_v1` 未动）。
