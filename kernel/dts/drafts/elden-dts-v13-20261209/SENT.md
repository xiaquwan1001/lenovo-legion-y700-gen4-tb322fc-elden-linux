# SENT —— elden 板 DTS v13（投出日 **2026-12-21**，已实发）

> 2026-12-09 备件轮留空，2026-12-21 投出后按 `device/reports/artifacts/send-gate/logs/elden-dts-v13-20261209-sent-20261221T081350Z.txt` 的
> **原始 stdout** 回填（真 MID 只认 `--send` 的 stdout）。
> **Subject 版本号（2026-12-09 用户裁定）**：内容首次公开 ⇒ `[PATCH 1/1]`；`v13` 只作本地代次/目录名。
> 门禁读数 = `kernel/dts/reports/elden-dts-v13-send-r68-20261209.md`；投出日 check = `device/reports/artifacts/send-gate/elden-dts-v13-20261209-20261221T081321Z.txt`。

## 已发件

| 枚 | Subject | Message-ID | Result |
|---|---|---|---|
| 1/1 | `[PATCH 1/1] arm64: dts: qcom: sm8750-lenovo-elden: enable iris video codec` | `<20261221081350.822168-1-xiaqinghuan@mail.ustc.edu.cn>` | `Result: 250` |

- 基线 / base-commit：`ca0eb21c2777`（qcom for-next，v10 `2/2` 的 applied 件）
- To：`andersson@kernel.org, konradybcio@kernel.org`
- Cc：`robh@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org, devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, abelvesa@kernel.org`
- 发送日志：`device/reports/artifacts/send-gate/logs/elden-dts-v13-20261209-sent-20261221T081350Z.txt`

## 批准链（投出前齐全）

| 项 | 读数 |
|---|---|
| `send-gate.sh request` 时间 + 指纹 | 20261221T081326Z / `9574d72fcc7f4b9f30337c8152f31bb06173118d328c93227d88843fb9eab464` |
| 用户批准（原话） | `--by user` / 20261221T081338Z / 用户 2026-12-21「今日邮件可以发送」 |
| `send-gate.sh status` | `approved`，当前指纹 = 台账指纹 |
| `send-preflight.sh`（当天重跑） | `device/reports/artifacts/send-gate/elden-dts-v13-20261209-20261221T081321Z.txt` / `VERDICT: OK`；`--base ca0eb21c2777` |
| `send-rate.py --check --date 2026-12-21` | rc=0（5 键 clear） |

## 发出后复核（待填 / 待复核）

| 项 | 读数 | 判据 |
|---|---|---|
| lore 归档 | ✓ 已复核：`lore-fetch-raw.py all 20261221081350.822168-1-xiaqinghuan@mail.ustc.edu.cn` 取回 1 封 6,215 B，Subject 逐字相符 | `t.mbox.gz` 状态码（页面状态码不作判据） |
| 邮件认证 spf/dkim/dmarc | ✓ `ARC-Authentication-Results`: dmarc=pass / spf=pass / dkim=pass（header.from=mail.ustc.edu.cn） | lore mbox 头 `ARC-Authentication-Results` |
| patchwork 系列/patch 状态 | 待复核 | `api/1.2/patches/?project=92&q=elden` |
| 机器人回复（sashiko 等） | 待观察（INBOX） | INBOX + `versions/bot-review-handled.tsv` 登记 |
| 频率台账 | ✓ 已记 2026-12-21T08:13:50Z 行（`send-rate.py --record`） | `versions/send-log.tsv` 新增 1 行 |
| SSOT 更新 | 分仓后 TASKS 已移出仓库；需写 `kernel/dts/reports/` 报告 | `TASKS/UPSTREAM.md` §7 M3-DTS 行 |
