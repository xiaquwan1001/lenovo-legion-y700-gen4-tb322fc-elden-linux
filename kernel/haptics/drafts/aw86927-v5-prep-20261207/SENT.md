# SENT —— aw86927 v5（7 封，H18 放行后实发）

| 项 | 值 |
|---|---|
| series | `patches/upstream/aw86927-v5-prep-20261207/`（cover + 6 枚） |
| 发送时刻 | **2026-12-08T00:39:32Z**（本地 08:39:38 +0800）；`git send-email` 日志 `logs/sent-20261208-083938.txt` |
| 结果 | **7/7 `Result: 250`** |
| MIDs | `<20261208003938.641444-1..7-xiaqinghuan@mail.ustc.edu.cn>` |
| 收件 | To `dmitry.torokhov@gmail.com`；Cc `robh/krzk+dt/conor+dt@kernel.org`、`devicetree@vger`、`linux-input@vger`、`linux-kernel@vger`、`zeknes0202@163.com`、`26rote@gmail.com` |
| 放行 | 用户 2026-12-08 会话内 **「h18放行」**；`send-approval`：`requested 20261208T003907Z` → `approved 20261208T003909Z`（by xuqianhui，fingerprint `87fd4287…`） |
| 申请单 | `out/mail-20261208/APPROVAL-REQUEST.md` |
| 预检 | `reports/artifacts/send-preflight/aw86927-v5-prep-20261207-20261208T003911Z.txt` ⇒ **`VERDICT: OK`**（G1–G8 全绿；`--tree /tmp/r59-pf-tree --base v7.3.6-base`，见 PITFALLS #867） |
| 频率 | 判定日 2026-12-08 UTC，发前 7 键全 clear；发后已 `send-rate.py --record`（series `aw86927-v5-prep-20261207`） |
| lore 归档 | 已核：`https://lore.kernel.org/linux-input/20261208003938.641444-1-xiaqinghuan@mail.ustc.edu.cn/` 页面 **7/7 在档**（thread overview 列 cover + 6 枚），cover 正文与本地逐字一致（含 AI 披露段与 v5 变更说明） |

## 发前到发后做了什么（按序，可复查）

1. `send-rate.py --check` ⇒ 12-07 四键用满（拒）→ 等过 UTC 日；
2. 12-08T00:39Z 复查 ⇒ 7 键 clear；
3. `send-approval --request` ⇒ 生成申请单（7 封、To 1/Cc 8）；
4. `send-approval --approve --by xuqianhui --note "…h18放行…"` ⇒ fingerprint 与申请时一致；
5. `send-preflight … --tree /tmp/r59-pf-tree --base v7.3.6-base` ⇒ **OK**；
6. `SEND.sh --yes` ⇒ 7 × `Result: 250`；
7. `send-rate.py --record --from-log logs/sent-20261208-083938.txt --when 2026-12-08T00:39:38Z`
   （**本系列 SEND.sh 是手写的，不自动记账** ⇒ 见 PITFALLS #868）；
8. lore 页面复核 7/7 在档。

## 下一步

- **测试者回信（`reply-testers.txt`）今日发不了**：`send-rate.py --check` 现报 163.com / gmail.com / linux-input / linux-kernel
  四键在 2026-12-08 已用满（就是这 7 封消耗的）⇒ 最早 **2026-12-09T00:00Z**，已排计时器。
- 等 Dmitry / Rob / sashiko。有 review 就按 review-chain 出改版；**同日不投第二版**（#847）。
- 台账：`TASKS/UPSTREAM.md` M4 行、`.pi/pending/ledger.jsonl` B11 状态、`TASKS/HUMAN.md` H18 已在同轮更新。

## 2026-12-09T06:07:26Z — 回两位测试者（B15，v5 已投后）

| 项 | 值 |
|---|---|
| MID | `<179679643272.105148.13923061759014878370@mail.ustc.edu.cn>` |
| Subject | `Re: [PATCH] Input: aw86927 - handle the AW8693X play and boost register layout` |
| In-Reply-To | `<179661800997.426268.14973275805120373288@163.com>`（Zeknes 12-08 那封） |
| 收件 | To `zeknes0202@163.com`；Cc Joonhoe Kim / Dmitry Torokhov / Griffin Kroah-Hartman / linux-input / linux-kernel = **6** |
| 正文 | 14 行 / 678 B / 纯 ASCII；`msg-style-check --reply` = GREEN |
| 频率门 | 当日 gmail.com（Dmitry/Joonhoe 域）与 linux-kernel 两键已满 ⇒ 用户 2026-12-09 指示「立刻发（需要对方真实测试）」⇒ `--override-reason` 改道（`versions/send-log-overrides.tsv`） |
| 记账 | `send-rate --record` keys=6、series `aw86927-v5-prep-20261207`；ledger B15 → done |
| lore | 2026-12-09T06:09Z 三次 404（摄取延迟）⇒ **06:11Z 起 `/all/<MID>/t.mbox.gz` = 200**（在档） |
