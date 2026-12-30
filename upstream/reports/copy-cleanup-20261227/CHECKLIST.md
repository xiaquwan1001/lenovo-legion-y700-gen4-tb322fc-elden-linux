# GitLab GNOME / freedesktop 文案清理复核清单（2026-12-27）

> 状态：**本轮已完成（用户 2026-12-27 确认）**；线上改动已回读验证，待用户逐条勾验清单。

规则：`upstream/etiquette/SKILL.md` §1/§4/§7。核验方式：改后直连 API 回读（独立于子代理报告复核）。
逐项改前/改后全文见 `lane-gnome.md`、`lane-freedesktop.md`。

## 0. 数字结论

- 覆盖 13 件 open 项（6 GNOME MR + 3 GNOME issue + 1 freedesktop MR + 3 freedesktop issue）。
- 已改 11 件（含 2 条 issue note）；无需改 2 件（`phoc#438`、`stevia!350`）；失败/未解 0 件。
- 另做了 4 个 fork 分支的 commit-message 纯改写（tree 不变，`--force-with-lease`）：`phosh-mobile-settings!418`、`phoc!838`、`phosh!2018`、`wayland-protocols!561`。
- 未证实 1 项：`gnome/gtk#8610` 的 `patch-proposal.diff` 附件是否仍存在（API 无法列举 issue uploads；描述已不再链接）。

## 1. 复核清单（逐条勾）

| # | 项 | 改动摘要 | 新字符/行 | head sha（旧→新） | 待勾 |
|---|---|---|---|---|---|
| 1 | [gtk!10837](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10837) | 描述 1781→1159；删 sha256 自证句/本机报告路径/Rollback 段；AI 披露改规范行；`Closes #8610` 保留；commit 未动（无 trailer 合规） | 1159/14 | `f9e07ddc77`（未动） | [ ] |
| 2 | [gtk#8610](https://gitlab.gnome.org/GNOME/gtk/-/work_items/8610) | 删 `## Fix` 代码段（改指 !10837）；压到 ≤1200；修 AI 披露空格；附件状态未证实 | 1195/21 | — | [ ] |
| 3 | [pms!418](https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/merge_requests/418) | 描述补 `Assisted-by: pi coding agent (LLM)`；删 `Rebased onto current main.`；压 ≤1200；commit 20 行/82 列→10 行/71 列 | 1200/9 | `8375d8d1b7`→`d0abc99eb6` | [ ] |
| 4 | [phoc!829](https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/829) | 描述 1315→1197（保留两问与设备验证一行） | 1197/17 | `c2d2bf38e3`（未动） | [ ] |
| 5 | [phoc#437](https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/437) | 描述 1353→1195；披露统一 `Assisted-by:` 一行 | 1195/13 | — | [ ] |
| 6 | [phoc#438](https://gitlab.gnome.org/World/Phosh/phoc/-/work_items/438) | 无需改（现状合规） | 1116/10 | — | [ ] |
| 7 | [phoc!838](https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/838) | 描述 1192→1082（删构建参数/hash 细节）；commit 单行 293 列→折行 ≤72 列（内容不变） | 1082/13 | `a3178084c9`→`1f0e751547` | [ ] |
| 8 | [phosh!2018](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/2018) | 描述删 `Commits:` 行与自证后缀；4 个 commit 去 `— reviewed by the author.` 并折行 ≤72 | 1051/20 | `8218a9673e`→`4f5f4a8cdf` | [ ] |
| 9 | [stevia!350](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350) | 无需改（现状合规） | 1188/22 | `0079e0375f`（未动） | [ ] |
| 10 | [wayland-protocols#343](https://gitlab.freedesktop.org/wayland/wayland-protocols/-/work_items/343) | 描述改为 per-surface 修正文本 + 补 AI 披露（`toplevel` 0 残留）；note 3879020 缩为指向描述一句；note 3869271 附件句改指 !561 并去自证后缀 | 1197/11 | — | [ ] |
| 11 | [wayland-protocols!561](https://gitlab.freedesktop.org/wayland/wayland-protocols/-/merge_requests/561) | 描述去 `; reviewed and edited by the author`；commit maxcol 76→71 | 683/8 | `71f7797d91`→`7b87ea034b` | [ ] |
| 12 | [iio-sensor-proxy#442](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/442) | 描述 1359→1193；删 `Suggestion:` 方案段，留 `I have not sent a patch.`；披露去 `; edits checked by author` | 1193/9 | — | [ ] |
| 13 | [pipewire#5659](https://gitlab.freedesktop.org/pipewire/pipewire/-/work_items/5659) | 描述 2822→1184；删重复 H1/四级标题/Evidence 表/Proposal 细节（压成选路线的 1 句） | 1184/14 | — | [ ] |

## 2. 未解 / 未证实

- `gtk#8610` 的 `patch-proposal.diff` 附件：API 无法列举 uploads，描述已无链接，**未证实**是否仍挂载；需要用户在网页 issue 侧栏目视确认，若仍在则删附件。
- 改前全文与旧 head sha 保存在两 lane 报告，可逐项回滚（API PUT 恢复旧描述；git 用旧 sha force-push 恢复分支）。
