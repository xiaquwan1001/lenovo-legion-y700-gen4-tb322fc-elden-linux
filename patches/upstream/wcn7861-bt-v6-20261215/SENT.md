# SENT — wcn7861-bt v6 单补丁（2026-12-17，B27）

## 2026-12-17T00:45:29Z 实发（唯一入口 `scripts/send-gate.sh`）

- **命令序列**：
  - `bash scripts/send-gate.sh check --series patches/upstream/wcn7861-bt-v6-20261215 --tree ~/elden-cache/trees/active/send-preflight-apply-t86-7.4-rc5 --base fe6ff8d5d675c`
    ⇒ `PREFLIGHT_OK`，receipt `reports/artifacts/send-gate/wcn7861-bt-v6-20261215-20261217T004512Z.txt`（G1/G2/G3/G5/G6 绿；G8 12-17 频率/族/列表门全 clear，`linux-bluetooth@` 窗口 1/2）
  - `request` ⇒ `out/mail-20261217/APPROVAL-REQUEST.md`（内容指纹 `ea5f17ae801d3905860f4b841548b7befe8a6554ff07f0d4a26e2119b8629d4a`）
  - `approve --by user --note "用户 2026-12-15：可以备料，准备完成再发"` ⇒ approved（2026-12-17T00:45:24Z，指纹一致）
  - `send --dry-run` ⇒ 12 RCPT / Subject 通过（日志 `reports/artifacts/send-gate/logs/wcn7861-bt-v6-20261215-dry-run-20261217T004526Z.txt`）
  - `send --yes` ⇒ **1/1 `Result: 250`**
- **实发读数**：时刻 `2026-12-17T00:45:29Z`，MID `<20261217004529.1011194-1-xiaqinghuan@mail.ustc.edu.cn>`；
  日志 `reports/artifacts/send-gate/logs/wcn7861-bt-v6-20261215-sent-20261217T004529Z.txt`；
  Subject `[PATCH v6] Bluetooth: dt-bindings: qcom,wcn7850-bt: add WCN7861 fallback`。
- **收件面**：To 3（marcel@holtmann.org、luiz.dentz@gmail.com、linux-bluetooth@vger.kernel.org）；
  Cc 9（brgl/robh/krzk+dt/conor+dt、quic_bgodavar、quic_rjliao、devicetree@、linux-arm-msm@、linux-kernel@）=
  12 RCPT（SEND.conf 原样）。
- **频率台账**：`send-gate.sh` 自动 `record` 已记 `versions/send-log.tsv`（`2026-12-17T00:45:29Z wcn7861-bt-v6-20261215 n_msg=1`，9 键）。
- **lore 归档**：**已回读确认**（2026-12-17T01:40Z，网络恢复后 `python3 scripts/mailctl.py lore-search "20261217004529.1011194"` rc=0）：
  归档页 `https://lore.kernel.org/all/20261217004529.1011194-1-xiaqinghuan@mail.ustc.edu.cn/`（2026-12-17T00:45:43Z）。
- **Sashiko 复评**：2026-12-17T00:55:07Z 回帖 `<sashiko-outbox-274290@kernel.org>`，1 条 `[Medium]`
  （fake fallback with mandatory firmware-name），论点为 v5 复评 `<sashiko-outbox-269725@kernel.org>` 同题，
  v6 commit message 已按 `reports/wcn-bot-v5-triage-20261215.md` 逐条反驳（两枚 firmware-name 由 `30209aeff75f`
  支持、QCA6698/`86029c6025292` 先例、主线无 WCN7861 driver 默认名）⇒ **无需再出 v7**，等维护者裁。
- **同日冲突说明**：12-17 UTC 名额已由本件占用（B27 / r112 裁定 12-17 独占；H58 亦写 12-17 被 wcn v6 独占、最早 12-18）。
  `patches/upstream/elden-dts-boot-draft-20261216/` 与 `out/mail-20261216/reply-konrad-elden-dts/`（另一会话草稿/批准件）
  不能在 12-17 同日再发（devicetree/arm-msm/kernel 键已占），最早 12-18 重跑 check 后再议。
