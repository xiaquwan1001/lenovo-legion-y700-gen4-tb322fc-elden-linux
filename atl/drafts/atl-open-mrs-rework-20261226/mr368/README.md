# !368 — `libandroid: add AKeyEvent_getAction and AInputEvent_getDeviceId`（复核记录）

状态（2026-12-26 只读快照 `evidence/mr368.json`）：opened / 非 Draft / sha `a8abcf5d` / `mergeable` /
2 commits（`e443f40c`、`a8abcf5d`，各 7 行 / 1 段）/ 分支 `libandroid-input-accessors` /
1 file `src/libandroid/input.c` +17/−0（`AInputEvent_getDeviceId` 返回 0/−1 桩、`AKeyEvent_getAction` 返回 0）。

- 审计结论（lane-b §3.2）：**无风险**，R1..R5 全无命中；`blocking_discussions_resolved=true`，无未 resolve 线程。
- 维护者互动：Mis012 `4418760836`（建议 `LINKER_DIE_AT_RUNTIME=`）→ 我方 `4421398970`（12-08）已按事实回复并引 `!318` 先例；
  此后无新评论（`mr368-discussions.json` 只读复核无 resolvable 未 resolve）。
- fork CI `3221266881` success（审计记录）。

## 结论

**无需整改、无需外发**。本轮对 `evidence/mr368.json` / `mr368-commits.json` / `mr368-discussions.json` 做只读复核，
与审计一致；无新 commit message 建议稿（现有 7 行 / 1 段已符合短文化）。

## 未证实

- 维护者是否接受 `LINKER_DIE_AT_RUNTIME=` 那条回复后继续评审——**未证实**（无回执）。
- 该桩的功能（返回 0/−1）未经真机事件验证——**未上机**。
