# 拆门禁耦合（二）：`.pi/plans` 扁平化 + §56 解耦（92 目录 → 34）（2026-12-12 主会话）

> **性质**：用户指令「拆门禁耦合，扁平化管理；几个 warn 也要拆」的第二批（第一批 = WARN 登记台账，
> `reports/warn-register-decoupling-20261212.md`）。写面 = `.pi/plans/`（归档 58 目录 + 新 README）、
> `scripts/doctor/56-plans-hygiene.sh`、`scripts/doctor/58-doc-sink.sh`、`TASKS/next/T82.md`（1 行指针）、`.pi/README.md`（1 行）。
> **零设备写、零外发、零构建**。

---

## 0 读数

| 量 | 前 | 后 |
|---|---|---|
| `.pi/plans/` 目录数 | **92**（72 日期前缀 + 19 `lane-*` + `s2-74`） | **34**（19 `lane-*` + 14 近期轮次 + `s2-74`） |
| `.pi/plans/` 单层 md | 49 | 50（+ `README.md` 口径说明） |
| 一次归档 | — | **58 个** 2026-12-03 → 12-09 轮次目录 → `archive/2026-12-plans-rounds/`（`MANIFEST.tsv` +58 行） |
| §58 文档下沉判据 | **A6/A7/X2 全部 `[warn] SKIP`**（canary 随归档走丢 ⇒ 判据实际已死） | **A6 2 份已退役 / A7 rc=0 missing=0 / X2 删行 ⇒ rc=1 印 MISSING**（真跑绿） |
| `check-doctor` | FAIL=0 / WARN=0 | **FAIL=0 / WARN=0**（墙钟 11.0 s） |
| `check-doc-assets` | PASS | **PASS**（263 文件 / checked 2557 / missing 0） |

---

## 1 拆的是什么耦合

`.pi/plans/<slug>/` 这套形状把**三件事绑死**在一起：

1. **派单正文**（`PLAN.md`）、2. **一次性验收脚本**（`gate.sh`，71 份）、3. **§56 门的判据本身**
   —— §56 当年要求「每个目录必须有 PLAN.md + 可执行 gate.sh」⇒ **想少造一层目录，就得先改门**。

而 `gate.sh` 是一轮跑完即弃的脚本，却会被 `check-doc-assets.sh` / §45 B 层一并扫描，成为管理面体积大头；
更糟的是**归档会悄悄杀判据**：§58 的 canary 基线写在 `.pi/plans/2026-12-07-第四十三轮/baseline/D10.md`，
本轮归档后 A6/A7/X2 立刻全变 `[warn] SKIP`（判据在，但永远跑不到）。

## 2 改了什么

### 2.1 §56 新增 A4（扁平化，只拦「新造」）

```
A4 日期前缀目录（YYYY-MM-DD-*）若 mtime ≥ FLAT_SINCE（默认 2026-12-13，PLANS_FLAT_SINCE 可覆盖）
   ⇒ FAIL，提示改为单层 .pi/plans/<同名>.md
```

- 历史目录不动（不会因为规则上线就批量变红）；
- `lane-*`（19 个常设工作面）/ `s2-74`（跨轮工具链方案）不受限 —— 它们是长期单例，不是轮次；
- **新增 X5 反作弊**：假树里造「mtime=2026-12-20 的日期目录」⇒ 必红；造「mtime=2026-01-01 的同名目录」⇒ 不得误红。
  实测 `--selftest` = **X1–X5 全 5 条通过**。

### 2.2 归档 58 个历史轮次目录

`2026-12-03` → `2026-12-09`（无重名冲突，`archive/2026-12-plans-rounds/` 下已存在的不重复搬）：

```bash
python3 - <<'PY'   # 实际执行的等价脚本
import os, glob, shutil
todo = [s for s in (os.path.basename(p.rstrip('/')) for p in glob.glob('.pi/plans/*/'))
        if '2026-12-03' <= s[:10] <= '2026-12-09']
# mv 到 archive/2026-12-plans-rounds/<slug>/，MANIFEST.tsv 追加 "dir<TAB>files"
PY
```

指针影响实测：扫描面（`TASKS/6 章 + dim + next + patches README + INDEX/DEVICE/PITFALLS/RESOURCES`）里
引用这批目录的只有 **1 处**（`TASKS/next/T82.md:171` 的 `gate.sh` 路径）⇒ 已同步改为
`archive/2026-12-plans-rounds/2026-12-08-第六十轮/gate.sh`。历史档（`TASKS/sessions/**`）按「不改写历史文档」纪律不动。

### 2.3 §58 的 canary 判据解耦（顺带把死判据救活）

| 项 | 前 | 后 |
|---|---|---|
| `CAN_BASE` | `.pi/plans/2026-12-07-第四十三轮/baseline/D10.md` | `archive/2026-12-plans-rounds/2026-12-07-第四十三轮/baseline/D10.md` |
| A6 扫描面 | `.pi/plans/*/checks/sink_d10.py` | 再加 `archive/2026-12-plans-rounds/*/checks/sink_d10.py` |

**判据本体一行未改**（仍要求「点名已退役 + 写取代者 + 执行 rc=2」、「A7 = rc=0 且 missing=0」、「X2 删一行必 rc=1 印 MISSING」），
只是把「扫哪个根」与目录形状解耦。改后 §58 从 **3 条 SKIP** 变成 **A6 2 份 / A7 missing=0 / X2 判别力在** —— 判据复活。

### 2.4 口径落盘

- 新 `.pi/plans/README.md`：新轮次 = 单层 md（正文含目标/lane 表/验收/回退；一次性判据写 `## gate` 代码块，
  不入库可执行件）；常设 `lane-*/` 仍允许目录；归档流程与检查命令。
- `.pi/README.md` 的 `plans/` 行更新（指向上面这份口径 + §56 A4 机检）。

## 3 复跑

```bash
bash scripts/doctor/56-plans-hygiene.sh --selftest   # X1–X5（假树，不碰真目录）
bash scripts/doctor/56-plans-hygiene.sh              # 34 目录 + 50 md，A1–A4 全绿
timeout -k 10 600 bash scripts/check-doctor.sh       # FAIL=0 / WARN=0
timeout -k 10 180 bash scripts/check-doc-assets.sh   # PASS: missing=0
sed -n '/== 58\./,/59\./p' <(bash scripts/check-doctor.sh)   # A6/A7/X2 应为 [ok]
```

## 4 下一批（按「麻烦的往后排」）

1. `scripts/` 15 个子目录拍平（doctor 65 个门除外？需先定口径：`scripts/doctor/` 是 check-doctor 的装配面，拍平会改 `ALL`/`FAST` 与 §24 生成器分组）。
2. `.pi/sessions/` 1.2 G 归档（`RESOURCES/README.md` §3 策略）。
3. 14 个近期轮次目录（12-10 → 12-12）待其所在轮次收口后再拍平。
