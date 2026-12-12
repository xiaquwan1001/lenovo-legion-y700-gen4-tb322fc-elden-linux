# gate.sh D3/D5「已发」腿 + D4 guard 刷新（r84，2026-12-12）

> 结论先行：`out/mail-20261209/gate.sh` 的 **D3 由「只证这一批一发未发」改成二值判据**（未发=无记账；已发=有记账**且**有存档 MID），
> D5 对已实发行不再重算频门；同批按合法路径刷新 D4 guard（台账 76 → 77 行，原因 = 12-12T00:37:30Z 回 Marco 那封的记账）。
> 现跑：`gate.sh` **rc=0**、`gate.sh --self-test` **PASS**（新增 4 条 D3 夹具腿，含 2 条阴性对照）。

## 1. 为什么必须现在改（不改就发不出去第二封）

H16 已一次性放行 5 封 ping，按 `out/mail-20261209/CALENDAR.tsv` 逐日发（12-14 / 12-16 / 12-17 / 12-18 / 12-19），
且交接判据写死「**每封当天 `gate.sh` rc 必须 0**，任一闸红就顺延一天」。

旧 D3 的唯一判据是：

```
CALENDAR 里每封 ping 的系列，在它计划日之后不得出现在 versions/send-log.tsv 里
```

于是 **12-14 发出 ping-03 的那一刻**，`m4-camss-v2-20261031` 就在「计划日 2026-12-14 之后」有了一条记账
⇒ 12-16 起每次跑 `gate.sh` 都必然 D3 FAIL（`== gate rc=1 ==`），而这跟「发信本身对不对」毫无关系。
这不是「门太严」，是**判据自毁**：它把「本轮只备稿」这个一次性属性当成了永久不变量
（同型事故见 `PITFALLS #886` 一类的夹具与真实状态耦合）。

替代方案与取舍：

| 方案 | 结论 |
|---|---|
| 每封发前把 CALENDAR 那行改 `CANCELLED` | ✗ 语义错（已发不是撤稿），且会连带让 D5 跳过、日历失真 |
| 当日只跑 D1/D2/D4–D8，跳过 D3 | ✗ 等于把 D3 关掉，门面变小且没人看得见 |
| **D3 二值化（本报告）** | ✓ 保留「一发未发」腿，新增「已发必须可核」腿；判定键仍是台账（只由真发信写） |

## 2. 改了什么（文件：`out/mail-20261209/gate.sh`）

1. 新增 `ping_rec_count()`（某系列在计划日之后的记账条数）与 `sent_record_of()`（在 `out/mail-20261209/sent/*.md` 里找含 `series: <名>` 的存档）。
2. `d3_scan()` 改为逐行二值：
   - 记账 0 条 ⇒ ok「尚未实发」（**原判据原样保留**）；
   - 记账 ≥1 条 ⇒ 必须有存档文件且存档里有 MID，否则 FAIL（「已发却不知发的哪封」也判红）；记账 >1 条打 info（后续重投，不判红——避免又一个会自毁的判据）。
   - 目录根下仍禁 `SENT.md` / `sent-*.log`（存档走 `sent/` 子目录）。
3. `d5_check()`：已实发的行（同一条记账真源）跳过频门重算——否则当日键被自己那封占满，必假红。
4. `--self-test` 扩到 4 条 D3 腿：good×2（未发 / 已发带存档）、bad×3（根下外发痕迹 / 已记账无存档 / 存档没 MID）。
5. 新目录 `out/mail-20261209/sent/` + `sent/README.md`（存档格式）。README **故意不含真系列名与真 MID**，否则它会成为「不写存档也能过门」的假绿夹具。

> 入库口径：`/out/*` 是项目既有约定（`.gitignore` 第 52 行，out/ 整体不入库）⇒ `gate.sh` 的改动**只在工作区**，
> 可复核的那一面 = 本报告（已入库）。要改口径请连这里一起改，不要把判据只留在 out/ 里。

## 3. 现跑读数

```
$ bash out/mail-20261209/gate.sh --refresh-guard
guard 已刷新：旧 919ff7abccb7…/76 → 新 b658823eca4a… / 77 行

$ bash out/mail-20261209/gate.sh --self-test
   (good D1 green) (good D3-未发 green) (good D3-已发 green) (good D4 green)
   (bad D3 根下外发痕迹 red as expected)
   (bad D3 已发无存档 red as expected)
   (bad D3 存档无 MID red as expected)
self-test PASS   == gate rc=0 ==

$ bash out/mail-20261209/gate.sh          # 2026-12-12T0?:??Z 现跑
ok:   D3 ping-01/ping-03/ping-04/ping-07/ping-08 … 尚未实发（5 行）
ok:   D4 台账内容不变：sha256 b658823eca4a… / 77 行
ok:   D5 ping-03 → rc=0 / ping-04 → rc=0（ping-02 CANCELLED 跳过）
== gate rc=0 ==
```

**阴性对照（不许只信 self-test 的合成夹具）**：拿真台账副本记一条 `m4-camss-v2-20261031 @2026-12-14T05:00:00Z`，
用**真的** `out/mail-20261209/sent/` 跑 `d3_scan` ⇒

```
FAIL: D3 系列 m4-camss-v2-20261031 在计划日 2026-12-14 之后已有 1 条记账（已实发），但 …/sent 里没有含 'series: …' 的存档记录
rc=1
sent_record_of m4-camss-v2-20261031 …/sent  → found=1（真目录里没有存档，README 不算）
```

⇒ 门对「记账了却没存档」有牙，且不会被文档样板骗过。

## 4. D4 guard 刷新理由（必须与台账改动同批交代）

guard 上次刷新 = 第七十七轮（`66 → 74 / 75` 行），之后台账 **76 → 77 行**的唯一变更是
`2026-12-12T00:37:30Z reply-marco-r82-20261212`（回 Marco 的长评审，真外发，账 `out/mail-r82/SENT.md`）——
即上一轮交接里那封已实发的信。刷新前后：`919ff7abccb7…/76` → `b658823eca4a…/77`。

## 5. 发信当日口径（不变，只是 D3 不再是障碍）

每封当天照旧现跑：`gate.sh`（如新记账 ⇒ 先 `--refresh-guard`）+ `send-preflight.sh` + 收件人/订阅复核；
发完写存档 **`out/mail-20261209/sent/<UTC日>-<草稿名>.md`**（`series:` / `MID:` / `Result:` 一栏如实填 SMTP 回码 / lore 链接 / 台账时间戳），
再 `send-rate.py --record`，最后 `gate.sh --refresh-guard`（记账属合法变更）。

## 6. 同轮额的预置工作（2026-12-12）

为了不让 12-14 当天变成「发现命令不对」的一轮，本轮把 5 封的**信封 + preflight 收件面脚本 + 逐条当日命令**
全部预生成并实测（不发送）：

- `out/mail-20261209/ping-day.sh <草稿名>` —— 从 CALENDAR 读 To/Cc/series，拆信封（`out/mail-r76/build-envelope.py`），
  生成 `ping-day/<草稿名>/SEND.sh`（只给 preflight G4/G8 解析收件人），并打印 1)–9) 步 + 干跑。
- 5 封全部干跑通过（收件人 7/9/8/8/5，正文纯 ASCII，In-Reply-To 在）；ping-03 用同一套命令预跑 preflight
  = `VERDICT: OK`（G5 两条 `[warn]` 为「冻结的旧文本」豁免，G4 无 REJECTED，G8 键 clear）。
- 当日清单 + 读数 = `out/mail-20261209/RUNBOOK-pings-1214-1219.md`（out/ 不入库，故这里留指针）。
- 这些**预跑读数不得当当日闸读数用**（交接硬线）：当日 `gate.sh` / `send-preflight` / 订阅三表一律现跑。
