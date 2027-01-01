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

## 暂缓合入

**2027-01-01 09:35:21 UTC，在 v19 cover 下请求暂缓合入。** 原测试不能证明等待端口接手前旧会话已经结束；[同角色切换](../../../../usb/reports/dwc3-v19-sashiko-20261229.md#L15)可跳过控制器通知。此信只更正测试边界，没有发送后续补丁。

- [实发账](../../../../upstream/versions/send-log.tsv#L106)和[日志摘录](../../../../upstream/reports/artifacts/mail-replies-20270101/delivery.json)：To 1、Cc 10，发送器返回成功。Sent Items 同一 MID，正文与定稿一致。
- Message-ID：[179879612125.2089501.12681367444182852555@mail.ustc.edu.cn](https://lore.kernel.org/linux-usb/179879612125.2089501.12681367444182852555@mail.ustc.edu.cn/)。列表原文 4/4：[linux-usb](https://lore.kernel.org/linux-usb/179879612125.2089501.12681367444182852555@mail.ustc.edu.cn/raw)、[devicetree](https://lore.kernel.org/linux-devicetree/179879612125.2089501.12681367444182852555@mail.ustc.edu.cn/raw)、[linux-arm-msm](https://lore.kernel.org/linux-arm-msm/179879612125.2089501.12681367444182852555@mail.ustc.edu.cn/raw)、[LKML](https://lore.kernel.org/lkml/179879612125.2089501.12681367444182852555@mail.ustc.edu.cn/raw)。[全线程](https://lore.kernel.org/all/179879612125.2089501.12681367444182852555@mail.ustc.edu.cn/t.mbox.gz)按 MID 去重 7 → 8，仅新增此信。
- [Patchwork 原 cover 的评论](https://patchwork.kernel.org/api/1.2/covers/14191246/comments/)：09:39 UTC 回读评论 26500360，MID 及正文一致。
