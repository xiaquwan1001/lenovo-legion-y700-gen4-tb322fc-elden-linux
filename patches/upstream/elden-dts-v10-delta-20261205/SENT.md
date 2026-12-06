# SENT —— elden DTS v10 `2/2` delta（2026-12-06）

## 这是什么回

`[PATCH v10 1/2]`（dt-bindings，document `lenovo,elden`）已被 Bjorn Andersson applied 为 `65f5541efa94`；
`[PATCH v10 2/2]` 的 applied 件 `ca0eb21c2777` 是 **v7 内容**。本系列 = 那 4 行增量
（`vin12/vin34/vin5/vin7-supply` + VSYS 注释改写），基线 = applied 状态（`base-commit: ca0eb21c2777`）。
备料、四门读数、G4 dtbs_check（新增诊断 0、DTB md5 `50f7cede…` = v10 全量 G7 记录值）= `README.md`。

## 批准链

- `send-approval.sh --request`（2026-12-06T12:40:30Z）⇒ 指纹 **`f99fc8a6b2ac0eb123f94783dbf5801332cb0efe1909d5418c2c3acc7e12bb3f`**，
  申请单 `out/mail-20261206/APPROVAL-REQUEST.md`。
- 用户 2026-12-06 会话授权「可以发邮件，但是注意每个投递对象的频率」⇒ `--approve --by xuqianhui`（指纹一致，note 已记原话）。
- preflight 当场重跑（12-06T14:04:10Z，基线 `~/src/qcom-for-next` @ `for-next` `1745cacf888d`）⇒ **`VERDICT: OK`**，
  receipt `reports/artifacts/send-preflight/elden-dts-v10-delta-20261205-20261206T140410Z.txt`
  （G1 apply 绿 / G2 claim 绿 / G3 0 ERROR / G5 GREEN / G4 rcpt 无 REJECTED / G6 订阅全 confirmed / G8 6 键全 clear）。
- 频率门当场读数：判定日 2026-12-06，10 收件人 / 6 键（`kernel.org`、`linux-arm-msm`、`linux-kernel`、`devicetree`、`family:elden-dts`、`mail.ustc.edu.cn`）全 clear ⇒
  **本 UTC 日仅此 1 投**；v4（WCN7861）不在同日发（同域/同列表会撞键）。

## 发出

`bash SEND.sh --send` ⇒ **`Result: 250` × 2**（原文 `logs/sent-20261206T220441Z.txt`）。

| 枚 | Subject | Message-ID |
|---|---|---|
| 0/1 | `[PATCH 0/1] arm64: dts: qcom: sm8750-lenovo-elden: camera PMIC inputs` | `<20261206140441.3420706-1-xiaqinghuan@mail.ustc.edu.cn>` |
| 1/1 | `[PATCH 1/1] arm64: dts: qcom: sm8750-lenovo-elden: describe camera PMIC inputs` | `<20261206140441.3420706-2-xiaqinghuan@mail.ustc.edu.cn>` |

收件人：To `andersson@kernel.org, konradybcio@kernel.org`；Cc `robh@`, `krzk+dt@`, `conor+dt@`, `abelvesa@kernel.org`,
`devicetree@vger.kernel.org`, `linux-arm-msm@vger.kernel.org`, `linux-kernel@vger.kernel.org`。

频率台账已记：`versions/send-log.tsv` `2026-12-06T14:04:40Z` 行（SEND.sh 门 3 自动 `--record`）。

## 复核（发出后 ≈6 min 现查，2026-12-06T14:10Z）

### sashiko 机器人回复（发出后 15 min，`sashiko-bot` 2026-12-06T14:19:43Z，bot-mid `sashiko-outbox-252478@kernel.org`）

3 条意见：`[Medium]` 占位 regulator + commit message 口径矛盾、`[Low]` 缺 `Fixes:`、`[Low]` commit message 残留系列内修订注。
**处置：不回 sashiko 线程**（项目口径）；三条均登记 `versions/bot-review-handled.tsv`（`bc951d6b…`/`65adec30…`/`4b7ea07c…`，全 true-open），
修订备料 = `../elden-dts-delta-v2-prep-20261206/`（未发，触发条件见其 README §4）。


| 项 | 读数 | 判据 |
|---|---|---|
| lore 归档 | 两枚 **200**：cover `all/…-1` 5 645 B、patch `all/…-2` 5 645 B（patch 同时命中 `linux-devicetree/…-2` 5 646 B 与 `linux-arm-msm/…-2` 3 642 B） | `t.mbox.gz` 状态码；页面状态码不作判据 |
| 邮件认证 | `spf=pass` / `dkim=pass (d=mail.ustc.edu.cn)` / `dmarc=pass (p=quarantine)`，`smtp.remote-ip=202.38.64.46` | lore mbox 头部 `ARC-Authentication-Results` |
| patchwork | 新系列 **`1233413`**，patch `15058937` state **`new`**，cover `14181407`；`2026-12-06T14:04:41` | `api/1.2/patches/?project=92&q=elden` + `api/1.2/series/1233413/` |
| 旧 v10 `2/2` | patchwork `15024580` 仍 `new`（本 delta 是它的增量，不是重投 ⇒ 不改它的状态；若要标 superseded 需人工判） | 同上 |
| bounce | INBOX 未见退信（`Result: 250` ×2 为 SMTP 接受） | 发送日志 |

**注**：cover 在两份「列表档」里 404、只在 `all` 档 200 —— 与 v2 系列同形（list copy 延迟/过滤），不构成未投证据。
