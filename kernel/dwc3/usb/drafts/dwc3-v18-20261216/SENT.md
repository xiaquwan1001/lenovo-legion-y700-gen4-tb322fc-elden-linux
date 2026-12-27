# SENT — dwc3 v18（2026-12-27）

- 系列：`dwc3-v18-20261216`（目录 `kernel/dwc3/usb/drafts/dwc3-v18-20261216/`，4 枚 = cover + 1/3..3/3）
- 发送时间：**2026-12-27T02:00:47Z**（邮件 Date Sun, 27 Dec 2026 10:00:47 +0800；send-gate `send --yes`；4/4 `Result: 250`）
- Message-ID（首/末）：
  - cover：`<20261227020050.679134-1-xiaqinghuan@mail.ustc.edu.cn>`
  - 3/3：`<20261227020050.679134-4-xiaqinghuan@mail.ustc.edu.cn>`
  （2/3/4 号分别为 `-2-`/`-3-`/`-4-`）
- 收件面：To `Thinh.Nguyen@synopsys.com`；Cc `gregkh@linuxfoundation.org,linux-usb@vger.kernel.org,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org,balbi@kernel.org,heikki.krogerus@linux.intel.com`
- 指纹：`a358cb5378476246cd8a031ea2fc6da8a7af1ca3abe9a986b4529ddfab4eadf2`（SEND.conf + 4 枚）
- 发送前整理：`09:5x UTC` 发现重构把 `v18-0001-dt-bindings-usb-add-USB-HS-connector-mux-binding.patch` 拆到 `kernel/dwc3/dts/drafts/dwc3-v18-20261216/`，导致 usb 系列目录仅 3 件；已把 0001 复制回系列目录，重新跑 `send-gate check` 4 件全绿后发送。
- 门与证据：
  - 基线：`--tree /tmp/dwc3-v18-base-20261227 --base ed33571be2468`（gregkh/usb usb-testing）；`send-gate check` 2026-12-27T02:00:38Z `PREFLIGHT_OK`。
  - send-gate receipt：`device/reports/artifacts/send-gate/dwc3-v18-20261216-20261227T020038Z.txt`；
  - preflight receipt：`device/reports/artifacts/send-preflight/dwc3-v18-20261216-20261227T020039Z.txt`；
  - crossgate receipt：`device/reports/artifacts/send-preflight/dwc3-v18-20261216-crossgate-20261227T020039Z.json`；
  - `send-gate request` 2026-12-27T02:00:44Z → `approve --by xuqianhui --note "用户 2026-12-27 会话批准：可以，按照顺序开始，允许今日发送"`（2026-12-27T02:00:46Z）；申请单 `device/out/mail-20261227/APPROVAL-REQUEST.md`；批准台账 `kernel/upstream/versions/send-approvals.tsv`；
  - 频率门：2026-12-27 全部 9 键 clear（devicetree / family:dwc3 / kernel.org / linux-arm-msm / linux-kernel / linux-usb / linux.intel.com / linuxfoundation.org / synopsys.com）；
  - dry-run 日志：`device/reports/artifacts/send-gate/logs/dwc3-v18-20261216-dry-run-20261227T020049Z.txt`；
  - 发送日志：`device/reports/artifacts/send-gate/logs/dwc3-v18-20261216-sent-20261227T020050Z.txt`（4/4 `Result: 250`）；
  - 频率台账：`kernel/upstream/versions/send-log.tsv` 2026-12-27T02:00:47Z 行。
- lore 归档回读：4/4 封 `t.mbox.gz` HTTP 200（`20261227020050.679134-1..4-xiaqinghuan@mail.ustc.edu.cn`；2026-12-27T02:02Z 现查）。
- patchwork：发送后 2 min 现查 `msgid` 查询暂无记录（摄取滞后），后续轮次复查。
- 后续：盯 Thinh Nguyen / Greg KH / linux-usb / sashiko 回信；若收到评审按 thread 逐条回应。
