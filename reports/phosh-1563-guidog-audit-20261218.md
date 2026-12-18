# phosh !1563：guidog note 2969324 判读（「是否我们做错了」）— 2026-12-18

> 对象：`World/Phosh/phosh` MR **!1563**「Draft: Port to GTK 4」（作者 arun-mani-j，**不是我们的 MR**；我们只是评论者）。
> 触发：我方评论 note **2969255**（2026-12-17T14:40:05Z）→ guidog 回复 note **2969324**（2026-12-17T15:08:38Z，方向性负评）。
> 同期我方外发：gtk!10010 评论 note **2968855**（07:45Z）、`wmww/gtk4-layer-shell` issue **#134**（14:47Z）。
> 上游现查时间 2026-12-18T07:1xZ（API 带 token）。

## §0 结论（一句话）

**guidog 没有指出我们代码/测量有错**（也没逐条看补丁）；他反对的是**方向与时间**：继续围绕陈旧 Draft MR !1563 重基、并沿 gtk4-layer-shell 补丁路线投入，属于维护者已明确不走的岔路（上游走 GTK 侧 `GdkCustomSurface`：guidog 自己的 Draft MR **gtk!10010**）。三条事实核对：**1 条不成立（base 不陈旧）/ 2 条成立（MR 本身陈旧、路线不被上游采纳）**；建议 **停止 !1563 线、不回复、不再投入**。

## §1 原文（note 2969324，逐句拆）

> Sorry to say that but what happens with these AI heavy detours is that you *slow* *down* the GTK4 migration as you base work on stale branches and roads we're not going to take eating away maintainer time. We know how to rebase this and what the issues are and we're working on a proper GTK side solution, we've also demonstrated a fully running GTK4 Phosh in the past. This is really only wasting cycles.

拆成 4 条可核对断言：
1. 「base work on stale branches」；
2. 「roads we're not going to take」；
3. 「we're working on a proper GTK side solution」（+「we know how to rebase / what the issues are」「demonstrated a fully running GTK4 Phosh」）；
4. 「wasting cycles / eating maintainer time」（价值判断）。

## §2 事实核对（每条附现查证据）

### ① 「stale branches」：对我们的 rebase base **不成立**；对 !1563 本身成立

- !1563 head `666e85bb` 的 commit 日期 **2026-01-09**（`GET .../repository/commits/666e85bb` → `committed_date 2026-01-09T12:52:20+05:30`），MR 创建 2024-10-30，2026-05-09 之后无新提交；merge-base `5c7f725e` 日期 **2026-01-07**。
- MR 现态：`state=opened`、`has_conflicts=true`、`merge_status=cannot_be_merged`、`detailed_merge_status=draft_status`。→ **MR 本身确是陈旧分支**。
- 我们的 fork 分支 `gtk4-1563-rebase`（评论发时 `c7501008`）：把 `666e85bb` merge 到 `main 006f8d0c`（2026-12-15T15:58Z）；评论发出时间 2026-12-17T14:40Z，而 `main` 下一个 merge `cb545cc5` 是 **2026-12-17T22:00Z**（评论之后）。⇒ **发评论时我们的 base 就是当时最新 main**，不是陈旧分支。
- 现状（12-18）：`main` 只比我们的 base 多 1 个 merge（`cb545cc5` `home: Reset the overview when folded, again`），分支尚未再 rebase；属 1 天滞后，不构成「陈旧」。

### ② 「roads we're not going to take」：**成立**

- 上游维护者自己给 GTK4 迁移的落点 = **GTK 侧**：issue **#65**（`Investigate GTK4 switch`）guidog 2026-06-04 原话：「Here's a very early draft for the needed GTK4 bits: **GNOME/gtk!10010** … sufficient to run the needed layer surfaces as demoed recently but needs a lot more work on the GTK side.」
- **gtk!10010**（现查）：标题 `Draft: Add GdkCustomSurface interface`，**作者 guidog**，创建 2026-06-04，source branch `custom-surface`，现 `opened`（Draft），最后更新 2026-12-17T07:45Z（即我们评论之后）；note 区有 otte/wmww/bugaevc/guidog 2026-08 的架构讨论（14+ notes）。这是维护者口里的「proper GTK side solution」。
- 我们的 !1563 重基路线是 phosh 侧：依赖 `gtk4-layer-shell`（MR 自带 subproject wrap + 补丁）、libadwaita/GTK4 控件改写、`PhoshLayerSurface` 在 realize 前 configure 的 workaround，以及我们在 12-18 新增的 gtk4-layer-shell 补丁 0003/0004（rebind registry、初始 set_size 用 preferred size）与 API 草案 issue #134。在 GdkCustomSurface 路线下这些都被 GTK 原生接口取代 ⇒ 确属「不会走的路」。
- 判读：我们的技术观察（width 0 是 GTK/GDK state machine 的 ordering 问题，与 note 2968855 在 gtk!10010 上的分析一致）没错；错在**载体**——沿用 !1563 旧方案并在 gtk4-layer-shell 上加补丁，与维护者已推进 6 个月的 GTK 侧方案平行。

### ③ 「proper GTK side solution / 已演示能跑」：**成立（可验证到 MR/issue 层）**

- gtk!10010 存在且活跃（见 ②）；#65 上 guidog 明说用它「已演示能跑需要的 layer surface」。
- 「demonstrated a fully running GTK4 Phosh in the past」：无公开链接可复核（只能确认 #65 的表述与 gtk!10010 的存在）；不反驳。

### ④ 「AI heavy detours / eating maintainer time」：**部分成立（流程层面可挑的错）**

- 我方评论合规：首行披露 AI 辅助、内容全部可复现（merge head、构建/设备读数、revert 复现路径），**没有提问、没有催回复**；措辞克制。gtk!10010 上 note 2968855 是对方 Draft MR 的实机技术反馈（ordering 复现 + API 3 点），对维护者有信息量；gtk4-layer-shell#134 是对 wmww 库的 API 提案（库维护者不是 phosh 维护者）。
- 但成本是实的：围绕一个 2026-01 陈旧、带冲突、维护者不会采纳的 Draft MR，我们做了 arm64 重基 28 文件/59 hunks + 真机 nested 测试 + 3 个外发面；在维护者视角 = 一条 `AI heavy detour` 占了 note 区与时间。且 12-18 继续加了 4 个 commit（含改 gtk4-layer-shell 补丁）并推 fork —— 在同一不采纳路线上的追加投入。
- 结论：**不是技术做错，是选线/时机错**（在确认维护者路线前把资源投入陈旧 MR 载体上；外发前未先看 #65 / gtk!10010 的路线信号——两处信号都在 2026-06-04 就公开了）。

## §3 处置（收尾）

- **停止 phosh!1563 重基线**（T139）：不再推分支、不再追评、不再上机/构建；fork 分支 `gtk4-1563-rebase @ ae7115e8`（10 commits）与报告仅存档（`.pi/sessions/2026-12-18T05-16-42-654Z_0556a214…`、`reports/phosh-gtk4-1563-*.md`、`reports/phosh-gtk4-1563-ci-fix-20261218.md`）。
- **不回复 guidog**：note 2969324 无提问、无待办；回复只会增加 note 噪音（与「stop detours」相反）。T139 的「是否回帖」= 不回（待用户如需异议再裁）。
- 保留不动的外发面：gtk!10010 note 2968855（对 GTK 侧方案的实机反馈，方向一致）、`wmww/gtk4-layer-shell#134`（独立库 API 提案，无 phosh 承诺；若 wmww 回复可单线处理，但不再据此改 phosh 分支）。
- 若将来再做 GTK4 相关上游贡献：落点 = gtk!10010 / 其后续；不在 !1563 或 gtk4-layer-shell 上加码。
