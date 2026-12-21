# hexagonrpc PR #31：overlay `..` 路径逃逸修复（2026-12-21）

- 来源：gabin8 review https://github.com/linux-msm/hexagonrpc/pull/31#issuecomment-7896593575
- 结论：已修、已推 fork 并回帖；**本轮未上机**。
- 产物：补丁目录 `patches/userland/hexagonrpc-pr31-20261127/`（8 提交，HEAD `7eeb885ebd5c30413efa5a6d9d158eb420e1df41`，新增 `0008-hexagonrpcd-reject-.-in-overlay-paths.patch`）；工作树 `~/src/hexagonrpc-pr`。

## 分析与修法

- 逃逸面：`hexagonrpcd/hexagonfs.c:overlay_phys_path()` 用 `snprintf("%s/%s", overlay_root, overlay_relative(vpath))` 拼接，`open()/unlink()/rename()/stat()/mkdir()` 交给内核解析 `..`；受影响入口 = `hexagonfs_openat_write()`、`hexagonfs_remove()`、`hexagonfs_rename()`，以及它们共用的 `overlay_open*`/`overlay_exists`/`overlay_stat`/`overlay_mkdir_parents`。只读侧 `walk_openat()` 已用 `pop_dir()` + `path_pop()` 把 `..` 夹在根内。
- 修法：`hexagonfs.c:169` 新增 `has_dotdot_segment()`，在 `overlay_phys_path()`（`:194`）统一拒绝任何 `..` 段并返回 `-EINVAL`，所有 overlay 操作共享同一道边界（与 reviewer 建议一致）。
- 边界说明：`hexagonfs_openat_write()` 的 `copy_up()` 先于该检查调用，但其 `overlay_exists()` 走同一函数返回 false，随后 `overlay_mkdir_parents()` 拒绝；只读 `hexagonfs_openat()` 本身把 `..` 夹在根内，不产生写/删/改名。

## 验证数字

| 项 | 命令 | 读数 |
|---|---|---|
| 阴性对照（修前 `096dcab`） | `meson test -C /tmp/hrpc-build-096 overlay` | FAIL：`write with '..' was not rejected: fd=1`，且 `-O` 旁文件被创建 |
| 修后单测（x86_64） | `meson test -C /tmp/hrpc-build-096` | **5/5 OK**（`overlay` 覆盖写打开/remove/rename 三条：均 `-EINVAL`、哨兵文件未被删/移） |
| aarch64 交叉 | `aarch64-linux-gnu-gcc` 46 targets | rc=0；改动文件 0 warning（目标树既有 14 条 warning 在 `test_hexagonfs.c`/`rpcd.c`/`libhexagonrpc/hexagonrpc.c`） |
| 外发门 | `upstream-gate check --kind reply --issue 31` | rc=0 / FAIL=0 WARN=5（receipt `receipts/20261221T0237Z-github-reply.json`） |
| PR 回读 | `gh api repos/linux-msm/hexagonrpc/pulls/31` | head `7eeb885ebd5c30413efa5a6d9d158eb420e1df41`，state open |
| 回帖回读 | `gh api .../issues/comments/7899769005` | 正文与草稿一致（419 B，sha256 `be30d189036f15b1d47255d566101b2704fa7faa7c8e1d03ba7286528c0bc027`） |

- 外发记录：`patches/userland/hexagonrpc-pr31-20261127/{SENT.md,README.md,reply-gabin8-20261221.md,receipts/}`。
- 未做：未上机（本次只拒绝 `..` 负路径，正常路径行为未变）；未改 PR 描述；未动设备/槽位。
