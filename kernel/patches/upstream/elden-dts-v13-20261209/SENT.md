# SENT —— elden 板 DTS v13（计划投递日 2026-12-21；**本文件在投出前保持留空状态**）

> 本轮（第六十八轮 2026-12-09）只备件、不实发 ⇒ 以下所有栏位待投出当天按 `logs/sent-*.txt` 的
> **原始 stdout** 回填，不许猜 MID（PITFALLS：真 MID 只认 `--send` 的 stdout）。
> **Subject 版本号（2026-12-09 用户裁定）**：内容首次公开 ⇒ `[PATCH 1/1]`；`v13` 只作本地代次/目录名。
> 五步 runbook = `README.md` §5；门禁读数 = `reports/elden-dts-v13-send-r68-20261209.md`。

## 待发件

| 枚 | Subject | Message-ID（待填） | Result |
|---|---|---|---|
| 1/1 | `[PATCH 1/1] arm64: dts: qcom: sm8750-lenovo-elden: enable iris video codec` | （待填） | （待填 `Result: 250`） |

- 基线 / base-commit：`ca0eb21c2777`（qcom for-next，v10 `2/2` 的 applied 件）
- To：`andersson@kernel.org, konradybcio@kernel.org`
- Cc：`robh@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org, devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, abelvesa@kernel.org`
- 发送日志（待填）：`logs/sent-v13-0001-iris-okay-<UTC>.txt`

## 批准链（投出前必须齐全，缺一即不发）

| 项 | 读数 | 待填/待跑 |
|---|---|---|
| `send-approval.sh --request` 时间 + 指纹 | （待填） | 12-21 当天（本轮 **不跑**） |
| 用户 `--approve --by` + 原话 | （待填） | 用户核对申请单后 |
| `send-approval.sh --status` | （待填 `approved`） | — |
| `send-preflight.sh`（当天重跑，receipt < 24 h） | （待填 receipt 路径 + VERDICT） | 须 `--base ca0eb21c2777` |
| `send-rate.py --check --date <投递日>` | r68 预演：rc=0（键位见 r68 报告） | 投递日当场复跑 |

## 发出后复核（待填）

| 项 | 读数（待填） | 判据 |
|---|---|---|
| lore 归档 | | `t.mbox.gz` 状态码（页面状态码不作判据） |
| 邮件认证 spf/dkim/dmarc | | lore mbox 头 `ARC-Authentication-Results` |
| patchwork 系列/patch 状态 | | `api/1.2/patches/?project=92&q=elden` |
| 机器人回复（sashiko 等） | | INBOX + `versions/bot-review-handled.tsv` 登记 |
| 频率台账 | | `versions/send-log.tsv` 新增 1 行（`send-rate.py --record`） |
| SSOT 更新 | | `TASKS/UPSTREAM.md` §7 M3-DTS 行、`TASKS/NEXT.md` 指针 |
