# SENT — wcn7861-bt v5 系列目录的投递/回信记录

## 2026-12-09 回 Loic Poulain（v4 `2/2` inline 提问的答复，代办 = 台账 B19 / HUMAN H21）

- **正文**：`out/mail-20261209/reply-loic/reply.txt`（= 本目录 `reply-loic.txt` 同字节副本，sha256 见审批指纹）；纯 ASCII、15 行 / 794 B。
- **发送时刻**：`2026-12-09T03:23:58Z`（`send-mail-ustc.py --send`，日志 `out/mail-20261209/reply-loic/sent-20261209.txt`）
- **Message-ID**：`<179678663006.2882865.11928220831810406634@mail.ustc.edu.cn>`
- **收件面**：To `loic.poulain@oss.qualcomm.com`；Cc `marcel@holtmann.org`、`luiz.dentz@gmail.com`、`linux-bluetooth@vger.kernel.org`、`brgl@kernel.org`、`robh@kernel.org`、`krzk+dt@kernel.org`、`conor+dt@kernel.org`、`devicetree@vger.kernel.org`、`linux-arm-msm@vger.kernel.org`、`linux-kernel@vger.kernel.org`（共 11）
- **In-Reply-To**：`<CAFEp6-20w7jL2tsL26Z9712vHJoWeCMZMB44PZBbJ2Zu_=pTyQ@mail.gmail.com>`（Loic 2026-12-08T11:22:04Z 那封，seq 11475/11476）
- **审批**：`send-approval --status` = approved（指纹绑定正文 sha256，`--by user`，note = 会话内 2026-12-08「放行」）
- **风格门**：`msg-style-check --reply` = **WARN**（R7 自有正文 13 行 > 12；R8 以问候开场）。按 `.pi/AGENT-OPS.md` §7 口径 WARN 只记不拦；**未改正文**（改一字即审批指纹失效，而用户 2026-12-09 已裁决「对方主动问了 ⇒ 现在就发」）。下次回同类信去掉 `Hi <名>,` 开场、压到 ≤12 行。
- **频率门**：当日 `send-rate --check` 命中 **2 个满键**（`linux-arm-msm@vger.kernel.org`、`oss.qualcomm.com`，均来自 01:55:42Z 的 `linux-firmware-sm8750-tplg`），按用户裁决**改道放行**，理由与改道记录 = `versions/send-log-overrides.tsv`（append-only）。
- **台账**：`send-rate --record` 已记（`2026-12-09T03:23:58Z  reply-loic`），键 = 8 个列表/域。
- **lore 归档**：**已在档** —— `https://lore.kernel.org/all/179678663006.2882865.11928220831810406634@mail.ustc.edu.cn/`（lore 记 `2026-12-09T03:24:00Z`，与 Loic 12-08T11:22:05Z 那封同线程）；复核命令 = `python3 scripts/mailctl.py lore-search "Re: [PATCH 2/2] Bluetooth: hci_qca: add WCN7861"`。

## 2026-12-15 v5 单补丁实发（B17 / H19；唯一入口 `scripts/send-gate.sh`）

- **命令序列**：`send-gate.sh check --series patches/upstream/wcn7861-bt-v5-20261208`（`PREFLIGHT_OK`，receipt `reports/artifacts/send-gate/wcn7861-bt-v5-20261208-20261215T004255Z.txt`；G8 12-14 红、12-15 UTC 转绿）→ `request`（申请单 `out/mail-20261215/APPROVAL-REQUEST.md`）→ `approve --by user --note "用户 2026-12-13 放行「12-15 wcn7861-bt-v5 可以发」（H19/B17；r92 二次放行）"`（指纹 `209a5e4bdf77509309d2c29f4a02365d56eca3bce39f870a881f3344854f84bd`）→ `send --dry-run`（13 RCPT / Subject 通过）→ `send --yes`。
- **实发读数**：**1/1 `Result: 250`**，时刻 `2026-12-15T00:43:21Z`，MID `<20261215004321.1557673-1-xiaqinghuan@mail.ustc.edu.cn>`；日志 `reports/artifacts/send-gate/logs/wcn7861-bt-v5-20261208-sent-20261215T004321Z.txt`。
- **收件面**：To 3（marcel@holtmann.org、luiz.dentz@gmail.com、linux-bluetooth@vger.kernel.org）；Cc 9（brgl/robh/krzk+dt/conor+dt、quic_bgodavar、quic_rjliao、devicetree@、linux-arm-msm@、linux-kernel@）= 12 RCPT（`SEND.conf` 原样，未改一字）。
- **频率台账**：`send-gate.sh` 自动 `record` 已记 `versions/send-log.tsv`（`2026-12-15T00:43:21Z wcn7861-bt-v5-20261208 n_msg=1`，9 键）。
- **lore 归档**：**已在档** `2026-12-15T00:43:42Z` —— `https://lore.kernel.org/all/20261215004321.1557673-1-xiaqinghuan@mail.ustc.edu.cn/`（`mailctl.py lore-search "20261215004321.1557673"` 命中）。
- **余项**：`reply-luiz.txt` 按 v4 线程单独回复（`In-Reply-To <CABBYNZKHtV2cmnQLw=JUZQf9FVt2d3sBQp79J3kcxBja3RP2Ow@mail.gmail.com>`，narrow Cc = gmail.com + linux-bluetooth@），排 **2026-12-16**（台账 B26；`reports/wcn7861-bt-v5-prep-20261208.md` §5.2 P1）。
