# SENT —— elden 板 DTS v14（v13 的 v2，已投）

> 2026-12-28 00:00:05Z 实发（跨过 UTC 日界后由 `send-gate.sh send --yes` 投出；12-27 UTC 已由 dwc3 v18 占用频率键）。
> 频率门：同系列族两版间隔 ≥2 天 ⇒ 最早可投 **2026-12-23 08:13:50Z** 之后（v13 实发 2026-12-21 08:13:50Z）。
> pitfall 口径：`kernel/dts/pitfalls/sessions/951-板级使能必须写板级firmware-name-共享rootfs.md`（索引 #951）。

## 已发件

| 枚 | Subject | Message-ID | Result |
|---|---|---|---|
| 1/1 | `[PATCH v2] arm64: dts: qcom: sm8750-lenovo-elden: enable iris video codec` | `<20261228000005.397233-1-xiaqinghuan@mail.ustc.edu.cn>` | `Result: 250` |

- 基线 / base-commit：`ca0eb21c2777`（qcom for-next，v10 `2/2` 的 applied 件）
- To：`andersson@kernel.org, konradybcio@kernel.org`
- Cc：`robh@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org, devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, abelvesa@kernel.org`
- 发送日志：`device/reports/artifacts/send-gate/logs/elden-dts-v14-20261221-sent-20261228T000005Z.txt`
- preflight / receipt：`device/reports/artifacts/send-gate/elden-dts-v14-20261221-20261228T000003Z.txt`
- 频率台账：`kernel/upstream/versions/send-log.tsv` 2026-12-28T00:00:05Z 行
- 前代 v13（已发，历史）：`[PATCH 1/1]` MID `<20261221081350.822168-1-xiaqinghuan@mail.ustc.edu.cn>`，日志 `device/reports/artifacts/send-gate/logs/elden-dts-v13-20261209-sent-20261221T081350Z.txt`

## 批准链（投出前齐全）

| 项 | 读数 |
|---|---|
| `send-gate.sh request` 时间 + 指纹 | 20261227T070615Z / `6a809508e458d58fec03c99e63c850882b0f2a3b37a25e1f9f17f35f810cbf53` |
| 用户批准（原话） | `--by user` / 20261227T070615Z / 用户 2026-12-27 授权后续投递（定档 2026-12-28）；2026-12-28「可以，直接发送」 |
| `send-gate.sh status` | `approved`，当前指纹 = 台账指纹 |
| `send-gate.sh check`（当天重跑） | `20261228T000003Z` / `VERDICT: OK`；`--base ca0eb21c2777`；receipt `device/reports/artifacts/send-gate/elden-dts-v14-20261221-20261228T000003Z.txt` |
| `send-rate`（判定日 2026-12-28） | clear（5 键） |

## 发出后复核（待填 / 待复核）

| 项 | 读数 | 判据 |
|---|---|---|
| lore 归档 | ✓ 已复核：`lore-fetch-raw.py all 20261228000005.397233-1-xiaqinghuan@mail.ustc.edu.cn` 取回 1 封 6,067 B，Subject 逐字相符 | `t.mbox.gz` 状态码（页面状态码不作判据） |
| 邮件认证 spf/dkim/dmarc | ✓ `dmarc=pass header.from=mail.ustc.edu.cn`（ARC-Authentication-Results） | lore mbox 头 `ARC-Authentication-Results` |
| patchwork 系列/patch 状态 | ✓ 已复核（2026-12-31 UTC）：系列 `1254961` 收到 1/1，patch `15129269` state `new`、`archived=false`、`commit_ref=null`、checks 空 | `api/1.2/patches/?project=92&q=elden` + `api/1.2/series/1254961/` |
| 机器人回复（sashiko 等） | ✓ 已复核（2026-12-31 UTC）：lore 线程 `t.mbox.gz` 仅 1 封（我方原件，无回帖/无机器人评审）；INBOX 无本 MID 回复，无需登记 `bot-review-handled.tsv` | `lore /all/<MID>/t.mbox.gz` + INBOX + `versions/bot-review-handled.tsv` 登记 |
| 频率台账 | ✓ 已记 2026-12-28T00:00:05Z 行（`send-gate send` 自动 record） | `versions/send-log.tsv` 新增 1 行 |
| SSOT 更新 | 分仓后 TASKS 已移出仓库；SENT.md 已回填 | 本文件 |

## 2026-12-21 审阅意见（Konrad + sashiko）

- Konrad（`<01b59b62-1dbd-4a51-9b7e-0e3e4f13204a@oss.qualcomm.com>`，回复 `<20261221081350.822168-1-xiaqinghuan@mail.ustc.edu.cn>`）：
  1. `firmware-name` override 是必需的（共享 rootfs 跨多设备）；看别的 board DTS。
  2. 问 GMU 那段与 patch 有何关系（= 无关，删）。
- sashiko（`<sashiko-outbox-281211@kernel.org>`）：同两条（Medium firmware-name / Low GMU 段），无其他 finding。

## 本版（v14）改动

- 2026-12-21 用户指示：允许进入发信列表（CALENDAR 2026-12-28 行）；当日 request 因频率门拒未写 approvals 台账。

- `&iris` 增 `firmware-name = "qcom/sm8750/LENOVO/elden/vpu35_4v.mbn";`（板级命名同本板参考 DTS 的
  `qcom/sm8750/LENOVO/elden/` 前缀与 x1e80100 Lenovo 板 `LENOVO/<model>/` 口径；文件名为厂商签名件原名）。
- commit message 删 GMU 段，改为 firmware-name 说明。
