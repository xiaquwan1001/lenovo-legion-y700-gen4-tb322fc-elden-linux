# DWC3 v19 投递记录 · 2026-12-29

**4/4 封 SMTP `250`，4/4 封在 linux-usb 归档回读。** 北京时间 11:29，`send-gate.sh send --yes` 执行一次。[发送日志](../../../../../device/reports/artifacts/send-gate/logs/dwc3-v19-20261229-sent-20261229T032908Z.txt)与[发送台账](../../../../upstream/versions/send-log.tsv#L101)对应同一批 `dwc3-v19-20261229`。

| 邮件 | lore.kernel.org（Message-ID） | SMTP |
|---|---|---|
| 0/3 · cover | [20261229032908.1239380-1-xiaqinghuan@mail.ustc.edu.cn](https://lore.kernel.org/linux-usb/20261229032908.1239380-1-xiaqinghuan@mail.ustc.edu.cn/) | 250 |
| 1/3 · DT binding | [20261229032908.1239380-2-xiaqinghuan@mail.ustc.edu.cn](https://lore.kernel.org/linux-usb/20261229032908.1239380-2-xiaqinghuan@mail.ustc.edu.cn/) | 250 |
| 2/3 · role switch lookup | [20261229032908.1239380-3-xiaqinghuan@mail.ustc.edu.cn](https://lore.kernel.org/linux-usb/20261229032908.1239380-3-xiaqinghuan@mail.ustc.edu.cn/) | 250 |
| 3/3 · mux driver | [20261229032908.1239380-4-xiaqinghuan@mail.ustc.edu.cn](https://lore.kernel.org/linux-usb/20261229032908.1239380-4-xiaqinghuan@mail.ustc.edu.cn/) | 250 |

- [预检](../../../../../device/reports/artifacts/send-gate/dwc3-v19-20261229-20261229T031413Z.txt) `PREFLIGHT_OK`；[用户核对单](../../../../../device/out/mail-20261229/APPROVAL-REQUEST.md)与[批准台账](../../../../upstream/versions/send-approvals.tsv#L43)指纹一致：`fc874e8237aa78e78fdba41a485779ec67c279749f27dd1c01733133812182e9`。
- 逐封核对 `RCPT TO` 和 To/Cc，与 [SEND.conf](SEND.conf) 一致（Thinh Nguyen + 10 个抄送地址）。三封补丁的 `In-Reply-To` 均为 cover。
- 03:31 UTC 用 [lore-fetch-raw.py](../../../../upstream/scripts/lore-fetch-raw.py) 完成[原文回读](../../../../../device/out/mail-20261229/dwc3-v19-lore/)；4 封 `List-ID` 均为 `linux-usb.vger.kernel.org`，Message-ID、标题、线程关系与日志一致。解码后仅忽略末尾换行，正文及补丁内容与核对稿一致。首次回读有 HTTP 404，仅重查归档，未重发。
