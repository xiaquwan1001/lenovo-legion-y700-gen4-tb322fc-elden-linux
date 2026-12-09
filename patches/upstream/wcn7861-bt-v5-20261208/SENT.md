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
