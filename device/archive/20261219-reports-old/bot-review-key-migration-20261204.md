# lane c —— bot-review「key 迁移债」收敛（2026-12-04 第十四轮）

**一句话结论：仓内台账的 legacy-only（迁移债）本轮开工现读数就已经是 0，不需要追加任何一行；
本 lane 的实际产出是「把收敛做成机器守得住的能力」——新增 `--migrate-keys [--write]` 子模式
（默认 dry-run、只追加、幂等）+ 64 条 self-test（含 25 条本轮新增，逐条做了变异验证）。**
台账 `versions/bot-review-handled.tsv` **本轮零改动**（sha256 前后同为
`f8c3a7f2e319ad682bb11f0ffa049ed74a44a820c1bee9bc18d2cd9d54f816a3`，与 `git show HEAD:` 逐字节一致）。

产物边界内三件：`scripts/bot-review-check.py`（改）、`versions/bot-review-handled.tsv`（未改，理由见 §2）、
本报告。

---

## 1. 现读数（先跑再说，不引用前轮）

### 1.1 审计（任务 1）

```
timeout -k 5 600 python3 scripts/bot-review-check.py --key-migration-audit --series-dir patches/upstream
rc=2   （real ≈ 4 m 20 s；数据来源 net=115）
# 汇总：台账 key 114 个；新口径命中 61；仅旧口径兑住 0；无法映射（台账 key 本轮无结论兑住）0
小结：63 个目标，未核 36，机器人结论 61 条（未处理 0：High 0 / Medium 0 / Low 0）
grep -c 'legacy-only' → 0
```

| 审计读数 | 2026-12-03 c/d 轮（任务书给的基线） | **本轮开工现读数** | 本轮结束时 |
| --- | --- | --- | --- |
| 台账 key 总数 | 112（12-03 报告口径） | **114** | 114 |
| `new-key-hit` | 5 | **61** | 61 |
| **`legacy-only`（迁移债）** | **51 / 56** | **0 / 61** | **0 / 61** |
| `unmatched`（台账 key 本轮无结论兑到） | 0 | **0** | 0 |
| 未处理（High/Medium/Low） | — | 0 / 0 / 0 | 0 / 0 / 0 |
| 审计 rc | 3（当时有未处理 Medium） | **2**（纯覆盖债） | 2 |

日志：`/tmp/lane-c-audit-before.log`（开工）、`/tmp/lane-c-audit-after.log`（收工）。

### 1.2 为什么开工就是 0 —— 债务在 12-03 22:09 那笔提交里已经还掉了

判据链（三条互不依赖）：

1. **台账里有 51 行是迁移行**：`grep -c "supersedes legacy key" versions/bot-review-handled.tsv` = **51**，
   日期列全是 `2026-12-03`。形状 = 首列新口径 key、结论列 `（迁移自旧口径 key <16hex>）`、
   处置列 `supersedes legacy key <旧key> (<系列>, <bot-mid>)`。
2. **12-03 d 轮作业件的新 key 全部在册**：`out/bot-review-20261203-d/key-migration-map.tsv`
   （表头 `new_key / legacy_key / series / level / bot_mid`，51 条数据）逐条查台账 ⇒ **51/51 命中**。
3. **git 面**：`git log -S"supersedes legacy key" -- versions/bot-review-handled.tsv` 唯一命中
   `a6f531d212`（**2026-12-03 22:09:56 +0800**）；其父 `2ee8690f4e` 含该字样 **0** 行，
   `a6f531d212` 起 **51** 行并一直保持到 HEAD。

⇒ 任务书里的「12-03 c 轮读数 51/56」是**债务还清之前**的读数；12-03 22:09 的 d 轮落账把它清零，
12-04 lane A 的报告（`archive/20261219-reports-old/bot-review-tooling-20261204.md` §3）也已记为「51/56 迁移债已清零」。
**本轮不重做已完成的事，而是把「已经收敛」变成「不会再倒退」。**

## 2. 任务 3（真跑 `--migrate-keys --write`）：跑了，追加 0 行，且**不该**追加

```
timeout -k 5 1200 python3 scripts/bot-review-check.py --migrate-keys --series-dir patches/upstream          # dry-run
rc=0  小结：key 迁移 dry-run：可迁移 0 行        台账 sha256 前后一致
timeout -k 5 1200 python3 scripts/bot-review-check.py --migrate-keys --dry-run --series-dir patches/upstream # 显式 dry-run
rc=0  同上，台账 sha256 前后一致
```

- **`--write` 未在仓内台账上执行**：`migrate_rows()` 算出的可迁移集合为空，跑 `--write` 与不跑
  对台账是同一件事（`append_ledger()` 对空集合直接返回 0、不写注释行）；而对一个**有待迁移行**的
  台账执行 `--write`，才会真正追加。⇒ 我在**夹具台账**上真跑了 `--write`（§3.2），拿到真追加读数，
  不拿空集合冒充「已验证写入路径」。
- **不为了「让报告有内容」而伪造迁移债**：本工具对 legacy-only 的定义是「新口径 key 不在台账、
  **且旧口径 key 在台账**」。当前台账里剩下的 53 个旧形状 key 属于第三种情况 ——
  它们是迁移行的「历史别名」，其对应结论的新口径 key 已在册，因此**不是债**，
  是「12-03 决定不删 legacy 行」的遗留冗余（`reports/bot-review-sweep-20261203-c.md` §4 的 P1
  明确写了「本轮不删 legacy 行」，因为变异 4 当时还没锁「新口径必命中」）。
  把这 53 行判成「待迁移」会是假读数：它们既不需要新 key（已有），删除又不属于本 lane 授权
  （本工具只许追加）。**这条属于「不可机械迁移」范畴的不是 0 条 legacy-only，而是这 53 行 legacy
  别名**；逐条理由 = 上面这一句 + 它们与 51 条迁移行一一对应（`grep -o "supersedes legacy key [0-9a-f]*"`）。
- 台账里另有 5 行 12-04 的新登记（panel v6 / sti-dvo 等），与本债无关，未触碰。

## 3. 新子模式：`--migrate-keys`（默认 dry-run）/ `--write` / `--dry-run`

实现（`scripts/bot-review-check.py`）：

| 面 | 入口 | 语义 |
| --- | --- | --- |
| 纯函数 | `migrate_rows(findings, done_keys)` | 只算清单、不读写台账、不联网：`[新key, 旧key, 系列, 结论一句, 处置, 日期]`，按新 key 去重、按（系列,评级,正文）排序 |
| 写 | `append_ledger(ledger, rows)` | `open(...,"a")` 只追加；追加段前写一行注释（来源命令 + 本轮日期 + 行数）；**去重只看磁盘现态** |
| CLI | `--migrate-keys` | 打印「旧key→新key→系列→评级」+ 小结，**零写入**，rc=0 |
| CLI | `--migrate-keys --write` | 才落盘；`# 已追加 N 行（重复跑同一台账 = 0 行；台账只追加，旧行不动）` |
| CLI | `--dry-run` | 显式只读；**与 `--write` 同时给时按 dry-run 处理**（保守取不写） |
| CLI | 单独 `--write` | 拒用 rc=2（其余路径不应写台账） |
| 审计侧 | `--key-migration-audit` | legacy-only>0 时在 stderr 逐条点名 `legacy-only 旧→新（系列/评级）` + 一行「⇒ 收敛：`--migrate-keys`」 |

**刻意不做的事**：`unhandled`（两口径都不在台账）不进迁移清单。是否算「已处理」是人的裁决，
工具把自己写成台账 = 替人把红洗成绿。key 为 None（无评级行的普通机器人回帖）同样不进 —— 没有新口径 key 可写。

### 3.2 写入路径的真读数（夹具台账，`--write` 真跑）

仓内台账没有债，所以写入路径在**造出来的债**上验证。夹具生成器 =
`sh /tmp/fixture-legacy-only.sh /tmp/ledger-legacy-only.tsv`：把台账里 51 条迁移行的首列换回
它们处置列记着的旧 key（= 12-03 22:09 落账之前的真形状），得到 **21 条 legacy-only**
（该系列 `nt36536-ts-20261201` 覆盖其中 21 条）。

| 步骤 | 命令（节选） | 读数 |
| --- | --- | --- |
| 迁移前审计 | `--key-migration-audit --done-ledger /tmp/ledger-legacy-only.tsv` | `# 汇总：… 仅旧口径兑住 21 …`，`grep -c legacy-only` = **21**，rc=0 |
| dry-run | `--migrate-keys --done-ledger …` | rc=0，打印 **21 行**「旧key→新key」，台账 sha256 不变（`c6fba76c353da798…`） |
| **`--write`** | `--migrate-keys --write --done-ledger /tmp/ledger-write-test.tsv` | rc=0，`# 已追加 21 行`；台账 115 → **137 行**（=115+1 注释+21），sha `c6fba76c… → 63b72f72…`；旧行逐字保留 |
| **幂等** | 同命令再跑一次 | rc=0，`可迁移 0 行`，sha 保持 `63b72f729aadb9b8…` 不变 |
| 迁移后审计 | `--key-migration-audit --done-ledger /tmp/ledger-write-test.tsv` | `# 汇总：台账 key 84 个；新口径命中 23；**仅旧口径兑住 0**；无法映射 40`，`grep -c legacy-only` = **0** |

⇒ **legacy-only：21 → 0**（夹具面，真追加）；仓内台账面：0 → 0（无债可迁）。

## 4. 全扫回归（任务 4）：rc 与未处理计数均不变差

| 命令 | 迁移前 | 本轮结束时 | 判定 |
| --- | --- | --- | --- |
| `python3 scripts/bot-review-check.py --series-dir patches/upstream`（不带 `--done-ledger`，自动认仓内台账） | **rc=2**；63 目标 / 未核 36 / 结论 61 / **未处理 0（0H/0M/0L）** —— 与本日 lane h（35 未核）、i 轮（63/36/61/0，rc=2）同形状 | **rc=2**；63 目标 / 未核 36 / 结论 61 / **未处理 0（0H/0M/0L）** | **rc 不变（2→2）、未处理不变（0→0）** ⇒ 不变差 |
| `--self-test` | 39/39 PASS rc=0（i 轮读数） | **64/64 PASS rc=0** | +25 条断言，全绿 |

日志：`/tmp/lane-c-scan-after.{log,err,rc}`。rc=2 的成因仍是 36 个「取不到任何 MID」的覆盖债
（`ath12k-bdf-20261201`、`board-dts-*`、`camss-*`、`arm-smmu-qcom-smr-mask-20261204` 等），
属 lane b/D10 的面，本 lane 未扩大处理。

## 5. self-test：64/64，新增 25 条，逐条做过变异验证（离线，零网络）

任务书要求「至少加 2 条（dry-run 不改文件；`--write` 幂等）」，实际落 25 条（变异 9 / 9b / 9c / 10）：

| 断言 | 抓什么 | 变异验证（改坏 ⇒ 是否判红） |
| --- | --- | --- |
| dry-run（`migrate_rows`）零副作用、台账 sha 不变 | dry-run 写文件 | — |
| **CLI dry-run（无 `--write`）：rc=0、打印 1 行待迁移、台账 sha 不变** | gate X1 的单元级等价判据 | `if a.write:` → 真写 ⇒ **判红**（实测） |
| **`--dry-run` 不变量：裸跑 / `--dry-run` / `--dry-run --write` 三种调用都不写、且打印同一条映射** | 开关组合被改坏 | 去掉 `and not a.dry_run` ⇒ **判红**（实测） |
| CLI `--write` 真追加 1 行、旧行逐字保留 | 追加变重写 / 旧行丢失 | `open(...,"w")` ⇒ **3 条同时判红**（实测） |
| **CLI `--write` 幂等（sha + 按 key 数）** | 重复追加 | 删 `r[0] not in have` ⇒ 由「反事实」条抓（下） |
| **反事实：`append_ledger` 连调两次 ⇒ 第一次 1 行、第二次 0 行** | 幂等去重被删 | 删过滤 ⇒ **判红**（实测 `(1,1,…)`） |
| `unhandled` 不进迁移清单 | 替人判红为绿 | 放宽成 `if not nk or not lk:` ⇒ **2 条判红**（实测） |
| `key=None` 不进迁移清单 | 写出 `None` 开头的畸形行 | 放宽 ⇒ **判红**（实测） |
| 台账形状（真件，只读）：每行 5 列且首列 16 hex | 迁移行破坏台账口径 | 删一列 ⇒ **判红**（实测） |
| 台账形状（真件）：key 无重复 | 有东西绕过去重 | 复制一行 ⇒ **判红**（实测） |
| 台账形状（真件）：本工具的迁移行只在末尾连续段 | 「只追加」被破坏 | 把追加行插到最前 ⇒ **判红**（实测） |
| 变异 10：台账只含旧 key ⇒ 审计必出 `legacy-only` 字样 + 汇总数字为 1 | **gate S1 数的就是这个字样** | 删 legacy-only 分支 ⇒ **3 条判红**（实测，含「恒 0」假绿） |
| 变异 10 阳性对照：新 key 入册后字样消失 | 收敛真能被数到 | 同上 |
| 单独 `--write` ⇒ rc=2 且不写 | 隐式写台账 | 去掉门槛 ⇒ **判红**（实测） |

**self-test 不依赖网络**（任务书硬要求）：全部走临时目录 + 假 `http`/预置缓存。
CLI 形状那几条用 `--offline` + 预置缓存文件跑子进程；`--self-test` 在断网可用面下复跑为 64/64。

顺带修掉两处会咬人的存量问题：
- 变异 8 的假 `subprocess.run` 还原后，后续 CLI 形状断言显式再取一次真件（否则变异体会静默吞掉子进程）；
- 台账形状检查的迁移行标记串从宽口径 `"key 迁移"` 收紧为 `MIGRATE_NOTE`，
  否则会把 12-03 手写的「（迁移自旧口径 key …）」旧形状误判成本工具的追加段（实测过宽即红）。

## 6. gate 与遗留

- `bash .pi/plans/2026-12-04-第十四轮-CI复验与T82收尾/gate.sh --lane c` 的本 lane 判据：
  A2 `--self-test` ok、A3 `--migrate-keys/--write` 入口存在 ok、X1 dry-run 后台账 sha 不变 ok；
  **gate 全量 rc=0（PASS）**，其中 S1 记 **SKIP（不是 FAIL）**：gate 的 `arc <= 1` 只放 rc 0/1，
  而审计的诚实非绿是 **rc=2**（36 个「取不到 MID」覆盖债）⇒ 被当成「网络/超时跑不起来」而跳过。
  本轮 gate 自己跑的那次审计（`/tmp/g14c-audit.log`）实际拿到了完整读数：
  `# 汇总：台账 key 114 个；新口径命中 61；**仅旧口径兑住 0**；无法映射 0`、
  `grep -c legacy-only` = **0**、`小结：64 个目标，未核 37，机器人结论 61 条（未处理 0）`
  ⇒ **S1 的实质判据（legacy-only=0）成立，只是 gate 的 rc 门把它跳过了。**
  这是 gate 侧的判据形状问题，本 lane 不动别人的 gate，留给父代理二选一：
  ① `arc` 改成「∈ {0,1,2} 且拿到了 `# 汇总` 行」就按 legacy-only 计数判；
  ② 或把 gate 内审计的 `timeout` 提到 900 s（审计单轮 ≈ 4–5 min：工具故意每次重取 lore）。
- 覆盖债 36（无 MID 的系列目录）与 1 条 lore 404（`m-gic-its-claim-20261024`）不变，
  属 D10/lane b 面。
- 台账里 53 个 legacy 别名 key 的清理是**删行**操作，不在本 lane 授权内（本工具只追加）；
  要清的话应新立项，并先给「新口径必命中」加 gate 级判据，否则删了会退化成假红。
