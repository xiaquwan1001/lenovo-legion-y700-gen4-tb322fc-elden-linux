# aw88461 v3 实发记录（2026-12-22）

- 系列：`aw88461-followup-v3-20261221`（目录 `kernel/aw88461/audio/drafts/aw88461-v3-20261221/`，cover + 11 枚 = 12 封）
- 发送时间：**2026-12-22T12:32:13Z**（邮件 Date 20:32:02 +0800；send-gate `send --yes`；12/12 `Result: 250`）
- Message-ID（首/末）：
  - cover：`<20261222123213.1311302-1-xiaqinghuan@mail.ustc.edu.cn>`
  - 11/11：`<20261222123213.1311302-12-xiaqinghuan@mail.ustc.edu.cn>`
- 收件面：To `broonie@kernel.org`；Cc `marco_giunta@outlook.it,lgirdwood@gmail.com,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,perex@perex.cz,tiwai@suse.com,linux-sound@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org`（11 人/列表）
- 相对 v2 的关键修正：0001 按 Krzysztof Kozlowski 2026-12-22 评审恢复 `awinic,sync-flag: false`（不再以「driver capability」为由放行），仍保留 `reset-gpios`/`firmware-name` 可选与 `dvdd-supply` 修正；0003/0006/0007 按 3 封 sashiko 评审整改。
- 门：
  - upstream-gate（series）：`--profile y700-kernel` rc=0（FAIL=0 WARN=1）；crossgate receipt `device/reports/artifacts/send-preflight/aw88461-v3-20261221-crossgate-20261222T123144Z.json`
  - `send-gate.sh check`（2026-12-22T12:31:44Z）`PREFLIGHT_OK`；receipt `device/reports/artifacts/send-gate/aw88461-v3-20261221-20261222T123144Z.txt`
  - 基线代理树：`~/elden-cache/src/sound-for-7.5-f8943fa` @ `f8943fa8851c`（干净；preflight 真 apply）
  - rate：`--date 2026-12-22` 9 键 clear（`linux-sound` 窗口 1/2）
  - approval：`versions/send-approvals.tsv` approved by xuqianhui（指纹 `5f233db1…3056e`，用户 2026-12-22 会话「可以，我们修改以后可以发送。今日可发」）
  - dry-run：`device/reports/artifacts/send-gate/logs/aw88461-v3-20261221-dry-run-20261222T123208Z.txt`
  - send 日志：`device/reports/artifacts/send-gate/logs/aw88461-v3-20261221-sent-20261222T123213Z.txt`
  - record：`versions/send-log.tsv` 2026-12-22T12:32:02Z
- lore 归档回读：**12/12 封在档**（`mailctl.py lore-search "aw88461 v3"` 命中 cover+11，MID 与 send 日志逐字同）；patchwork 未复核（lore 为第一判据）。

## Krzysztof 回信（2026-12-22）

- 收：2026-12-22T08:37:15Z，seq 16445，MID `<20261222-gay-tarsier-of-effort-6d988b@quoll>`；认可删 `reset-gpios`/`firmware-name` 必填，质疑 `awinic,sync-flag` 放行理由。
- 发：2026-12-22T12:32:57Z，MID `<179794277741.1339814.2491305399970651067@mail.ustc.edu.cn>`，To krzk@kernel.org + Cc 11（thread 原名单）；正文 17 行（自有 11 行）/726 B/纯 ASCII。
- 草稿：`reply-krzk-20261222.txt`（body-only gate 输入 `logs/reply-krzk-20261222.body.txt`）。
- 门：`msg-style-check --reply` GREEN；`mail-style-audit --thread` GREEN（锚点强 6）；`upstream-gate check --kind reply` rc=0（FAIL=0 WARN=4 SKIP=3）；`send-mail-ustc.py --send` rc=0。
- lore 归档：2026-12-22T12:33:03Z 命中（`https://lore.kernel.org/all/179794277741.1339814.2491305399970651067@mail.ustc.edu.cn/`）。
- 台账：`versions/send-log.tsv` +1 行 `reply-krzk-aw88461-20261222` @ 2026-12-22T12:32:57Z（reply 类别，不占 series 额度）。
- 再收：2026-12-22T15:09:30Z，seq 16516，MID `<7228ccc9-9009-47d7-a297-372f0369dcd4@kernel.org>`；引我方回信首行 `*** AI-assistance disclosure ***` 后回复「So I am not talking with human. All your patches will be marked accordingly.」。处置：**不再主动回信**（技术点已在 16445 与 v3 0001 收束；继续回信无技术增益）。

## 后续/未做

- sashiko 评审 284290/284294（v3 发送后 2026-12-22T12:43/12:44Z 两封）记录见 `upstream/versions/upstream-watch.tsv:13` 与 `kernel/aw88461/audio/drafts/aw88461-v4-delta-20261224/README.md`（原 v4 整包 2026-12-24 已按用户指示删除）。

- [x] 本地 `lts-74` 已补 `573185765`（elden 0019.1）：在 `awinic,aw88395.yaml` 恢复 `awinic,sync-flag: false` 约束，与已发 v3 0001 对齐（只改 binding；本机 DTS 无 sync-flag，DTS 不变）；补丁 `kernel/dts/patches/local/dts-audit-20261222/0002-elden-0019.1-dts-bindings-restore-AW88461-sync-flag.patch`；门：`dt_binding_check` rc=0，`dt-validate` 对带 `awinic,sync-flag` 的 aw88461 节点报 `False schema does not allow True`、不带则通过。
- [x] 台账补记 Krzysztof 第二封（seq 16516，2026-12-22T15:09:30Z）：已写入本文件「Krzysztof 回信」节，定不再主动回信。
- 无 RSTN 板上软复位能否清 SYSST 粘滞位：按用户 2026-12-24 裁定整条无 RSTN 路线删除、不计为待办（历史记录留档，不再跟踪）。


## 上游合入（2026-12-24）

- 2026-12-24T00:27:38Z：Mark Brown (b4-ty) 回信 Applied to `broonie/sound.git` **for-7.5**，reply MID `<179806086636.962067.6921525443764573493.b4-ty@b4>`（lore 原文已取回 `lore-fetch-raw.py all …`）。
- 11/11 枚进树（依次）：
  - [01/11] 9227a99cd9ba · [02/11] 7124882b2c83 · [03/11] c3638c80c06f · [04/11] 3ea4da9b8ea7 · [05/11] fcbcc6d0b2b1 · [06/11] 2499731071db
  - [07/11] 5fbffed93eaf · [08/11] 030a6c2827ee · [09/11] cbbc45b94f9d · [10/11] b858a59ef794 · [11/11] b0a1c8a5ad04
- patchwork：alsa-devel 项目 v3 11/11 state=`accepted`（devicetree 列表侧 `handled-elsewhere`/0001 `changes-requested` 不作判据）。
- 影响：v4 整包 11 枚（`kernel/audio/drafts/aw88461-v4-20261223/`）**作废，不得再发**，并已按用户 2026-12-24 指示删除；改为在已合入的 for-7.5 上重做增量（仅 03/11 的 Medium `aw88461_recover()` 失败路径补 `aw88461_down()`；08/11 Low 只是已合入提交信息表述，合入后不可改，记录不做）。
- 增量已发送（2026-12-24T04:41:29Z）：`kernel/aw88461/audio/drafts/aw88461-v4-delta-20261224/`（单枚 `series/0001-*.patch`，Fixes `c3638c80c06f`；MID `<20261224044129.2437022-1-xiaqinghuan@mail.ustc.edu.cn>`；见其 `SENT.md`）。
