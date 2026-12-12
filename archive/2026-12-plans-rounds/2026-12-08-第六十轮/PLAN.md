# 第六十轮（2026-12-08）PLAN —— 两条不依赖外部回复的 host/device lane

> 来源：第五十九轮收口（doctor FAIL=0 / WARN=18 存量）后的开放面。用户 2026-12-08 已授权：可操作设备、可直接唤醒。
> 写面互斥；`gate.sh` 在本目录。

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **E** | **T82 纯上游 DT schema 差集归因**：跑 `scripts/gate-board-dts-pure-upstream.sh --whitelist`（run A / run C / run W 三档），把 run C 的诊断逐条归因到「真差集 / 白名单内 / 上游 schema 缺能力」，出可执行的收口清单（每条 = 该改哪个 DT 节点或该提哪个 binding） | worker（`custom.ustc-pool/ustc-glm`） | `reports/t82-dt-diffset-attribution-r60-20261208.md`（+ `out/t82-r60/` 原始日志） | `gate.sh --lane e` |
| **F** | **T83 A 类固件可替代性的真上机**：3 件 A 类零成本件走 `scripts/firmware-swap-a-class.sh`（先前只 dry-run 过）⇒ `--check` → `--apply` → 设备功能面判据 → 留回滚命令；**任何一步不成立就回滚并如实记** | worker（`custom.ustc-pool/ustc-dsf2`） | `reports/t83-a-class-device-r60-20261208.md` | `gate.sh --lane f` |

## 判据

- **E**：① 三档读数照抄（run A / run C / run W 与白名单内=runC−runW，且相加等于 run C）；② 每条诊断一行归因，**总数与 run C 相等**（不许漏项、不许凑数）；
  ③ 收口清单每条能落到 `TASKS/G1.md`/binding 或 DT 节点；④ 明写「本轮不改 DT、不投递」。开编前 `build-slot run elden:t82-r60 --jobs 8 -- …`。
- **F**：① `--check` / `--selftest` 改前读数；② apply 后逐件给 sha 对照（设备侧与上游候选件）；③ 功能面判据（每件至少一条可复跑的设备侧断言）；
  ④ 回滚命令原文 + 实测回滚后 sha 复原；⑤ 失败或 SKIP 一律如实写（不写成 PASS）。

## 边界

- E 只读内核树（不含 `build/` 写操作之外的改动），不改仓内 DT；F 独占设备，不跑 `pm clear`/重装/写槽位；adb 侧他人机禁写。
- 两条都不外发、不 push、不 `git commit`。
