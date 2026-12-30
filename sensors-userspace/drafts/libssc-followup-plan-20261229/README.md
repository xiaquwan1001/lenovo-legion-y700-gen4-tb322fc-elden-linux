# libssc 后续 MR/issue 规划与去重（2026-12-29）

**[PR #143](https://codeberg.org/DylanVanAssche/libssc/pulls/143) 与 [PR #144](https://codeberg.org/DylanVanAssche/libssc/pulls/144) 均由 Dylan Van Assche 合入**（[评审与合并时间](../../reports/artifacts/iio-415-20261230/codeberg.txt)）。`61d3f467` 是历史实验基线。

A、B 不再投递；C、D 仍为本地备稿。按维护者要求，投稿须由本人复核、亲测、改写措辞，外发前走仓内门禁与用户二次确认。

## 1. 先核对的既有材料与结论

| 材料 | 核对结果 |
|---|---|
| [PR #143 close 追问报告](../../reports/libssc-pr143-close-followup-20261228.md) | 真机 TB322FC：21/21 次 disable 应答 QMI SUCCESS、SSC Response=0，12/12 次 close_sync 返回 TRUE；追加 514 的 3/3 次在 514 后收到两条 130 且 3 秒内 0 新样本，对照每轮 75 条。**12 条 1025 全在 514 之前**；旧回复 “measurements continued” 与原始日志不符，需主动更正。非零 SSC 0x11 只在 mock 复现。 |
| [唯一原线程答复备稿](../libssc-upstream-20261224/pr-143-close-followup-20261228.md) | 针对 comment `30848483` 的唯一回复稿，明确“仅在原线程答一次，不自动 resolve，不同步发 #141”；已含更正段。本目录**不复制、不改写、不新增第二份** #143 线程答复。 |
| [comment 30848483](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30848483) | Dylan 问：disable 时发生错误，libssc 忽略它是否合适？`close()` 是否也应发出错误？核对结果与报告一致：应有条件地报显式 disable 失败，但要区分 QMI 错误、仅在 mock 观察到的 SSC 0x11 遗漏、以及无请求 ID 不能按请求归因的 130；是否另提补丁由维护者在原线程确认，不代答。 |
| [pr-143-review-replies-final.md](../libssc-upstream-20261224/pr-143-review-replies-final.md) | 首轮历史稿，文件开头已标“**请勿发送**”，其中 “measurements continued” 与真机日志不符。**不得复活、不得引用其中措辞或动作项**。 |
| 维护者约束 | issue #141 [comment 30773708](https://codeberg.org/DylanVanAssche/libssc/issues/141#issuecomment-30773708) 要求由人类本人编写与测试；2026-12-27 11:03+01:00 维护者在 issue #141 的后续评论（记录见 [SENT.md](../libssc-upstream-20261224/SENT.md)）指出 LLM 描述过长会让人难以理解。故各草案保持短、测试数字压到 1–2 句，并如实保留 AI 辅助披露；不代签 `Tested-by`/DCO。 |

本地历史备稿（只作历史/证据索引，不删）：[disable 应答旧备忘](../libssc-disable-main-20261228.md)、[重复 close 旧备忘](../libssc-close-retry-20261228.md)、[基于 PR HEAD 的 0x11 实验稿](../libssc-upstream-20261224/libssc-disable-response-20261228.md)（**不要叠加**到独立 PR）。若日后发布，对同一事项只取本目录更新版正文一份，避免出现两个版本。

## 2. 四项分开处理（禁止合并不同问题）

| 项 | 是否值得独立 PR | 建议形态 | 依赖 | 主要未验证 | 草案 |
|---|---|---|---|---|---|
| A. #143 原线程答复 | 不新开项 | [回复与更正](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30871718)已在原线程 | 无 | 不重复回复 | [历史稿](../libssc-upstream-20261224/pr-143-close-followup-20261228.md) |
| B. disable 应答检查 0x11 | [#144](https://codeberg.org/DylanVanAssche/libssc/pulls/144) 已合入 | 独立 PR，回应 [Dylan 的邀请](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30889577) | main `3b90734` → `8a8be30` | 真机非零 0x11 **未证实**（60/60 均为 0）；不能推断 DSP 物理停采 | [回执](pr-disable-response-status.md) |
| C. 重复 close 清 report_id | **是，但先独立 issue 确认语义**，再决定 PR | 独立 issue（含复现/补丁方向问题）；语义确认后再 PR | 与 #143、B 均无代码依赖，但都碰 close 路径，**不要叠在同一个 PR** | 真机非零 disable 拒绝未制造；失败后订阅是否恢复未证实；gyro 仅编译、proximity 未测；`g_clear_signal_handler` 需 GLib 2.62（未验证项目更低下限） | [issue-duplicate-close.md](issue-duplicate-close.md) |
| D. 同步等待忙等（ppoll） | **是**，先独立 issue；改一行是否直接 PR 由维护者定 | 独立 issue，引用候选补丁；关联 #130/#133 | 无；**不混入** #143 message 130，也不当作 proximity 无应答修复 | 跨线程完成、默认主上下文被他人占用、嵌套主循环未验证；不增加超时，固件永不回仍可无限等；设备 93,526→156/3s 属三补丁整包，不能归因一行；**无功耗结论** | [issue-sync-wait-busy-spin.md](issue-sync-wait-busy-spin.md) |

独立性的硬边界：

- A 留在 #143 原线程；B/C/D 都不在 #143 追加评论、不改 #143 正文，B/C/D 互不引用为同一修复，不共享 PR 分支。
- B 不把 0x11 解释成 130 的错误枚举；C 不把第二次 close 变成幂等或自动重试；D 不改超时/错误语义、不声称旧问题复发或修复 proximity 无样本。
- C 的设备证据（72/72）只说明重复 close 的 GLib 诊断与清 ID 效果，不证明真实固件拒绝行为；B 的设备证据只说明真实应答全 0 与进程内注入路径，二者不互相替代。

## 3. 去重与发布门禁

去重快照 `drafts/libssc-upstream-20261224/dedup.json` 是 2026-12-24 为 issue #141 生成的，**不覆盖 B/C/D 关键词，已过期**。任何外发前必须重查 Codeberg 全历史 issue/PR/branch 并更新证据；详细关键词、已知命中排除、门禁清单见 [dedup-and-gate-plan.md](dedup-and-gate-plan.md)。发前须 `upstream-gate check` 与用户二次核对（`send-gate.sh`），本地草案不得作为已授权发送的信号。

## 4. 本目录文件

- [pr-disable-response-status.md](pr-disable-response-status.md) — B，独立 PR 草案（title/body、证据命令、确认边界）
- [issue-duplicate-close.md](issue-duplicate-close.md) — C，独立 issue 草案（先确认重试/重复 close 语义）
- [issue-sync-wait-busy-spin.md](issue-sync-wait-busy-spin.md) — D，独立 issue 草案（同步等待忙等）
- [dedup-and-gate-plan.md](dedup-and-gate-plan.md) — 查重词表、已知 issue/PR 排除、发前门禁与截图/回读要求

所有英文正文均为供本人改写与重测的草稿；AI 辅助如实披露，最终作者身份与措辞由本人决定。
