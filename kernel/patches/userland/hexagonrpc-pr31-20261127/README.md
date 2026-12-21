# hexagonrpc PR #31：可写 overlay（hexagonfs 层次版，已上机 + 已投递 + 2026-12-20 复核修订）

- 上游 PR：**https://github.com/linux-msm/hexagonrpc/pull/31**
- 分支：`xiaquwan1001/hexagonrpc:writable-overlay`，基线 `linux-msm/hexagonrpc` **`3702396`**（rebase 后）
- HEAD：**`7eeb885ebd5c30413efa5a6d9d158eb420e1df41`**（8 个提交；2026-12-21 加 `..` 逃逸修复）
- 本目录 = `git format-patch 3702396..7eeb885` 原文（8 枚，可直接 `git am`），与 PR 逐字一致
- 工作区：`~/src/hexagonrpc-pr`（本机）；旧草稿 `../hexagonrpc-write-20261127/` 已被本目录取代（保留作证据）
- 投递/回读记录：`SENT.md`、`pr-body.md`、`reply-beebono-20261220.md`、`receipts/`


## 2026-12-21 修复 gabin8 报的 overlay `..` 路径逃逸（PR #31 review）

- 问题：https://github.com/linux-msm/hexagonrpc/pull/31#issuecomment-7896593575 —— `overlay_phys_path()` 把 DSP 路径按文本拼到 `-O` 下再由内核解析，带 `..` 的 open-for-write / remove / rename 会逃出 `-O`；只读侧 `walk_openat()` 已把 `..` 夹在根内。
- 修法：`hexagonrpcd/hexagonfs.c:169` 新增 `has_dotdot_segment()`，在 `overlay_phys_path()`（`:194`）统一拒绝任何 `..` 段并返回 `-EINVAL`，覆盖 `overlay_open*`/`stat`/`exists`/`mkdir_parents`/`remove`/`rename` 全部入口。
- 测试：`tests/test_overlay.c:test_dotdot_rejected` 覆盖写打开/remove/rename 三条；**阴性对照**：修前 `096dcab` 报 `write with '..' was not rejected: fd=1` 且创建 `-O` 旁文件，修后 `fd=-EINVAL`、哨兵文件未被删/移，`meson test` 5/5（x86_64）。
- 交叉编译：aarch64 46 目标 rc=0，改动文件 0 warning（其余 14 条为目标树既有 warning）。
- 外发：fork 分支 `writable-overlay` 推至 `7eeb885`（快进），回帖 https://github.com/linux-msm/hexagonrpc/pull/31#issuecomment-7899769005（419 B 回读一致）；`upstream-gate check --kind reply` **rc=0 / FAIL=0 WARN=5**（receipt `receipts/20261221T0237Z-github-reply.json`）。
- 边界：**本轮未上机**（只改拒绝 `..` 的负路径，不改正常路径行为）；未改 PR 描述，未动设备。

---

## 2026-12-20 复核修订（beebono 两条 bug + 自查 polish）

1. `rpcd_builder.c:180`：`hfs_mkdir("registry", 1, …)` → **3**（否则 `sns_reg_version`/`parsed_file_list.csv` 被静默丢弃）。
   新增 `tests/test_rpcd_builder.c` 断言 `/persist/sensors/registry` 恰有 `registry` / `sns_reg_version` / `parsed_file_list.csv` 三项。
2. `hexagonfs.c:560`：`hexagonfs_openat_write()` 在 `overlay_open_file()` 前调用 `overlay_mkdir_parents(vpath)`
   （否则空 overlay、无先 copy-up 时新建文件 `ENOENT`）。`tests/test_overlay.c` 在**空 overlay** 先跑新建 `config/DIR` 用例，
   再做 copy-up/回读/rename/remove/-EPERM。
3. 顺手：man page 无 `-O` 语义改为与实现一致（`AEE_EUNSUPPORTED`，不再是 "accepted but discarded"）；
   `hexagonfs_open_root()` 错误路径补回 `ops->close(fd->data)`；`listener.c` mismatch 分支 `n_out==0` 不再 `calloc(0)`；
   去掉 `apps_std.h` 重复声明与未用 `#define O`；每枚提交加 `Assisted-by: pi`。
4. 验证：每枚提交单独 `meson setup && ninja && meson test` 全绿（前 5 枚 3/3、后 2 枚 5/5）；
   HEAD `meson test` **5/5**；`aarch64-linux-gnu-gcc` 交叉构建 46 目标 **0 warning**。
   **复核两修已上机**（2026-12-20，TB322FC，静态件 sha `42ebf2a5…`）：空 overlay + 移走 `-R` 的 `DIR`/`sns_reg_version`，
   单次手工 attach（sensorspd 保持 disabled）无复位、journal 无两条 open 错误与 `DIR for writing` 错误；overlay 自动建目录并写
   `DIR 3 B`/`sns_reg_version 9 B`（另 `cam_registry_dump 18628`、`parsed_file_list 15719`、`fstempfile 15719`）；
   三属性 true、ssccli Z≈9.7、failed=0；测后已恢复旧二进制/旧树/旧 overlay/安全态。证据见
   `reports/hexagonrpc-pr31-hardware-verify-20261220.md` 与 `out/hexagonrpc-pr31-20261220/device-test/`。

## 与旧草稿（0001+0002）的区别

| 面 | 旧草稿 | 现在（PR #31） |
|---|---|---|
| 层次 | overlay 分派挂在 `apps_std`（fd ≥ 1000） | `hexagonfs_openat_write()` + mapped 文件类型；`apps_std` 无 overlay 逻辑 |
| 读路径 | 只读 `fopen` 只查 `-R` | overlay-first：文件在 overlay 即服务，目录/虚拟项仍走 `-R` |
| 路径 | apps_std 里手工传 vpath | `hexagonfs_fd.vpath` 由 `hexagonfs` 维护（backend `calloc` 零初始化） |
| 只读树保护 | 无 | 只在 `-R` 里的文件 `fremove`/`frename` ⇒ `-EPERM` |
| 方法表 | 注册未验证签名 | 只声明观察到的方法（5/23/24/33/34/35/36） |
| 单测 | 无 | `tests/test_overlay.c` + `tests/test_rpcd_builder.c`，`meson test` 5/5 |
| `'w'` 语义 | 未定义 | **不截断**（PITFALLS #744，A/B：6851 B/三属性 true vs 699 B/accel+prox false） |
| 编译告警 | 有 | 0（x86_64 与 aarch64 交叉均为 0） |

## 上机验收（2026-11-27，TB322FC，真重启，空 overlay）

- 部署二进制：`aarch64-linux-gnu-gcc` 交叉编译（`-Ddefault_library=static` 临时静态链）sha256
  `32a7d2c451756425b6b0f75dedbeacd2d2f4ba40c37f7002aeef833ec47fce20` → `/usr/local/bin/hexagonrpcd-patched`。
- 结果：`elden-sensorspd` active / `NRestarts=0` / `systemctl --failed` 空；三属性 true；`ssccli accelerometer` Z≈±9.54 m/s²。
- overlay 真写入 4 件：`cam_registry_dump.txt` 18628 B、`fstempfile` 6851 B、`sns_reg_version` 9 B、`registry/DIR` 3 B。
- 触发条件：**只有 DSP 决定持久化时才写**；正常 boot 读到 `-R/sns_reg_version` 而不写。验收时临时移走该文件（等价 first attach）逼出写路径，验完还原。
- 部署注意：`-O` 路径需对运行用户可创建/可写；发行版侧建议 `tmpfiles.d`。

## 仍开放

1. 未声明 ftell/flen/fileExists/ftrunc/mkdir/rmdir（签名属猜测）。
2. `fopen_with_env_fd`（36）保持只读；写模式只在 `fopen_with_env`（19）观察到。
3. `hexagonfs_remove()/rename()` 只接受绝对 DSP 路径（与 apps_std 传参一致）。
