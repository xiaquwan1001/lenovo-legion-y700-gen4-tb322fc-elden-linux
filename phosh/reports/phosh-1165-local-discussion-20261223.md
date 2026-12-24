# phosh #1165 account1009 意见 — 仅本地讨论（公开回复已撤回）

- 触发：`World/Phosh/phosh#1165` 上 account1009 note `2975317`（2026-12-23T20:34:32Z）向 @guidog 提问：是否真的需要三档模式、两档（`off` 等价 `sensor-suggest`）配合 timers 是否足够。
- 裁定（用户 2026-12-24）：该提问是对着 guidog 的，不代答；**仅本地讨论**。
- 公开动作已撤回：此前误发的我方 note `2975394`（`2026-12-24T00:52:14.696Z`）已通过 API `DELETE .../issues/1165/notes/2975394` 删除，返回 **204**；随后 `GET` 该 note 为 **404**，notes 列表中已不存在。
- 同步清理：`device/versions/upstream-gate/records.tsv` 该行已移除；对应 receipt/草稿/回读件已删；`receipts/latest.json` 回退到发送前版本。

## 本地判断（不对外）

- 当前 !2018 三档枚举 `off` / `sensor` / `sensor-suggest` 来自 guidog note `2959715` 的方案；`off` 会释放加速度计（fork 分支 `src/rotation-manager.c:398`），`orientation-lock` 在任何档都释放，因此把 `off` 并入 `sensor-suggest` 会改变“关闭自动旋转时仍占用传感器”的行为。
- account1009 说的 timers 保护已经在 !2018 中：hold 300 ms、expire 5000 ms（`src/rotation-suggestion.c:40-41`）；他把 Android 的“锁定仍显示建议”语义套到 phosh 的 `orientation-lock` 上，而 guidog note `2959706`/`2959715` 明确 “lock really means don't rotate ever”。
- 是否合并为两档属于维护者设计决定；后续如 guidog 在 #1165/!2018 要两档，再改代码。本轮不外发、不改 !2018。
