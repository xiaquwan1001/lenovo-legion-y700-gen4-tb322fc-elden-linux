# SENT —— WCN7861 Bluetooth 成对系列（v1，2026-12-05）

## 批准链

- 用户 2026-12-05「允许前两个外部写」⇒ 本系列（台账 `D11`）获批。
- `scripts/send-approval.sh --request`（`out/mail-20261205/APPROVAL-REQUEST.md`）⇒ 指纹 `f21bb59c501cfef0d3fbbb2ebe9eb17c4416ce5eaa7f6262be6469f98bc9a780`；
  `--approve --by user`（`versions/send-approvals.tsv` approved，20261205T015944Z）。
- preflight `VERDICT: OK`：`reports/artifacts/send-preflight/wcn7861-bt-20261205-20261205T015926Z.txt`。

## 发出

`bash SEND.sh --yes` ⇒ **`Result: 250` × 3**（原文 `logs/sent-20261205T015945Z.txt`）。

| 枚 | Message-ID |
|---|---|
| 0/2 cover | `20261205015945.1695359-1-xiaqinghuan@mail.ustc.edu.cn` |
| 1/2 binding | `20261205015945.1695359-2-xiaqinghuan@mail.ustc.edu.cn` |
| 2/2 driver | `20261205015945.1695359-3-xiaqinghuan@mail.ustc.edu.cn` |

收件人：To = Marcel Holtmann / Luiz Augusto von Dentz / linux-bluetooth；
Cc = Bartosz Golaszewski / Rob Herring / Krzysztof Kozlowski / Conor Dooley / devicetree / linux-arm-msm / linux-kernel。

## 归档复核（2026-12-05T02:05Z 现查）

| 面 | 读数 | 命令 |
|---|---|---|
| vger 分发 | 本箱收到 list copy，带 `X-Mailing-List: <linux-bluetooth.vger.kernel.org>`、`X-Original-To: linux-bluetooth@vger.kernel.org`（INBOX UID 10851） | `mailctl.py show 10851` |
| lore 归档 | **3/3 命中**：raw 6 454 B / 8 705 B / 6 596 B，Subject 与投出件逐字一致 | `scripts/lore-fetch-raw.py all <3 MID> -o /tmp/wcn-lore2`（Anubis PoW 已过） |
| patchwork | `project=linux-bluetooth&q=wcn7861` 仍 **0**（2026-12-05T02:0xZ；patchwork 对 vger 列表有摄取延迟）⇒ 下一轮复查，**不作为「没投出」的判据** | `GET /api/1.2/patches/?project=linux-bluetooth&q=wcn7861` |

## 本轮附带动作（同一授权）

- **新订阅 `linux-bluetooth@vger.kernel.org`**（`+subscribe@vger` → 确认信 UID 10849 → 回 `+confsub-…` → Welcome UID 10850，`2026-12-05T01:56:49Z`）。
  必要性 = `send-preflight` 的 G6 要求该列表在 `versions/mail-subscriptions.tsv` 里 confirmed/not-needed；本仓此前从未订阅（`#815` 同族风险）。
  该行已入台账（evidence = Welcome UID/时间）。**订阅是可逆的**（向 `linux-bluetooth+unsubscribe@vger.kernel.org` 发退订即可）。
