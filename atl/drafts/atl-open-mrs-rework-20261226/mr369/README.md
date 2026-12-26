# !369 — `libandroid: refuse a Vulkan surface without native handles`（复核记录）

状态（2026-12-26 只读快照 `evidence/mr369.json`）：opened / 非 Draft / sha `e1de0b74` / `mergeable` /
1 commit（`e1de0b74`，9 行 / 1 段）/ 分支 `libandroid-vk-null-handles` /
1 file `src/libandroid/native_window.c` +6/−0。

- 审计结论（lane-b §3.3）：**无风险**，R1..R5 全无命中。
- 讨论（`evidence/mr369-discussions.json`）：只有 1 条我方 system note（`4526598492` added 9 commits，12-19 rebase），
  **0 条人类评论、0 条未 resolve 线程**。
- fork CI `3221267313` success（审计记录）。

## 结论

**无需整改、无需外发**。只读复核与审计一致；commit message 9 行 / 1 段（无维护者意见，不列入本轮短文化改写清单）。

## 未证实

- 维护者是否接受/合入——**未证实**（0 评论）。
- 无 native handle 的 Vulkan surface 拒绝路径未经真机验证——**未上机**。
