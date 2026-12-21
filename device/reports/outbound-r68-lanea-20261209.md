# r68 lane a — 外发就绪（B14 五门 + B15/B17 就绪核对 + D10 分诊）· 2026-12-09

执行者：mail-io（lane a）。**本轮零实发**：send-log 2026-12-09 既有 2 条（01:55:42Z tplg / 03:23:58Z 回 Loic），4 键已满；本轮只做就绪与 `--request`，未 `--send`、未 `--override-reason`、未改任何日期参数。

## 门① 频率门（B14，2026-12-11）

命令（原文）：
```
python3 scripts/send-rate.py --check --date 2026-12-11 --to "Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>" --cc "andersson@kernel.org,konradybcio@kernel.org,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org,abelvesa@kernel.org" --series konrad-style-tuning-20261208
```
原始读数：
```
send-rate: 判定日 2026-12-11（UTC）· 上限 1 次/天 · 收件人 10 个 · 键 6 个
  devicetree@vger.kernel.org                 clear
  family:konrad-style-tuning                 clear
  kernel.org                                 clear
  linux-arm-msm@vger.kernel.org              clear
  linux-kernel@vger.kernel.org               clear
  oss.qualcomm.com                           clear
rc=0
```
**rc = 0 ✓**（6 键全 clear）

## 门② 审批门

```
bash scripts/send-approval.sh --request --series out/mail-20261209/reply-konrad --send-sh out/mail-20261209/reply-konrad/SEND-REPLY.sh
```
读数：rc=0；申请单生成 `out/mail-20261209/APPROVAL-REQUEST.md`（series: reply-konrad，requested_utc 20261209T034302Z，内容指纹 `1b0028806d809fb6dc487ee87363cb3f122002127da1d05153237a980c6a6512`，正文 sha256 `cede03a2…`）；既有 tplg 申请单自动改名留档为 `APPROVAL-REQUEST-linux-firmware-sm8750-tplg-20261208.md`（脚本行为，属正常）。注：request 时脚本自带频检因未给 --to/--cc 报 `[warn] rc=2（用法/环境）⇒ 未判定，人工复核` —— 频率判定以门①实测 rc=0 为准，非红门。

```
bash scripts/send-approval.sh --status --series out/mail-20261209/reply-konrad --send-sh out/mail-20261209/reply-konrad/SEND-REPLY.sh
```
原始读数：
```
series: reply-konrad
status: pending（待用户核对 ⇒ 拒发）
fingerprint: 1b0028806d809fb6dc487ee87363cb3f122002127da1d05153237a980c6a6512
current: 1b0028806d809fb6dc487ee87363cb3f122002127da1d05153237a980c6a6512
by: -    approved_utc: -    requested_utc: 20261209T034302Z
rc=1（=未批准，符合预期）
```
**status = pending ✓**（台账 `versions/send-approvals.tsv` 新行 `reply-konrad  pending  1b002880…`，仅经脚本写入）。用户 12-11 批准后按 RUNBOOK B 节走。

## 门③ 风格门

```
python3 scripts/msg-style-check.py --reply out/mail-20261209/reply-konrad/reply.txt
   自有正文 8 行 / 引用 0 行
   OK
VERDICT: GREEN
rc=0
```
**GREEN ✓，零 WARN**（无可列项）。

## 门④ 补丁系列门

**send-preflight.sh 不适用（无系列目录）** —— B14 是回信，投出件只有 `reply.txt`，无 `*.patch`/cover，send-preflight 的 G1–G8 均以系列目录为输入；正文绑定改由 SEND-REPLY.sh 的 sha256（审批指纹）承担。

另跑邮件日历门：
```
bash out/mail-20261209/gate.sh
== gate rc=0 ==
```
全绿；D5 有 4 条 WARN（ping-01/02/03/04 草稿 STATUS 日 ≠ CALENDAR 改期后日期，gate 自身按 CALENDAR 判并全部复算 rc=0，属 r67 改期后的预期漂移，gate 仍 rc=0）。

## 门⑤ 发信日（12-11）两步（已固化进 `out/mail-20261209/RUNBOOK-20261209.md` B 节）

本轮已把 RUNBOOK B 节从 12-10 更新为 **12-11**，并按 r68 口径改写 lore 回读：
1. 真 MID **只认 `--send` 那一次运行的 stdout**（dry-run msgid 不作数，PITFALLS #113）；
2. `python3 scripts/send-rate.py --record --series konrad-style-tuning-20261208 --to … --cc … --when "$(date -u +%Y-%m-%dT%H:%M:%SZ)"` 记账 → `python3 scripts/mailctl.py lore-search "describe camera PMIC inputs"`（**不要用 `lore <mid>`，会被 Anubis 拦**）确认进档 → 写 `SENT.md`（时刻/MID/收件 10 个/8 行/lore 在档/频率台账行）。

## 数字复核（10,000 / 86th / 71st，正文一改未动 ⇒ 门②③无需重跑）

`diff` 核对：`out/mail-20261209/reply-konrad/reply.txt` 正文与 `out/konrad-style-tuning-20261208/reply.body.md` 逐字节一致（仅信头后一个空行差）。三个数字出处：

| 正文数字 | 出处（文件 + 位置/命令） | 复算读数 |
|---|---|---|
| **10,000** recent LKML messages | `out/konrad-style-tuning-20261208/corpus/stats.json` `corpus.primary_n`；`corpus/manifest.json` `primary_window.n` | 10000 ✓（附 window `2026-12-04T04:55:41+00:00 → 2026-12-08T03:33:18+00:00`、dedup 21,208 亦与正文一致） |
| **86th** length percentile（cover letters） | `corpus/percentiles.json` `us` 表中 9 封 `[PATCH … 0/N]` 行第 5 列（chars_pct）取中位；`reports/konrad-lkml-style-r61-20261208.md` §3 表行 1「中位 **p86**」 | cover chars_pct 中位 = **86.2** ✓ |
| **71st**（replies） | `corpus/percentiles.json` `us` 表 10 封 `Re:` 行 chars_pct 排序第 6/10（上中位口径，r61 报告同口径）= 70.7；`reports/konrad-lkml-style-r61-20261208.md` §3 表行 2「中位 **p70.7**」 | 70.7 ≈ 71st ✓（注：若按算术中位口径为 62.6；正文沿用 r61 报告的上中位口径，两处一致即不算偏差） |

正文辅助数字顺带核验：`median human reply is 7 own lines / 277 characters` ← r61 报告 §2 表「自有字符 中位 **277**」/§4.1「人类回复中位 7 行 / 277 字符」（本次用 records.jsonl.gz 独立复算 reply=true&!patch 人类子集 n=9270：own_lines 中位 7.0 ✓、own_chars 中位 274.5，与 277 差 2.5 字符，为子集口径微差，引用件是 r61 报告）；`cut from 21,208` ← stats.json `dedup`=21208 ✓。**结论：三个目标数字全部指回产物，正文未改，门②③读数仍有效。**

## B15 / B17 就绪核对（只核、未改稿、未 request）

| 项 | 命令 | 读数 | rc |
|---|---|---|---|
| B17 preflight | `bash scripts/send-preflight.sh --series patches/upstream/wcn7861-bt-v5-20261208` | **PREFLIGHT_OK**（G1 apply clean / G2 claim rc=0 / G3 checkpatch 无 ERROR / G5 msg-style 绿 / G6 订阅全 confirmed；G8 `[warn] rc=2` 未判定——SEND.sh 无地址，由下行频门单独判）；receipt = `reports/artifacts/send-preflight/wcn7861-bt-v5-20261208-20261209T034456Z.txt` | 0 |
| B17 频率门（12-15） | `send-rate.py --check --date 2026-12-15 --to "Marcel Holtmann <…>,Luiz Augusto von Dentz <…>,linux-bluetooth@vger.kernel.org" --cc "Rob Herring <…>,Krzysztof Kozlowski <…>,Conor Dooley <…>,Balakrishna Godavarthi <…>,devicetree@…,linux-arm-msm@…,linux-kernel@…" --series wcn7861-bt-v5-20261208`（To/Cc 抄 `CALENDAR.tsv` wcn7861-bt-v5 行） | 9 键全 clear | **0** |
| B17 风格门 | `msg-style-check.py --patch patches/upstream/wcn7861-bt-v5-20261208/0001-…-fallback.patch`（注：任务书写 `v5-*.patch`，目录内实际件名 `0001-dt-bindings-…patch`，无 v5- 前缀件，按实际件跑） | 正文 8 行 / 最长行 74 列，VERDICT GREEN | 0 |
| B15 频率门（12-20） | `send-rate.py --check --date 2026-12-20 --to "Zeknes <zeknes0202@163.com>" --cc "Joonhoe Kim <26rote@gmail.com>, Dmitry Torokhov <…>, Griffin Kroah-Hartman <…>, linux-input@…, linux-kernel@…" --series reply-aw86927`（To/Cc 从 `out/mail-20261209/reply-aw86927/reply.txt` 头解析） | 5 键全 clear | **0** |
| B15 风格门 | `msg-style-check.py --reply out/mail-20261209/reply-aw86927/reply.txt` | 自有正文 9 行，VERDICT GREEN | 0 |

## D10 收信分诊（窗口基线 = r67 d10 终点 2026-12-09T02:35:13Z；报告详篇 = `reports/d10-monitor-r68-20261209.md`）

- **INBOX 增量（Date 头 12-09 当日）**：13 条（1 封双录）→ 人类 11（Kairui Song via B4 Relay `[PATCH RFC 0/9] mm objcg map` 10 封 + Ian Kent autofs 5.2.1 announce 1 封，均与我方在飞系列无关）、机器人 0、我方列表回声 2（03:23:50Z 回 Loic 的 INBOX+junk 双录）。**在飞系列人类回复：0**。
- **H22 tplg lore 进档**：`lore-search "audioreach tplg"` → **已在档** `https://lore.kernel.org/all/20261209015542.2776979-1-xiaqinghuan@mail.ustc.edu.cn/`（lore 时间戳 2026-12-09T01:55:56Z，MID 与 send-log 一致）；线程尚无回复，**无需 12-16 ping 前置动作**。
- **bot-review（本日一次，`--cache-ttl 1800`，rc=0）**：78 目标 / 未核 4（aw86927 线程 lore 404、board-dts-pending、elden-dts-v13（未投递）、nt36536-reset-optional 无可归属 MID）/ 未投递 25 / 机器人结论 136（High 31 / Medium 62 / Low 39 / 无评级 4）。**[High] 未处理 = 0**，31 条 High 全部已处理；未处理 8 条（Medium 4 + Low 4）= `aw86927-v5-prep-20261207` 同批 key，与 r67 完全相同（bot 侧真增量 0），处置口径沿用 comm-lane-r67 登记（折进下一版或回信驳斥），本轮登记不重复处置。

## 写面自查

`git status --porcelain`：本轮新增/修改 = 本报告、`reports/d10-monitor-r68-20261209.md`、`out/mail-20261209/{APPROVAL-REQUEST*.md,RUNBOOK-20261209.md}`、`versions/send-approvals.tsv`（经脚本）、`versions/bot-review-sent-mids.tsv`（经脚本）、B17 preflight receipt。未 commit/push；未动 INDEX/TASKS/send-log/ledger/patches 正文。

## 残留

1. B14 待用户 `--approve`（批准前 `--status` 恒 pending，12-11 发信日由单一执行者按 RUNBOOK B 节走五步）。
2. aw86927 线程 lore 404 未深究（r65/r67 同现象，8 条结论已从缓存取得，不影响处置计数）。
3. `mail-20261209/gate.sh` D5 的 4 条日期漂移 WARN 属 r67 改期遗留（gate 仍 rc=0），如需消除须改 ping 草稿 STATUS 行——非本 lane 允许写面，留给 L0 收口。

## 收口后追加（L0，2026-12-09T04:3xZ）

- 用户会话内「可以放行」⇒ `send-approval --approve --by user` 完成，`--status` = **approved**（指纹 `1b002880…`，与申请时一致）。
- **改期一天**：B15（aw86927 测试者回信）已在 r67 改到 12-20 ⇒ 12-10 不再被占；`send-rate --check --date 2026-12-10` **rc=0** ⇒ B14 前移 **2026-12-10T00:10Z**（原 12-11；12-11 亦 clear，留作顺延位）。CALENDAR 尾注与 ledger `B14` 已同步。
- 发信日仍按五门：频门 → 风格门 →（已 approved，无需再 request）→ 实发抓 MID → `send-rate --record` → `lore-search` → `SENT.md`。
