# D10 通信监控 r126（lane C，2026-12-17，主机只读 / 零外发）

> 窗口：`2026-12-15T09:00:00Z` → 运行时止点 `2026-12-17T09:3xZ`（≈48 h）。
> 边界：只写 `out/mail-r126-20261217/**`、`out/monitor-r126-20261217/**`、本文件、
> `reports/artifacts/r126/COMM-MONITOR/**`；未写 `TASKS/**`、`INDEX.md`、`versions/**`、`patches/**`。
> 网络：本机代理 `http://127.0.0.1:7890`（env 已设）；外部命令全部 `timeout -k 5 …`。**零外发、零 push、不落 token。**

## §0 一页结论

- **收信**：48 h 窗口内 1 247 扫描 / **863 条在窗**；REF/TO 候选 30 个唯一 MID（35 条记录，含跨箱副本）：
  人类直回 7 封（5 线程：Gjorgji×2、Thinh、Krzysztof×2、Bryan、Konrad）、我方自寄/外发 7、机器人 2、退信 4、GitLab 通知 9、列表广播 1。
  **需 lane C 新出回帖草稿 = 0**：Konrad 回帖已由并发 peer 出稿并获用户批准（`out/mail-20261216/reply-konrad-elden-dts/`，不重复）；
  Gjorgji 第二封按 B30 已交 peer/标记回复；Thinh、Krzysztof 已在 12-16 回；Bryan 给的是 **Reviewed-by**，无需回。
- **新发现**：camss v3 收到 **4 封 linuxtv.org 退信**（`patchwork@linuxtv.org` 本地投递脚本 `docker.sock`/`sudo` 失败）——
  但列表已送达（Bryan Reviewed-by 08:12:56Z）且 lore 在档（04:23:20Z 两封）；patchwork 侧可能未入库（API 未查，仅按退信记）。
  wcn7861-bt v6 的 Sashiko `[Medium]`（00:55:07Z）与 v5 同题，v6 判词已反驳；bluez.test.bot 全项 PASS。
- **B27 lore 回读**：`lore-search "20261217004529.1011194"` **rc=0**（Anubis 解 challenge，未拦）；命中 cover 在档 00:45:43Z，
  raw 回读 **8 050 B**。
- **bot-review**：全树现跑 **rc=3**；目标 89 / 未核 1（`dwc3-v18-wip-20261216` 未发）/ 未投递 31；
  未处理 **4**（High 0 / Medium 1 / Low 1 / `[-]` 2），逐条见 §2 + `out/monitor-r126-20261217/bot-review-unhandled.md`。
  （全树冷扫 >60 s：60 s/420 s 均超时；完整读数用 `--cache-ttl 7200` 产出，另以 `--offline` 取 rc=3；3 个最新相关系列 cache-ttl=0 现扫复核一致。）
- **排期 12-18…12-23**：逐件单独跑 `scripts/send/rate.py --check`（CLI + as-of 复算）**全 rc=0**；
  但**所有 series 件共享 `kernel.org` + `linux-kernel@vger` 每日键 ⇒ 每个 UTC 日只能一个**。
  **12-18 有两个竞争件**：M8 mdss v8（H58 待裁）与并发 peer `elden-dts-boot-draft-20261216`（目标 12-17 被 v6 占）撞 4 键 ⇒ 只能一个，需父会话/用户裁；
  若 M8 占 12-18，boot-draft 最早 12-24（窗口外）。**今天 12-17**：v6 已占满键，全部 series 件 BLOCKED，不发。

## §1 收信分诊

入口（全部只读 `BODY.PEEK`/readonly）：
- `timeout -k 5 60 python3 scripts/mailctl.py inbox --days 2 --limit 200` ⇒ rc=0（初筛；文件 `out/monitor-r126-20261217/inbox-48h.txt`）
- `timeout -k 5 60 python3 out/monitor-r126-20261217/scan-headers.py --since 2026-12-15T09:00:00Z --since-imap 15-Dec-2026`
  ⇒ rc=0：`scanned=1247 window_since=2026-12-15T09:00:00Z in_window=863`（文件 `inbox-scan-20261217.txt`）
- 关键原信：`fetch-raw.py` 抓 14 封到 `out/monitor-r126-20261217/uid*.eml`（逐封表见 `new-mail-triage.tsv`）。

| 分类 | 唯一 MID 数 |
|---|---|
| 人类直回（REF/TO） | 7 封 / 5 线程 |
| 我方自寄/外发 | 7 |
| 机器人（sashiko / bluez） | 2 |
| 退信（linuxtv patchwork） | 4 |
| GitLab pipeline 通知（USTC） | 9 |
| 其他（Bjorn `[GIT PULL]` 广播） | 1 |
| 合计候选（REF/TO，去重后） | **30** |

新邮件摘要（≤40 行；GitLab 通知 9 条与个人自寄 1 条不列；完整带 MID 见 `new-mail-triage.tsv`）：

| UTC | 发件人 | Subject（截） | 判读 / 原始件 |
|---|---|---|---|
| 12-15 11:30:19 | Gjorgji | Re: [PATCH v2 2/2] camss video helper | 人类回；我方 14:08 已回；`uid14156.eml` |
| 12-15 14:08:50 | 我方 | Re: [PATCH v2 2/2] camss video helper | 既有回信（Sent 565） |
| 12-15 15:06:11 | Gjorgji | Re: [PATCH v2 2/2] camss video helper | 收束（转 stream api v3 讨论）；B30 交 peer；`uid14243.eml` |
| 12-15 23:36:44 | Thinh Nguyen | Re: [PATCH v17 0/3] dwc3 two connectors | 4 点评审；我方 12-16T10:21:57Z 已回；`uid14371.eml` |
| 12-16 07:39:35 | Krzysztof | Re: [PATCH v7 1/3] mdss-common resets | 追问 per-variant code；`uid14438.eml` |
| 12-16 07:41:47 | Krzysztof | Re: [PATCH v7 1/3]（同线程） | 责难漏 Cc；r114 09:51:35Z 已回；`uid14440.eml` |
| 12-16 08:12:56 | Bryan O'Donoghue | Re: [PATCH v3 1/1] camss csid unwind | **Reviewed-by**；无需回；`uid14446.eml` |
| 12-16 13:00:22 | Konrad Dybcio | Re: [PATCH v10 2/2] sm8750-lenovo-elden | 3 条意见（无 USB/serial/fb；注释；gpio 保留）；peer 草稿已批；`uid14506.eml` |
| 12-16 14:11:51 / 14:41:56 | Mailer-Daemon@linuxtv.org | Mail delivery failed | camss v3 patch 两封退信（patchwork@linuxtv.org 本地 pipe 失败）；`uid14545/14586.eml` |
| 12-16 17:15:14 ×2 | Mailer-Daemon@linuxtv.org | Mail delivery failed | camss v3 cover/patch 退信（sudo patchwork 失败）；`uid14672/14673.eml` |
| 12-16 22:26:21 | Bjorn Andersson | [GIT PULL] Qualcomm Arm64 DT v7.5 (RESEND) | 列表广播，非直回 |
| 12-17 00:45:29 | 我方 | [PATCH v6] wcn7850-bt add WCN7861 fallback | B27 实发（Sent 571）；lore 在档 |
| 12-17 00:55:07 | sashiko-bot | Re: [PATCH v6] … | 1×Medium（同 v5 题，v6 判词已反驳）；`uid14822.eml` |
| 12-17 03:29:47 | bluez.test.bot | RE: [v6] … | CI 全项 PASS（PW 1246107）；`uid14842.eml` |

**逐线程判读（重点在飞系列）**

| 线程 | 窗口新信 | 结论 / 是否需要动作 |
|---|---|---|
| wcn7861-bt v5/v6 | v6 自寄；sashiko Medium；bluez PASS | **无人类回**；Sashiko Medium = 已知假阳性（v6 commit 已答）；无需 v7；等维护者 |
| reply-luiz | 12-16 04:25:10Z 我方回信（v4 线程） | 窗口内 Luiz 无回；等 |
| camss v3 | Bryan **Reviewed-by** 08:12:56Z；4 bounces | **无需回**；注意 patchwork 可能未入库（linuxtv 服务端故障）；lore 已归档 |
| aw88461 v2 | 0 封 | 无新意见；B23 12-20 待发 |
| aw86927 v5 | 0 封 | 无新意见 |
| m8 mdss | Krzysztof 07:39/07:41 → 我方 09:51 回 | 已答（v8 per-variant + 补 Cc）；无新人类回；H58 待裁 |
| dwc3 v17/v18 | Thinh 12-15 23:36 评审 → 我方 10:21 回 | 已答；v18 wip 由并发面处理（`patches/upstream/dwc3-v18-wip-20261216/`） |
| elden-dts | Konrad 13:00:22 对 v10 2/2 三评 | 并发 peer 已出 `out/mail-20261216/reply-konrad-elden-dts/reply.txt` + `patches/upstream/elden-dts-boot-draft-20261216/`（已 user approve，未发）；本 lane 不重复 |
| q6apm | 0 封（Srinivas 12-16 `v6 00/25` 是他家线程） | 等 12-22（H44 已放行） |
| tplg PR #99 | 0 封 | GitHub API 匿名限流（`45.149.92.7` rate limit）⇒ 评论数未刷新（前值 0/0，2026-12-11） |
| pstore / battmgr / coresight / ping-04 | 0 封直回 | ping-04 已撤；其余按日历 |

## §2 bot-review 现跑

| 项 | 读数 |
|---|---|
| 命令 | `timeout -k 5 60 python3 scripts/bot-review-check.py --series-dir patches/upstream`（冷扫超时，见下） |
| 完整跑 | `--cache-ttl 7200`（`out/monitor-r126-20261217/bot-review-r126-full.txt` / `.err`；cache age 逐条可见） |
| **rc** | **3**（`out/monitor-r126-20261217/bot-review-r126-rc.txt`；有未处理 Medium/Low；未核 1 不影响此优先级） |
| 目标 / 未核 / 未投递 | 89 / **1** / 31 |
| 机器人结论 | 178（High 39 / Medium 86 / Low 47 / `[-]` 6） |
| **未处理** | **4**（High **0** / Medium **1** / Low **1** / `[-]` **2**） |
| 数据来源 | cache=271 sent-record=89 |

未处理 4 条（逐条明细/处置见 `out/monitor-r126-20261217/bot-review-unhandled.md`）：

1. `wcn7861-bt-v6-20261215` · Medium · `5579b2b506203d22`（sashiko `<sashiko-outbox-274290@kernel.org>`）
   — fake fallback with mandatory firmware-name；= v5 复评同题，v6 commit 已逐条反驳 ⇒ 不改 v7，建议登记 handled。
2. `wcn7861-bt-v5-20261208` · `[-]` · `63172d1f878f0a6b`（bluez.test.bot）— CI 汇总；v5 被 v6 取代 ⇒ 建议登记 handled。
3. `wcn7861-bt-v6-20261215` · `[-]` · `012afe8de98cccf9`（bluez.test.bot）— CI 全 PASS（PW series 1246107）⇒ 建议登记 handled。
4. `m8-mdss-v6-20261220` · Low · `1fc08a002085b1e6`（sashiko `<sashiko-outbox-265059@kernel.org>`）
   — widening resets loosens single-reset；已由 r92 决策折入 v8（per-variant 下移）⇒ 保持 open 到 v8 投出。

未核 1：`patches/upstream/dwc3-v18-wip-20261216`（取不到 MID；目录 README 自述未发；不是无机器人回复）。
口径说明：全树冷扫 60 s / 420 s 两次超时（>7 min 仍未扫完，且候选归属扫描随 `out/` 增长变慢）；
完整读数用 `--cache-ttl 7200`（缓存写入时段 08:54–09:27Z，stderr 逐条打印 age）并另跑 `--offline` 取 rc；
对 wcn7861-bt-v6 / v5 / m8-mdss-v6 做了 cache-ttl=0 现扫，未处理集合一致（4 条相同）。下一轮若需全新鲜读数，应留 ≥10 min 窗口并冷扫。
本 lane 未改 `versions/bot-review-handled.tsv`，也未 `--record`。

## §3 lore 回读（补 B27 wcn7861-bt v6）

- 命令：`timeout -k 5 60 python3 scripts/mailctl.py lore-search "20261217004529.1011194"` ⇒ **rc=0**（`out/monitor-r126-20261217/lore-search-v6.txt`）。
- Anubis：**未拦** —— `[anubis] 第1轮已解挑战 difficulty=4 nonce=47980 17ms`。
- 命中 2 行：
  - `Re: [PATCH v6] …` `2026-12-17T00:55:07Z` → `https://lore.kernel.org/all/sashiko-outbox-274290@kernel.org/`
  - `[PATCH v6] …` `2026-12-17T00:45:43Z` → `https://lore.kernel.org/all/20261217004529.1011194-1-xiaqinghuan@mail.ustc.edu.cn/`
- 原始回读：`timeout -k 5 60 python3 scripts/mailctl.py lore all 20261217004529.1011194-1-xiaqinghuan@mail.ustc.edu.cn -o out/monitor-r126-20261217/lore-v6`
  ⇒ rc=0，`1.raw` **8 050 B**，Subject 逐字 `[PATCH v6] Bluetooth: dt-bindings: qcom,wcn7850-bt: add WCN7861 fallback`。
- 顺带：camss v3 `lore-search "20261216042310.3583631"` ⇒ rc=0，cover + 1/1 两封均在档（04:23:20Z）（`lore-search-camss-v3.txt`）。

## §4 排期预检（CALENDAR.tsv × ledger × rate）

**日历/台账核对**
- `out/mail-20261209/CALENDAR.tsv` 非注释有效行 12-18…12-23：12-18 ping-04=CANCELLED（12-16 Thinh 回信）；12-19 ping-01；12-20 aw88461 v2；12-21 elden-dts v13；12-22 q6apm；12-23 ping-08。**CALENDAR 无 12-18 行**（M8 v8 只记在 H58 / promise-ledger P01 / TASKS/UPSTREAM M8，未进 CALENDAR）。
- ledger open 相关：B1（ping-01 12-19）、B23（aw88461 12-20）、B21（elden-dts v13 12-21）、B29（q6apm 12-22）、B25（H16 余 2 封 = ping-01 12-19 / ping-08 12-23）。B27 已 done（12-17T00:45:29Z 实发）。M8 v8 不在 ledger，在 promise-ledger P01（scheduled 12-18，escalation=human:H58）。
- **并发 peer 件未入账**：`patches/upstream/elden-dts-boot-draft-20261216/` + `out/mail-20261216/reply-konrad-elden-dts/`（README 标未发；无 CALENDAR/ledger 行）。

**逐日预检**（`out/monitor-r126-20261217/rate-matrix-20261217.json`；工具 `rate-matrix-r126.py`，只读）：

| UTC 日 | 计划件 | 放行状态 | 单独 rc（CLI / as-of） | 同日撞键 |
|---|---|---|---|---|
| **12-18** | M8 mdss v8（H58） | **缺 H58 裁决** + no-approval（status） | 0 / 0 | 与 peer `elden-dts-boot-draft` 撞 4 键 ⇒ **只能一个** |
| **12-18** | peer `elden-dts-boot-draft-20261216` | reply 已批；补丁 no-approval；不在 CALENDAR | 0 / 0 | 同上；若让 M8，则最早 12-24 |
| **12-19** | ping-01-a2-battmgr | **已放行**（H16/B25）；条件=线程无人类回（窗口内 0 封） | 0 / 0 | 独占 |
| **12-20** | aw88461 v2 | H45/H46 已批并入+日位；B23 记**当日 request → 用户一句可以发**（status no-approval） | 0 / 0 | 独占；linux-sound 窗 1/2 |
| **12-21** | elden-dts v13 | **无放行记录**（status no-approval）⇒ 缺 request/approve | 0 / 0 | 独占 |
| **12-22** | q6apm（B29/H44） | **已放行**（2026-12-15「h44可以」）；当日只跑三闸+request/approve | 0 / 0 | 独占；linux-sound 窗 1/2 |
| **12-23** | ping-08 pstore（B25/H13） | **已放行**（2026-12-15「h13可以」+H16）；linux-fsdevel confirmed | 0 / 0 | 独占 |
| **12-17 今天** | 上述 5 series + 2 ping | — | CLI=1 | v6 已占满（kernel.org/linux-kernel/arm-msm/devicetree/gmail）⇒ 今日不发 series |

- 频率键实算（`rate.py` `keys_for`）：7 件**全部命中 `kernel.org` + `linux-kernel@vger.kernel.org`**；逐件键集与两两交集见 `out/monitor-r126-20261217/key-collisions.txt`。⇒ **一个 UTC 日只能安排一个 series 件**。
- as-of 复算（把 now 设为该日 00:10Z 跑三层）全部 rc=0；CLI `--date` 同 rc=0（当前 now 附近节奏窗无额外阻塞）。
- **给下一轮「该发/缺放行」清单**：
  1. **12-18**：需用户先裁 **H58**（维持 12-18 或改期）；若维持，M8 v8 当日三闸 + request/approve；同日 peer boot-draft 必须让位（否则二者都发不出）——请父会话拍优先级。
  2. **12-19**：ping-01 直接可发（H16/B25 已放行；发前再确认线程无新人类回 + 三闸）。
  3. **12-20**：aw88461 v2 需当日 `send-gate request → 用户一句「可以发」→ approve`（B23）；P02 已裁 12-20 不提前。
  4. **12-21**：elden-dts v13 **缺放行**（无用户 H 行/无 approval）⇒ 需 request/approve；并注意 Konrad 12-16 信触发的 peer boot-draft 与 v13 的先后（跨 lane 待裁）。
  5. **12-22**：q6apm 已放行（H44），按当日六步执行，不再等人。
  6. **12-23**：ping-08 已放行（H13/H16），按当日三闸执行。
  7. **today 12-17**：无可发 series；若有回信类才可（本轮无）。

## §5 零外发 / 边界自证

1. **零外发**：本 lane 未运行任何 `send-mail-ustc.py` / `send-gate send|request|approve|record` / SMTP / `gh pr`；Sent Items 扫描末封为本 lane 开始前即存在的 571（v6 00:45:29Z）与 572（06:53:54Z 个人报告），本 lane 期间 0 新增。
2. **零 push / 未改 MR/issue**：只读 IMAP/lore；GitHub 匿名 API 被限流（无 token、无写入）。
3. **未落 token**：未读取/打印 `tokens.env`；mail 凭据走 `mailctl.get_pw_ustc()` 既有路径，不落盘。
4. **未写台账**：`versions/send-log.tsv` sha256 `fb69e743ee2ba1fc12a61a062f40e5cca4a7727db8da8c11e9007c4376fcd457`、
   mtime 08:45:36 CST（本 lane 开始前，v6 实发写入）；`versions/bot-review-sent-mids.tsv` mtime 10:39:51 CST（早于本 lane）；
   `git diff --cached --name-only` 为空（无 staged）。
5. **写面**：仅 `out/mail-r126-20261217/**`、`out/monitor-r126-20261217/**`、本报告、`reports/artifacts/r126/COMM-MONITOR/**`。
   工具副作用：bot-review-check 写本机缓存 `~/.cache/bot-review-check`（仓外，预期）。

## §6 产物

- `out/monitor-r126-20261217/inbox-48h.txt`、`inbox-scan-20261217.txt`（863 条在窗头扫描）
- `out/monitor-r126-20261217/uid*.eml`（14 封关键原信）与 `new-mail-triage.tsv`
- `out/mail-r126-20261217/TRIAGE.md`（草稿面说明：本轮无新建稿，指向既有 owner）
- `out/monitor-r126-20261217/bot-review-r126{,-full,-rc}.{txt,err}`、`bot-review-unhandled.md`
- `out/monitor-r126-20261217/lore-search-v6.{txt,err}`、`lore-v6/1.raw`、`lore-search-camss-v3.txt`
- `out/monitor-r126-20261217/rate-matrix-20261217.json`、`rate-precheck.tsv`、`rate-matrix-r126.py`
- `reports/artifacts/r126/COMM-MONITOR/{01-inbox.log,02-bot-review.log,03-lore-b27.log,04-calendar.log,05-boundary.log,receipt.md}`
