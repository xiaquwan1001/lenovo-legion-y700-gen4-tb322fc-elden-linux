# lane DOC（第三十八轮）— §7 增量叙事逐字下沉

- 任务：`.pi/plans/2026-12-06-第三十八轮/PLAN.md` §DOC 任务要点（`TASKS/UPSTREAM.md` 83 352 B → ≤72 000 B，只搬不删）。
- 写入面（本 lane 全部改动，4 条）：`TASKS/UPSTREAM.md`（M）、`TASKS/sessions/2026-12-06-§7增量叙事下沉.md`（新建）、
  `reports/doc-trim5-20261206.md`（新建）、本文件。**无 `git add` / `git commit`**、未碰 `scripts/`、未碰 `TASKS/README.md`、未碰 `TASKS/HUMAN.md`。
- 时间：2026-12-06 14:4x–15:0x UTC。

## 1. 结果（体量）

| 指标 | 前 | 后 | Δ | 门限 |
|---|---|---|---|---|
| `TASKS/UPSTREAM.md` | 155 行 / 83 352 B（基线 sha256 `e02a3537ef…`） | **130 行 / 66 054 B**（sha256 `c29d1f2cad…`） | −25 行 / −17 298 B | D2a ≤72 000 ✅（余量 5 946） |
| 归档件 | — | **77 行 / 19 563 B**（sha256 `3c0b83e799…`） | +19 563 B | D2b ≥11 000 ✅ |
| 搬走正文 | — | 9 段 / 34 行 / **17 937 B** | — | 只搬不删 |
| 指针 | — | 9 行 × 71 B = 639 B | — | 形态 `> ⟪已下沉：TASKS/sessions/2026-12-06-§7增量叙事下沉.md⟫` |

搬走区间（原文行号，含端点）：`29`；`31-33`；`35-36`；`38-44`；`46`；`79`；`81-83`；`85`；`99-113`。
指针落点（新 §7 行号）：29 / 31 / 33 / 35 / 37 / 70 / 72 / 74 / 88。

## 2. 逐字证明（命令与原始输出）

```
$ python3 .pi/plans/2026-12-06-第三十八轮/checks/lines_kept.py \
    .pi/plans/2026-12-06-第三十八轮/baseline/TASKS-UPSTREAM.md \
    TASKS/UPSTREAM.md "TASKS/sessions/2026-12-06-§7增量叙事下沉.md"
行多重集校验通过：基线 155 行全部在 新§7∪归档 中按次数找回
rc=0

$ python3 .pi/plans/2026-12-06-第三十八轮/checks/rows_kept.py \
    .pi/plans/2026-12-06-第三十八轮/baseline/TASKS-UPSTREAM.md TASKS/UPSTREAM.md
台账行 23 条全部逐字留在活动文件
rc=0
```

逐段 sha256（原段 == 归档件里同一连续子串，9/9 全等；明细见 `reports/doc-trim5-20261206.md` §3），
另做两条一次性对账：① 删除多重集(34 行) == 搬走多重集(34 行)；② 新增行只有 1 种内容 × 9 = 指针行。

## 3. gate（原命令，rc=0）

```
$ bash .pi/plans/2026-12-06-第三十八轮/gate.sh DOC; echo rc=$?
ok:   D1 行多重集校验通过：基线 155 行全部在 新§7∪归档 中按次数找回
ok:   D2a §7 66054 B ≤ 72000
ok:   D2b 归档 19563 B ≥ 11000
ok:   D3 台账行 23 条全部逐字留在活动文件
ok:   D4 保留口径：投递口径
ok:   D4 保留口径：归档复核口径
ok:   D4 保留口径：上游化规则/违例清单
ok:   D4 保留口径：## 发信频率政策
ok:   D4 保留口径：## 指针（
ok:   D4 保留口径：M 系列的当前状态只读上面
ok:   D4 保留口径：Mark Brown 对 `widgets` 措辞
ok:   D5 归档头含：基线
ok:   D5 归档头含：sha256
ok:   D5 归档头含：回滚
ok:   D5 归档头含：TASKS/UPSTREAM.md
ok:   D6 docs-health rc=0（docs-health: 0 FAIL / 0 WARN / 0 NOTE · 183 个文档 · 14 个项目）
ok:   D7 check-doc-assets rc=0
ok:   边界：无无人认领的写入（本 lane 命中 4 条自有路径）
== gate DOC: FAIL=0 ==
rc=0
```

### 3.1 途中的 gate 面缺陷（已由 L0 修掉，本 lane 未改 gate.sh）

内容面一直全绿；首跑 rc=1 的红项**不是本 lane 越界**，而是 L0 写的 gate.sh 两处缺陷（已报 L0，L0 裁定由他改、已改）：

1. `boundary_check` 只 `tr -d '"'`，而 git 默认 `core.quotePath=true` 把 `§` 转义成 `\302\247` ⇒ 与 gate 里写死的
   UTF-8 `ARCHIVE` 永不相等。修法（L0）= `git status` 强制 `core.quotePath=false`。
2. 四条 lane 共享同一工作树、收尾才统一提交 ⇒ 按 lane 各自比对会把别人的写入误判成自己的越界。
   修法（L0）= 改成「全局归属门」：路径属于本轮任一 lane 即放行，只有真正无人认领的写入（`scripts/`、`TASKS/README.md` …）才 FAIL。

首跑（修前）读数为：D1–D7 全绿，仅
`FAIL: 越界写入：TASKS/sessions/2026-12-06-\302\2477\345\242\236…md（不在 DOC 边界内）` =
缺陷 1 的转义形态；抹平缺陷 1 后变红的 4 条全是其它 lane 的件（`versions/mail-subscriptions.tsv`、
`reports/droidloom-t110-106-reply-r38-20261206.md`、`reports/artifacts/send-preflight/wcn7861-bt-v4-…txt`、
`.pi/plans/…/lanes/T110/LANE.md`）= 缺陷 2。本 lane 写入面（`git status --porcelain -uall`，只算自有 4 条）：

```
 M TASKS/UPSTREAM.md
?? TASKS/sessions/2026-12-06-§7增量叙事下沉.md
?? reports/doc-trim5-20261206.md
?? .pi/plans/2026-12-06-第三十八轮/lanes/DOC/LANE.md
```

## 4. 其它门禁读数（原始输出）

```
$ python3 ~/.pi/agent/bin/docs-health --brief; echo rc=$?
docs-health: 0 FAIL / 0 WARN / 0 NOTE · 183 个文档 · 14 个项目
rc=0

$ bash scripts/check-doctor.sh --only 15; echo rc=$?
== 15. 时间序健康（INDEX §0 核对日期 vs 最新会话证据） ==（0.039s）
  [ok]   INDEX.md §0 现在一页存在，核对日期 = 2026-12-06
  [ok]   INDEX §0 未落后于最新会话证据（最新 = 2026-12-06）
  [ok]   跨文档一致：INDEX §0 与 DEVICE §1.1 首条都指向 vk200
== 汇总: FAIL=0  WARN=0  墙钟=0.046s（预算：单门 16s / 总 20s，只 WARN） ==
rc=0

$ bash scripts/check-doc-assets.sh; echo rc=$?
checked=1571  missing=0  skipped=77  files=95
PASS: 文档引用的资产路径全部存在
rc=0
```

## 5. 保守未搬（防越权裁定）

`3-14`（暂停/恢复条件 = 现行投递口径本体）、`49-50`（停手留档 + T82 处置 + 口径更正）、`54`（含「漂移 5 条待逐行合并本表」未闭待办）、
`55`（残项核定）、`155`（紧邻频率政策节尾，含 `--allow-verbose` 豁免复跑口径）—— 五处「像叙事实带裁定/待办/口径」的行原样留在 §7。

## 6. 待 L0 裁定

1. ~~gate 面缺陷导致 rc≠0~~ ⇒ 已裁定并已由 L0 修 gate.sh（quotePath 强制 false + 改全局归属门），本 lane 复跑 **rc=0**（§3）。
2. 若决定再收一轮 §7：§5 里那五处（`3-14`/`49-50`/`54`/`55`/`155`）可按 L0 裁定继续下沉（届时需追加区间到同一归档件或另开一件）。
