# stevia !350 四朝向契约草案（夹具上机证据整理）— 2026-12-28

> **本目录仅为上游草案备料。未外发、未 push、未改 GitLab !350/issue/评论、未碰设备。**
> 发出前须经用户二次核对。撰写协助：pi coding agent (LLM)。

## 文件

| 文件 | 用途 | 状态 |
|---|---|---|
| `four-orientation-contract.md` | !350 四朝向契约 + 证据边界 + 未上机项 + 维护者待确认（含可粘贴英文增补段） | 草案 / 未外发 |

## 事实来源（只引用，不新增读数）

- 2026-12-27 四朝向夹具上机：`phosh/stevia/reports/stevia-350-fixture-device-20261227.md`
  （T0 18/18、T1 17/17、T2 58/58、T3 93 PASS / 2 SKIP、T4 47 PASS / 12 FAIL（旧契约口径）、恢复读回）
- 2026-12-28 A2 逐键提交契约（T4 重跑）：`phosh/stevia/stevia-350/reports/stevia-350-t4-a2-keydrag-20261228.md`
  （host `--selftest` 40/40；设备 T4 79 PASS / 0 FAIL / 0 SKIP）
- 裁决：`phosh/stevia/reports/stevia-350-adjudication-options-20261227.md` §2.0/§2.3（用户 2026-12-27 A2）
- 夹具草案（已按 A2 改文字，本轮不改）：`phosh/stevia/stevia-350/drafts/fixture-draft-20261226.md`
- 证据归档：
  - 12-27：`phosh/stevia/reports/artifacts/stevia-350-fixture-20261227T074240Z/`
  - 12-28：`phosh/stevia/reports/artifacts/stevia-350-t4a2-20261228T115219Z/`
- host-only 后续（**只引用，未上机，不作为本草案结果**）：
  - `phosh/stevia/reports/stevia-350-long-press-spacer-20261227.md`
  - `phosh/stevia/reports/stevia-350-locate-key-bounds-20261227.md`
  - 补丁目录：`phosh/stevia/stevia-350/drafts/stevia-350-followup-20261227/`

## 数字一览（先数字）

| 阶段 | 读数 | 状态 |
|---|---|---|
| T1 split 几何（四朝向） | **17/17 PASS** | 已上机（12-27） |
| T2 全键命中（四朝向） | **58/58 PASS** | 已上机（12-27） |
| T3 长按候选（四朝向） | **93 PASS / 2 SKIP / 0 FAIL** | 已上机（12-27）；2 SKIP 为观察项，含长按 central spring 的 `POS_IS_OSK_KEY` 断言，**不隐藏** |
| T4 key-drag（四朝向，A2 新契约） | **79/79 PASS / 0 FAIL / 0 SKIP** | 已上机（12-28 重跑） |
| T0 标定（四朝向） | 18/18 PASS | 已上机（12-27） |

## 写域声明

本目录为 D lane 新建；未改 README、旧稿、reports、patches、任务板。
