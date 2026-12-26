# SENT — aw88461 v4 delta（单枚增量，2026-12-24）

- 系列：`aw88461-followup-v4-20261224`（目录 `kernel/aw88461/audio/drafts/aw88461-v4-delta-20261224/`，1 枚，无 cover）
- 发送时间：**2026-12-24T04:41:29Z**（Date 12:41:29 +0800；send-gate `send --yes`；1/1 `Result: 250`）
- Message-ID：`<20261224044129.2437022-1-xiaqinghuan@mail.ustc.edu.cn>`
- 收件面：To `broonie@kernel.org`；Cc `marco_giunta@outlook.it,lgirdwood@gmail.com,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,perex@perex.cz,tiwai@suse.com,linux-sound@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org`
- 指纹：`0fa621d519bb2dc3e86a33e50703397c3041076a1b1fea9238a56e3c2267a2ab`（SEND.conf + patch）
- 门与证据：
  - `send-gate check --tree kernel/cache/trees/active/aw88461-v3-20261221 --base bce179b6acdc`：PREFLIGHT_OK；receipt `device/reports/artifacts/send-gate/aw88461-v4-delta-20261224-20261224T044121Z.txt`；preflight receipt `device/reports/artifacts/send-preflight/aw88461-v4-delta-20261224-20261224T044121Z.txt`（G1/G2/G3/G5/G6/G9/G10/G11 已跑；G9/G11 仅 warn，G10 绿）。
  - `send-gate request` → `approve --by xuqianhui --note "用户 2026-12-24 会话批准：aw88461 v4 增量 1 枚可以发"`；申请单 `device/out/mail-20261224/APPROVAL-REQUEST.md`；批准台账 `kernel/upstream/versions/send-approvals.tsv`。
  - 频率门：`family:aw88461-followup` 与 `linux-sound@vger.kernel.org` 节奏窗口未到（v2 12-20、v3 12-22）；按用户 2026-12-24 明确指令以 `--override-reason` 放行并记入 `kernel/upstream/versions/send-log-overrides.tsv`（审计）。
  - dry-run 日志：`device/reports/artifacts/send-gate/logs/aw88461-v4-delta-20261224-dry-run-20261224T044129Z.txt`；发送日志：`device/reports/artifacts/send-gate/logs/aw88461-v4-delta-20261224-sent-20261224T044129Z.txt`。
  - lore 回读：`https://lore.kernel.org/all/20261224044129.2437022-1-xiaqinghuan@mail.ustc.edu.cn/`（t.mbox.gz HTTP 200；发件 12:41:51 UTC 进档）。
  - 频率台账：`kernel/upstream/versions/send-log.tsv` 2026-12-24T04:41:29Z 行。
- 其它：原 v4 整包 `kernel/audio/drafts/aw88461-v4-20261223/` 已按用户 2026-12-24 指示删除（作废件不再保留）；无 RSTN 板的 aw88461 路线整条删除、不计为待办。
