# 精简第三轮：TASKS/sessions 指针迁移与出仓 — lane c — 2026-12-05

> 任务：`.pi/plans/2026-12-05-第二十轮-limbus三键-ATL默认档-sessions指针-DTS-delta/PLAN.md` §2 lane c。
> 承接 `reports/trim2-20261205.md` §8「182 篇孤儿门载重 sessions 件留仓」的**下一步真解法**：先把指针上移，再出仓。
> 不 commit；所有外部命令套 `timeout -k`；开工基线 `git status --short` 仅本轮 plan 目录 untracked，无他人改动混入。

## 0. 载重判据（怎么算出「哪批 sessions 不能直接移」）

- 判据脚本 = `scripts/reports-orphan-check.py`（`check-doctor` 内嵌）。`--check` 的判据刻度 = `all`：
  语料 = 7 个角度 `README.md` + 各角度**顶层** `*.md` + `TASKS/{sessions,next}/**.md[.gz]`（**注意：`TASKS/dim/*.md` 不在语料里**，
  本轮实测加进 dim 的指针行不改变 `top`/`all` 刻度读数，故指针落点改用与 trim2 先例一致的 `TASKS/sessions/README-*.md`）。
- 载重算法：用该脚本 `scan(root,'all')` 取每篇 `reports/*.md` 的合规指针行位置；**全部命中都在 `TASKS/sessions/` 内**的报告
  = 534 篇，涉及 187 个 sessions 件。
- 出仓白名单再收窄：sessions 件凡被 `INDEX.md`/`TASKS/{README,G1,G2,NEXT,GAPS,ANDROID-COMPAT,UPSTREAM}.md`/
  `TASKS/dim/*`/`TASKS/next/*`/`DEVICE/README.md`/`PITFALLS/README.md`/最新 `reports/upstream-status-*.md`
  （即 `check-doc-assets.sh` 的扫描面）反查基名命中的，**留仓不移**（主干不动，不能制造死链）⇒ 留 42 篇。
- 最终出仓 = 206 篇 − 42 留仓 = **164 篇**；其中 134 篇是载重件（其承载指针的 327 篇 reports 需要迁移指针），
  其余 30 篇是既非载重、又无扫描面引用的纯沿革孤儿。

## 1. 指针迁移（先上移，后出仓）

- 327 篇 reports 的指针按主题分 13 节、**逐条一行**（每行 1 篇 + 一句真用途）上移到 **`TASKS/sessions/README-trim3.md`**（留仓）。
- 两个实测出的判据坑（都已绕开，写下来给后续轮）：
  1. 反作弊 4（用途句去重）按 **hit 计数**不按行去重：一行点 ≥4 篇时同一用途句计 ≥4 次 ⇒ 整行作废
     （所以 trim2 时代「一行 ≤4 篇」里第 4 篇其实也悬）。本轮改为**每行 1 篇**。
  2. 子串误命中：仓里存在 `archive/20261219-reports-old/triage-20261202.md` 这类「是别的报告名后缀」的件名，聚合行会把短名也算 hit。
     每行 1 篇后此问题不影响判绿，但用途句 uniqueness 仍按「含报告名」构造，天然唯一。
- 硬线遵守：**没有删任何指针**；164 篇出仓件的指针要么上移为指向实存 reports 的合规行，
  要么在出仓件自身头部/归档 README 写明「已出仓 → `~/elden-cache/trim3/20261205/TASKS/sessions/`」。

## 2. 出仓

- 前：`TASKS/sessions` 206 篇 / 1,261,778 B（`du -sb`）。
- 后：**43 篇 / 573,852 B**（42 留仓 + 新增 `README-trim3.md`）。
- 出仓：**164 篇 / 687,926 B（≈0.66 MB，`du -sb` 含归档 README 为 688,239 B）**
  （首轮 doctor 读到 2 孤儿 = 本报告未落指针 + 同轮 lane d 新报告；均已补合规指针，见 §4。）
  → `~/elden-cache/trim3/20261205/TASKS/sessions/`（mv，禁 rm；归档目录留 `README-ARCHIVE.txt` 一句指针）。
- 账：`versions/trim3-20261205.tsv` 164 行（`relpath\tbytes\tsha256\tmtime`），bytes/sha256 按出仓前工作树逐件计算。
- 指针落点（file:line）：`TASKS/sessions/README-trim3.md` —— 头注 §1–§3 行 + 13 个主题节（§ D2/D4/D24/D3/D20/D7/D8/D10/D5/D11/D12/D9/D6 各节）共 329 条指针行（327 篇迁移报告 + 本报告 + lane d 报告），每行 1 篇 + 一句真用途。

## 3. 孤儿门前后（命令与读数）

| 时点 | 命令 | 读数 |
|---|---|---|
| 迁移前（= HEAD 状态） | `python3 scripts/reports-orphan-check.py --check` | `[all] ORPHAN=0`（1148 篇全有指针，指针大量落在待出仓 sessions 件里） |
| 指针上移后、出仓前 | 同上 | `[all] ORPHAN=0`（top/readme 刻度不变，验证 dim 不在语料的判断） |
| **出仓后（终值）** | 同上 | **`CHECK OK: all 刻度 0 孤儿（1148 篇全部有角度层合规指针）`，rc=0**（含本报告后为 1149 篇，同样 0 孤儿） |

## 4. 四条门读数（落盘后终值）

| 门 | 结果（报告落盘后终值复跑） |
|---|---|
| `python3 scripts/reports-orphan-check.py --check` | rc=0，`CHECK OK: all 刻度 0 孤儿（1150 篇全部有角度层合规指针）` |
| `bash scripts/check-doc-assets.sh` | rc=0（`checked=1539 missing=0 skipped=109 files=91`） |
| `bash scripts/check-doctor.sh` | rc=0 / FAIL=0（首轮 rc=1 的三条：`scripts/README.md`、`reports/README.md` 过期 → 各自生成器重生成后清零；同轮 lane d 新报告一度成孤儿 → 指针落 `TASKS/sessions/README-trim3.md:13` 后清零） |
| `docs-health --brief` | `0 FAIL / 0 WARN / 0 NOTE · 180 个文档 · 14 个项目`，rc=0 |
| PITFALLS 台账行 | `grep -c '^| [0-9]' PITFALLS/README.md` = **469（前后同值）** |
| 本轮 gate | `bash .pi/plans/2026-12-05-第二十轮-…/gate.sh --lane c` **rc=0**（C1–C6 全 ok，含阴性对照判红） |

另：出仓件 sha 抽验 1 件（`2026-10-17-T3T4重建链与T6T7收口.md`）与 tsv 一致。

## 6. 回滚

- 预览：`bash scripts/trim3-20261205-rollback.sh --dry-run`（实测：账 164 行，本次移动 164，双侧缺失 0）。
- 执行：`bash scripts/trim3-20261205-rollback.sh`（幂等：已在仓的跳过；按 tsv 逆序 mv 回仓根；`bash -n` 过）。
- 代码/文档改动回滚：`git checkout -- TASKS/sessions/README-trim3.md` 并删除本报告、tsv、回滚脚本（均未 commit）。

## 7. 未做项与原因

- 42 篇 sessions 留仓：被 `check-doc-assets` 扫描面（含 INDEX/TASKS 主干/dim/next）引用，主干本轮不许动；
  其中 32 篇同时是载重件，留仓即保住其承载的 reports 指针，无需迁移。
- `INDEX.md`/`TASKS/README.md`/`TASKS/NEXT.md` 主干：本轮口径外（父代理收口）。
- `TASKS/dim/*.md` 未改动：实测不在孤儿门语料里（§0），写了也不计数，按「最小改动」放弃。

## 8. 时间戳

- 2026-12-05（lane c 执行窗口内，设备零接触、零外发、零 commit）。
