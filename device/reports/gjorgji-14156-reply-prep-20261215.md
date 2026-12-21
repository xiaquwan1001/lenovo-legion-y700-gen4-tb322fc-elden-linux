# Gjorgji seq 14156 回信备料 + r112 发信排期（2026-12-15）

## §0 Gjorgji 来信（seq 14156）

- 来信：`"Gjorgji Rosikopulos (Consultant)" <gjorgji.rosikopulos@oss.qualcomm.com>`，2026-12-15T11:30:19Z，`<6162175d-97c9-4655-b404-0467daae7fdf@oss.qualcomm.com>`，In-Reply-To 我方 12-15T09:49Z 回信；原件 `out/mail-r112-gjorgji-20261215/incoming-14156.eml`。
- 内容两点：① 纠正我方：`v4l2_subdev_enable_streams_api` 只门控 userspace 设置 stream routing 的 ioctl，驱动内部 `v4l2_subdev_enable_streams()` 不查该 flag；② “I am really not comfortable discussing with LLMS. So please check your statements.”
- 处理：需回一封极短更正（纠正公开错误论断 + 不再展开）；按 §7 回信非补丁审批闸，只受回复日额（3 封/日）与文风门约束。草稿 `out/mail-r112-gjorgji-20261215/reply-gjorgji-14156.txt`（To/Cc = 来信原样 8 人；自有 5 行、纯 ASCII、AI 披露保留在末尾样板）。
- 门（2026-12-15T12:0xZ 跑）：`msg-style-check.py --reply` **GREEN**（自有 5 行 / 引用 3 行）；`mail-style-audit.py --thread incoming-14156.eml` **GREEN**（强锚点 4 / 附和 0 / 感谢 0 / 过程表态 0）；`send/rate.py --check --date 2026-12-16 … --series reply-gjorgji-14156` **rc=0**。
- 2026-12-15 当日 `send/rate.py` 拒发（reply 日额已 3/3：04:26 reply-vijay / 05:51 reply-krzk / 09:49 reply-gjorgji）。
- **2026-12-15 晚用户裁定：Gjorgji 邮件已交 peer 处理并标记为已经回复，不再排期/不再带它**（B30 结项 done；仓内草稿 `out/mail-r112-gjorgji-20261215/` 仅备查，不得实发）。

## §1 r112 排期（12-16 起 4 件争 4 个可用日 12-16/17/18/23）

| UTC 日 | 件 | 说明 |
|---|---|---|
| **2026-12-16** | **camss v3 单补丁 1/1**（B28）+ reply-luiz（B26）；~~reply-gjorgji~~ 已移交 peer（不排） | camss 最早窗口 2026-12-16T00:44:42Z；preflight 全绿、仅频率闸红（`reports/camss-v3-1of1-20261215.md`）；reply 不占列表/日键（rate --date 12-16 rc=0） |
| **2026-12-17** | **wcn7861-bt v6**（B27） | 最早 2026-12-17T00:43:21Z；与 ping-08 撞 kernel.org/lkml ⇒ ping-08 顺延 |
| **2026-12-18** | **ping-04-dwc3-v17**（B25/H16） | 12-16 → 12-18（原与 camss 撞三键） |
| **2026-12-19** | ping-01-a2-battmgr（不变） | |
| **2026-12-20/21/22** | aw88461 v2 / elden-dts v13 / q6apm（不变） | |
| **2026-12-23** | **ping-08-pstore-v1-ping2**（H13） | 12-17 → 12-23（原与 wcn v6 撞两键） |

落盘：`out/mail-20261209/CALENDAR.tsv`（两行日期改 + 尾注 r112 块）、`.pi/pending/ledger.jsonl`（B25/B27/B28 note 更新 + 新增 B30）、`TASKS/HUMAN.md`（H13/H16 行日期订正）。12-16 00:45Z 起按台账 `send-gate check → request → approve → dry-run → send` 执行；发前重跑所有门并复看线程。
