# 废弃隔离盘点（2026-12-08，只读 lane C）

> 派单 = `.pi/plans/2026-12-08-仓库重整/PLAN.md` lane C。**本轮零写既有文件**：未 `mv`、未 `git rm`、未跑写盘脚本、未碰设备、未联网；`git status` 除本文件与本 lane 的 `.tsv` 外无改动。
> 明细 = `reports/reorg-obsolete-20261208.tsv`（表头 `path/kind/refs/evidence/disposition/risk`，66 数据行）。
> **不复述** `.pi/plans/2026-12-02-仓库精简清单.md`（体量/大件/重复 sha）与 `.pi/plans/2026-12-01-文档精简候选清单.md`（文档瘦身）的结论；本件只做它们没做的面：**隔离 + 防回流**。
> 清理纪律口径 = `RESOURCES/README.md` §3（§3.1 版本控制边界 / §3.3 可清理标记）+ `INDEX.md` §2 时间序裁决。

## 判据与计量（全表同一口径）

`refs` = **活面引用计数**，命令（逐行现查，2026-12-08）：

```
grep -rlF '<path-or-basename>' --include=*.md --include=*.sh . \
  | grep -v '/\.git/' | grep -v '^\./\.pi/sessions/' | grep -v '^\./archive/' | wc -l
```

读数时点 = 2026-12-08 16:0x CST。**同一时刻 lane A 正在把 `.pi/agents/*.md` 移到 `.pi/agents/_parked/`**，所以 `.pi/missions/*.md` 那几行的 refs 会随 A 的进度再降（本件按移动前的树计量，标注在此不追改）。

两处扣减**不是放宽**，理由写死在这里：`.pi/sessions/`（941 MB 运行时 jsonl/artifacts，gitignored）会把每个字符串都算成 5–15 次命中，判「活不活」用它等于自欺；`archive/` 里的命中是**死引用**（被归档件互指），单独在 §1-A2 里判。raw 数（不扣）在同一行的 evidence 列可复算。

## §0 计数表（kind × disposition）

| kind | archive | retire-gate | banner | keep | 合计 |
|---|---|---|---|---|---|
| historical | 22 | 0 | 0 | 4 | 26 |
| superseded | 17 | 0 | 5 | 0 | 22 |
| duplicate | 1 | 0 | 0 | 1 | 2 |
| one-shot | 4 | 7 | 0 | 0 | 11 |
| dead-ref | 1 | 1 | 3 | 0 | 5 |
| **合计** | **45** | **8** | **8** | **5** | **66** |

读数（同轮实测，供 §2 排期用）：

| 面 | 读数 | 命令 |
|---|---|---|
| `.pi/plans/` 目录 | 69（48 历史轮次 / 18 `lane-*` / 1 `2026-12-08-仓库重整` / 1 `next`） | `ls -1d .pi/plans/*/ \| wc -l` |
| 历史轮次目录活面引用上界 | **7**（48 个全量扫，最大 = `2026-12-04-第八轮-派发`） | 见 tsv 第 12 行 evidence |
| `.pi/plans/` 体量 | 3.2 MB（含 15 个 `gates/`、118 个 plan-local 门） | `du -sh .pi/plans` |
| `patches/upstream/` 墓碑目录 | **54 / 138**（只剩一个 305 B `README.md` 指针） | tsv 第 44 行 evidence |
| `scripts/` 自报 RETIRED | 头注释 **54** 件 / `scripts/README.md` 只登 **35** 行 ⇒ 19 件静默退役 | `grep -rl RETIRED scripts/ --include=*.sh --include=*.py \| wc -l` |
| `TASKS` 已封账 | `T##` **32** 件（含 README）/ `D##` **9** 件 | `grep -l 已封账 TASKS/next/*.md \| wc -l` |
| `archive/` 引用 | 315 个 distinct token，**103 个不存在**（其中 53 处 = 同一个不存在的 `.pi/plans/2026-12-01-patch-dir-archive-candidates.md`） | 见 §1-A2 |
| `SESSIONS/archive` | 2026-09 6 件 1.9 MB / 2026-10 236 件 125 MB + MANIFEST 238 行 | `du -sh SESSIONS/archive/*` |

## §1 隔离后防回流：三条机检（**不新建门**，全部挂现有门）

三条都遵守「门空转比没有门更糟」的既有口径（§24/§38 头注释）：**每条必须内生阴性对照，且对照不得另写一套断言**。

### A1 · 退役脚本不得回流 —— 接 `scripts/doctor/04-retired.sh`（§4）

- 现状：§4 的判据形态已经是对的（`for p in …; do [ -e "$p" ] && bad`），只是**列表硬编码 10 条**、且不含 54 个 RETIRED 件。
- 改法：新增 `versions/retired-scripts.tsv`（列 = `path/retired_date/superseded_by/evidence`；命名照 `versions/vk-kernel-identity-retired.tsv` 惯例），§4 里把硬编码列表换成 `while IFS=$'\t' read -r p _; do …`（保留原 10 条为固定行）。零新脚本、零新 section。
- 判据：账本每行 `path` 若在活跃树重新出现 ⇒ `bad`；`git ls-files --error-unmatch` 不命中 ⇒ `ok`。
- 阴性对照（用真件造，不造假件）：`touch scripts/t14-rebuild.sh` ⇒ 必须 FAIL；`rm` 后必须 rc=0 复原。**正样本已存在**：这 54 件里 21–27 处仍有活面引用（`fix-ab-mark-successful.sh` 27 处、`android-v3-bringup-walkthrough.sh` 21 处），所以先跑这条门会**真红**——红的是「引用未改」，正是要的。

### A2 · 归档件的指针不得指向归档前路径 —— 接 `scripts/doctor/13-assets.sh`（委托 `check-doc-assets.sh`）

- 现状：`check-doc-assets.sh` 的 `default_files()` 只扫 10 类入口文档，**不扫 `patches/upstream/*/README.md`、不扫 `RESOURCES/README.md`**，所以 53 处死指针跑了三周没人发现。
- 改法：`default_files()` 加两行 —— `ls patches/upstream/*/README.md`、`printf '%s\n' RESOURCES/README.md`。**不加判据、不加文件格式**，纯扩扫描面。
- 判据：反引号里的路径必须存在（含现有「前缀命中数 >3 判 MISSING」的 2026-11-26 收紧规则）。
- 阳性对照 = **存量真缺陷**（不是造的）：`patches/upstream/*/README.md` 里 `.pi/plans/2026-12-01-patch-dir-archive-candidates.md` 53 处命中、文件不存在 ⇒ 立刻 FAIL。补好（改注记或补件）后必须 rc=0。
- 阴性对照（防假绿）：把一个墓碑 README 的指针临时改成 `archive/topics/nonexistent-x/` ⇒ 必须 MISSING；还原 ⇒ 绿。这一条同时覆盖 §2 里**所有 `mv` 动作**的死链风险：`mv .pi/plans/X archive/…` 之后，凡是 INDEX/TASKS 正文里还写旧路径的引用都会被 §13 抓到（INDEX.md、TASKS/{G1,G2,NEXT,GAPS,ANDROID-COMPAT,UPSTREAM}.md、TASKS/dim/*、TASKS/next/* 都在扫描面内）。

### A3 · 静默退役禁止（自报 RETIRED 必须有账行） —— 接 `scripts/doctor/24-scripts-index.sh`（§24）

- 现状：生成器把自报 RETIRED 归到「一次性/其它」分组，但**没有任何判据要求「退役必须有 superseded_by」**⇒ 头注释 54 件 vs README 35 行，差 19 件就是静默退役。
- 改法：§24 现有的两个反作弊块之后加一个断言块（复用同一 `_lib.sh`，~1 行 shell + 1 次 grep，实测 <0.05 s）：
  `n_hdr=$(grep -rl RETIRED scripts/ --include=*.sh --include=*.py | wc -l)`，`n_tsv=$(grep -vc '^#' versions/retired-scripts.tsv)`，要求 `n_tsv >= n_hdr`，且每条 RETIRED 头注释里的 `替代/取代/superseded_by` 关键词必须能在 tsv 对应行找到。
- 阴性对照：临时给一个活脚本头加 `# RETIRED`（不写账）⇒ `n_tsv < n_hdr` ⇒ FAIL；撤掉 ⇒ 绿。第二个反例：把 tsv 里某行 `superseded_by` 清空 ⇒ FAIL（README 里那行是「被 X 取代」，机器可比）。

### 说明：为什么 `SESSIONS/archive`、`archive/topics` 不做「防回流」

`SESSIONS/archive` 已由 §41（`41-session-archive.sh`）硬接、`mode_check` 用仓内相对路径解析 MANIFEST 238 行 ⇒ 移出即红（2026-12-06 第三十轮实测，第十八轮已回滚过一次）。`archive/topics` 被 245 处引用，其中包括 PITFALLS §0 零号纪律那条 `grep … archive/topics/*.md` 的**活命令**。两者 `keep`，不设计新门。

## §2 批次 2 执行顺序（每步含动作 + 验证命令）

前提：本批全部在 `main` 工作区 clean 时开工；每步之后跑 `scripts/check-doctor.sh --fast`（FAIL=0 才进下一步）。**顺序不可换**：先补指针的底座（B0）再做 `mv`，否则 §13 一开就一片红、分不清哪条是新破的。

| # | 动作 | 命令 | 验证 |
|---|---|---|---|
| **B0** | 先建 §1 的账与扫描面（`versions/retired-scripts.tsv` + `04-retired.sh` 读账 + `check-doc-assets.sh` 扩面 + §24 断言块） | 手写 tsv（54 行）；`edit` 三处门 | `bash scripts/doctor/04-retired.sh`（应红：引用未改）/ `bash scripts/check-doc-assets.sh`（应红 53 处）/ `bash scripts/doctor/24-scripts-index.sh` |
| **B1** | **`mv` 死指针**：53 个 `patches/upstream/*/README.md` 的判据改成现存路径（`.pi/plans/2026-12-02-仓库精简清单.md` 不适用 → 指向 `patches/upstream/README.md` + 本件 §1-A2），或补回 `2026-12-01-patch-dir-archive-candidates.md` | `for f in patches/upstream/*/README.md; do sed -i 's#2026-12-01-patch-dir-archive-candidates.md#reports/reorg-obsolete-20261208.md §1-A2#' $f; done` | `bash scripts/check-doc-assets.sh` rc=0；阴性对照：改坏一个 ⇒ MISSING |
| **B2** | **`mv` `.pi/plans/` 48 个历史轮次目录** → `archive/2026-12-plans-rounds/<原名>/`；同步 INDEX/ TASKS/next/ sessions 里的 12 处指针（引用 ≤7） | `mkdir -p archive/2026-12-plans-rounds && for d in <48 个>; do git mv ".pi/plans/$d" "archive/2026-12-plans-rounds/$d"; done` | `bash scripts/check-doctor.sh` §13 全绿；`grep -rn '\.pi/plans/2026-1[012]-' INDEX.md TASKS/*.md` = 0（sessions 例外） |
| **B3** | **`git rm` 散件**：`tablet-*` 六件 + `lanes-20261201.js` + `workflow-20261126-morning.mjs` + `2026-12-08-范式迁移批{1,2,3}.js` + `next/non-uefi-open-items.md`（先 `git mv` 进 `archive/2026-12-plans-loose/`，不直删） | `git mv .pi/plans/tablet-night-runner.sh archive/2026-12-plans-loose/ …` | `grep -rlF 'tablet-night-runner.sh' --include=*.sh . \| grep -v archive` 只剩 `scripts/host-queue.sh` 注释 → 改注释后为 0 |
| **B4** | **`mv` reports 5 件 q28 被取代件** → `archive/topics/q28-superseded/`；改 `q28-dossier-A-project-history.md`、`q28-DOSSIER.md`、PITFALLS/sessions 22/06/27 的 5~13 处指针 | `git mv reports/q28-{binary-determinism,layout-ab,orchestration,storm-bias-audit,two-layers}-2026101*.md archive/topics/q28-superseded/` | `bash scripts/check-doctor.sh --fast` FAIL=0；`grep -rn 'reports/q28-two-layers-20261010' . --include=*.md \| grep -v archive \| grep -v sessions` = 0 |
| **B5** | **`banner` 5 件**（不 `mv`，就地加「已被 NN 取代 + 现役指针」首块）：`upstream-status-20261113/25`、`upstream-recheck-20261120`、`device-status-20261119`、`d10-monitor-20261205{,-d,-e}`；另补 `archive/README.md`、`archive/topics/README.md` 两份索引 | `python3 scripts/reports-index.py --check` 后按需重生成 | 每件首 8 行含「已被 / 作废 / 现役 =」；`grep -c '已被取代' archive/20261219-reports-old/upstream-status-20261113.md` ≥1 |
| **B6** | **`git rm` 8 个 `.pi` 运行时过时件**（`missions/proxy-waydroid.md`、`lanes/2026111*-*`、`device-jobs/20261204-*`、`rambuild/manifest.tsv`、`reports/cleanup-20261119.md`、`reports/disk-audit-2026-11-15.md`）→ `archive/2026-12-pi-runtime/` | 同 B3 形态 | `.pi/agents/*.md` 里的 missions 指针改完后：`grep -rl '.pi/missions/proxy-waydroid.md' .pi/agents` = 0 |
| **B7** | **`archive` TASKS 已封账正文**：31 个 `T##` + 9 个 `D##` 正文下沉到 `TASKS/sessions/2026-12-08-封账行下沉.md`（照 `TASKS/sessions/2026-12-07-§4.0a收口行下沉-c.md` 惯例），`TASKS/next/<T>.md`、`TASKS/dim/<D>.md` 换成 1 行指针 | `mv` 后 `TASKS/next/` 只余 29 个未封账件 | `bash scripts/doctor/30-tasks-routing.py` rc=0（路由表仍覆盖 §1–§7）；`bash scripts/check-doc-assets.sh` rc=0（`TASKS/next/*` 在扫描面） |
| **B8** | **`接门` 收口**：`check-doctor.sh --full` + `--fast`；`docs-health --brief`；`python3 scripts/gen-scripts-index.py`（B0 加了 tsv 断言后 README 需重生） | — | FAIL=0；WARN 逐条归类（本轮修 / 已登记豁免） |

**风险最高的两步**：B3（`fix-ab-mark-successful.sh` 27 处引用里有 `scripts/slot-switch.sh`、`scripts/deploy-desktop-shell.sh` 两个活面 —— 退役前必须确认没有执行路径）与 B7（`TASKS/NEXT.md` 58177 B 的 §4.0a 短表与 `TASKS/next/README.md` 9941 B 的状态表是两处活面路由，只能迁正文、不能动行）。

## §3 等 L0 裁定的三件事

1. **`.pi/plans/` 48 个目录整批 `mv` 还是分批**：整批便宜（一次 §13 全绿即证），但 `2026-12-08-范式迁移批2/批3.js` 若还没跑完，那三轮目录会被搬走而 workflow 仍按 `.pi/plans/2026-12-08-*` 找 —— 先确认 `runs/` 回执。
2. **`reports/q28-*` 5 件的 `mv` 是否值得**：13 处引用里有 8 处在 `q28-dossier-A-project-history.md`（本身就是历史件）。若 L0 判「历史件互指不算活引用」，这批降级为 `banner`（成本从 13 处改指针降到 5 处加首块）。
3. **`.pi/missions/` 7 件与 lane A 的边界**：lane A 正在裁「pi 原生 missions 取代自建 missions」。本 lane 只裁了 stale 维度（`proxy-waydroid.md` 0 引用）。若 A 判整体 `retire`，本 lane 的 B6 行由 A 的行吸收，不重复执行。
