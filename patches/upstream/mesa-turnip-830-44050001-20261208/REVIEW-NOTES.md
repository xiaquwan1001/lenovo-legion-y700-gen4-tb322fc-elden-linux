# Mesa 贡献规范自查（本系列，2026-12-08）

> 结论先说：**本轮没有补丁可自查**（上游 `main`/`26.3` 已含 DRM `0xffff44050001`，见 `README.md` §1）。
> 本文件因此分两栏：A = 「若上游没有，我们会出什么形状、要过哪些门」（= 已作废的假设栏，留作对照），
> B = 「现在唯一还剩的候选 = 26.2 backport 提名」的真实自查。

## A 假设栏（本项不适用，已作废）

| Mesa 规范项 | 若出新 id 补丁 | 依据 |
|---|---|---|
| MR 模板要的几项 | ① 说明该 id 的来源（`/sys/kernel/debug/dri/0/…` 或 `dmesg` 里的 chip id 行）；② 说明为何 `0xffff` 通配；③ 说明测试（weston/glmark2 输出） | `docs/submittingpatches.rst:288-353`（Submitting Commits）、`2061a5ee` 正文范例「Verified weston,glmark2-es2-wayland」 |
| 要不要 `Fixes:` | **不要**。新增设备支持不是修某个已有提交，`Fixes:` 只用于修具体提交（`docs/submittingpatches.rst:210-229`） | 同上 |
| 要不要 `Backport-to:` | 当时若在 26.3 窗口内可不写；现已过窗口 ⇒ 走 §3 的 backport MR 路线 | `docs/submittingpatches.rst:230-258`、`:451-470` |
| changelog / release note | **不要**单独写。mesa 的 release note 由 release manager 从提交标题汇总，设备表新增不单列 | `docs/submittingpatches.rst:555-579`（Documentation commits 只讲 docs/） |
| `Signed-off-by` + DCO | 必须，且必须与提交作者一致 | `docs/submittingpatches.rst:126-209`（Commit formatting） |
| AI 披露 | 我们的补丁是 agent 起草 ⇒ 带 `Assisted-by: LLM`（几乎全自动时 `Generated-by: LLM`）；**不得**写模型名、**不得**用 `Co-authored-by`。注意 `docs/submittingpatches.rst:88-90` 给「trivial / 机械改动」留了免披露口子（1 行表项大概率落此），但上游实际做法是照写 | `docs/submittingpatches.rst:77-99`；上游实例 `712e23c1` 的 `Assisted-by: LLM`、`955dffdd` 的 `Generated-by: LLM` |
| **文字必须是本人写的**（比 trailer 更硬的一条） | `docs/submittingpatches.rst:67-75`：「“AI” shouldn't be used to generate code comments, commit messages, and Gitlab comments… all text should be their own words」⇒ 若投递，commit message/MR 描述必须由作者本人改写定稿，agent 只供事实与草稿骨架（与本仓 `.pi/AGENT-OPS.md` §7「作者本人校对」一致） | 同上 |
| `Part-of:` | 由 merge bot 自动加，作者不写 | 上游实例（`2061a5ee`/`712e23c1` 均由 bot 追加 MR 链接） |

⇒ 作废理由：上游 `2061a5ee` 已经把这一行加进去了（+1 −0，MR <!43878>），我们**本地那枚 1 行补丁与它逐字节相同**
（证据 = `README.md` §2 第 1 行的 diff 结果），再提交只会被 close。

## B 真实候选：把 `2061a5ee` 提名到 26.2 稳定分支

| 检查项 | 自查结果 |
|---|---|
| 目标分支 / MR target | base **和** target 都填 `26.2`（不是 `staging/26.2`；RM 合入时自己改）——`docs/submittingpatches.rst:527-550` |
| 取件方式 | `git cherry-pick -x 2061a5ee`（`-x` 必加，留下 "cherry picked from" 行）——同上 |
| 能不能自己 merge | **不能**。RM 是唯一可推稳定分支的人——同上（原文有 warning 块） |
| `Fixes:` | 不需要（26.2 上是「缺功能」不是「引入回归」）；类别走硬件使能例外 |
| 硬件使能例外是否覆盖 | 覆盖：`docs/submittingpatches.rst:497-503`「backports of new code to support a newly-developed hardware product can be accepted if they can be reasonably determined not to have effects on other hardware」；本提交 = 纯表项 +1 行、只新增一条 id→info 映射 |
| 回归面 | 无：未新增/改动任何 `A6xxGPUInfo` 字段，也没碰 `dev_id_compare()` 匹配逻辑 |
| 冲突 | 无：26.2 head(26.2.8) 上 `git apply --check` = **rc=0，offset −18**（2026-12-08 实测，见 `README.md` §3） |
| 署名 | 保留原作者 `Signed-off-by: Lakshman Chandu Kondreddy`；`cherry-pick -x` 保留原提交正文，提名 MR 里我们自己加 `Signed-off-by`（作为投递者）；MR 描述由作者本人写定稿（见上「文字必须是本人写的」） |
| Cc（非原作者） | Cc 原作者 `lkondred@qti.qualcomm.com` 与改名者 Dmitry `<dmitry.baryshkov@oss.qualcomm.com>`——`docs/submittingpatches.rst:463-464` |
| release note | 不单独写 |
| 发信闸 | 本仓侧仍走 `.pi/AGENT-OPS.md` §7（`scripts/send-approval.sh --request`）；本轮**未投递** |

## C 本系列的状态位

- `未投递`（no MR, no mail）。
- 下一步只有两种合法走向：① 什么都不做、等 Debian 把 26.3 进 unstable；② 经批准后按 B 栏投 26.2 backport MR。
