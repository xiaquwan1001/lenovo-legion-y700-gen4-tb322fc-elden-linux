# aw88461 v4 —— 计划件（**整包作废，不得发送**；增量见 `../aw88461-v4-delta-20261224/`）

> **2026-12-24 状态变更**：v3 已合入 sound for-7.5（11/11，`9227a99cd9ba..b0a1c8a5ad04`）⇒ 本计划「cover+11 枚 v4」作废；
> 只保留 03/11 Medium 做增量补丁（base = for-7.5 当前 tip），08/11 提交信息项记录不做；12-24 日位 linux-sound 窗口已满。
> **增量备料目录 = `../aw88461-v4-delta-20261224/`**（单枚 `series/0001-*.patch`，门读数见该目录 README）；
> 下方整包计划仅作历史档案，不得据此发送。


## 1. 目的

v3（2026-12-22T12:32Z 实发）后收到 2 封 sashiko 评审：

| MID | 补丁 | 级别 | 摘要 | v4 处置 |
|---|---|---|---|---|
| `sashiko-outbox-284294@kernel.org` | 03/11 | Medium | `aw88461_recover()` 在 `aw88461_apply_seq()` 失败路径未调 `aw88461_down()`，`amp->powered=false` 后功放可能仍上电 | 失败路径改 `return aw88461_down(amp, -EIO);`；提交信息补一句 |
| `sashiko-outbox-284290@kernel.org` | 08/11 | Low | 提交信息误称非零 0xff sentinel 原被静默丢弃；实际旧校验循环为 `-EINVAL`，去掉后为 `-EIO` | 提交信息改写准确；代码 diff 不变 |

不改 v3 其余 9 枚语义与排序；base 仍 `f8943fa8851c`。

## 2. 出件与验证（整包已作废）

- 新目录 `kernel/audio/drafts/aw88461-v4-20261223/series/`（cover + 11 枚），v3 原件不动。
- 工作树 `kernel/cache/trees/active/aw88461-v4-20261223` 分支 `aw88461-v4-20261223`（HEAD `051f296d59e0`）。
- 本地门：G1 git am rc=0、G2 checkpatch 11/11 0E/0W/0C、G3 W=1 编译 rc=0 零告警、G5 msg-style GREEN、G6/G8/G9 通过（数字见 README.md）。

## 3. 排期（不立刻发）

| 项 | 值 |
|---|---|
| 同族 | `family:aw88461-followup`（v2 2026-12-20T03:05Z、v3 2026-12-22T12:32Z） |
| 间隔规则 | ≥2 天 ⇒ **最早 2026-12-24T12:32:13Z** |
| 当前决定 | 用户 2026-12-23：「可以按 bot 修并出 v4，但不立刻发，只排期」 |
| 发前必须 | 用户二次核对批准 → 当天 `upstream-gate check` → `send-gate.sh check`（rate 全 clear）→ `request` → `approve` → `send --yes` |
| 跟踪 | taskboard 草稿任务（due 2026-12-24，状态 draft；不自动 claim/send） |

## 4. 进度

- [x] 读取 2 封 sashiko 原文（`lore-fetch-raw.py`，t.mbox.gz 路径）
- [x] v4 分支整改 0003/0008 + cover，重生成 series + AI 披露
- [x] 本地门 G1/G2/G3/G5–G9
- [x] 建 taskboard 草稿任务排期
- [x] ~~待用户批准后发 v4~~（2026-12-24 作废：整包不得发送；改走 `../aw88461-v4-delta-20261224/` 增量备料）
