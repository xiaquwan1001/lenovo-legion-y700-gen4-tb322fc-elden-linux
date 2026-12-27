# upstream-pr-etiquette（上游投递技能包）

> 目录归属（2026-12-25）：技能包在 `upstream/etiquette/`（从仓根 `upstream-pr-etiquette/` 迁入）。
> 边界：`upstream/` 管「上游修复跟进闭环」（watch 清单 / 退役棘轮，见 `../README.md`）；
> 本目录管「怎么投」（礼仪/文风技能，人读规则）；
> 内核补丁提交前机械门与内核发信工具/台账在 `kernel/upstream/`（见 `../../kernel/upstream/README.md`）。

三个技能共用同一个仓内目录，**共用规则只写一次**，其余位置用指针引用：

| 文件 | 技能 | 管什么 | 共用规则落点 |
|---|---|---|---|
| `SKILL.md` | `upstream-pr-etiquette` | GNOME/GitLab（World/Phosh/*、fdo）与 GitHub/Codeberg 提 issue/MR/PR：落点、长度硬线、查重、PR/Issue 正文取舍、MR 干净主题拆分、四分类自查 | **AI 披露 §4**、**外发放行 §6**、**评审归档 §5**、**正文取舍 §7** |
| `upstream-kernel-style/SKILL.md` | `upstream-kernel-style` | 内核邮件 commit/cover/回信文风：长度硬线、禁用词、产品泄漏、像人写的（M1-M8） | 指向 `upstream-pr-etiquette` §4 |
| `upstream-mail-ustc/SKILL.md` | `upstream-mail-ustc` | USTC 邮箱通道发送（`send-gate.sh` / `mailctl.py`）、订阅、lore 归档复核 | 指向 kernel-style + pr-etiquette |

统一门禁：`upstream-gate check ...`（各技能首段给对应 `--channel/--kind`）。
机器脚本与台账：`kernel/upstream/scripts/`、`kernel/upstream/versions/`。
