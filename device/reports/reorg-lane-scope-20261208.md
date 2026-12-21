# 报告：lane 写者边界判据机械化（2026-12-08 · lane worker）

> 任务 = 把「lane 只能写自己白名单内的文件」从 10+ 份手写正则（`reports/reorg-gates-20261208.md` §1.2 ⑨）
> 压成**一个机械判据**：一张归属/禁区表 + 一个真值脚本 + 一支 doctor 子门。判据口径 = `.pi/CONCURRENCY.md` §1（写者边界）。
> 交付件（本报告随每步追加，防断流丢成果）：
> 1. `versions/lane-scope.tsv` —— lane ↔ 路径 glob 归属/禁区表（唯一真值，43 行）
> 2. `scripts/lane-scope-check.py` —— 判据本体（`--base/--lane/--allow/--json/--selftest`）
> 3. `scripts/doctor/55-lane-scope.sh` —— check-doctor 子门（A 静态 + S 真跑）
> 本文件**没有改** `scripts/check-doctor.sh`（父会话接线，任务硬要求）。

## 0. 现状（开工读数，先查后改）

| 项 | 读数 | 命令 |
|---|---|---|
| 工作区 | 开工干净 | `git status --porcelain \| wc -l` → 0 |
| 手写白名单越界判据的轮次门 | 6 个 `gate.sh` 各写一份 `status --porcelain` | `grep -rl 'status --porcelain' .pi/plans/*/gate.sh .pi/plans/*/gates/*.sh \| wc -l` |
| `scripts/` 内现成实现 | 0 | `grep -rl 'lane-scope' scripts/`（开工前空） |
| doctor 子门数 | 54 登记（`_lib.sh`/`ab-bench.sh` 不计；55 号段空闲） | `scripts/check-doctor.sh --list \| wc -l` |

## 1. 步 1：`versions/lane-scope.tsv`（归属/禁区表 = 唯一真值）

- 表头 `lane<TAB>path_glob<TAB>note`，**43 行数据**（要求 ≥8），每行 note 写「为什么这条这么划」。
- lane 列三态（机械语义，实现见 checker 的 `judge()`）：
  - `ssot`（**16 行**）= 硬禁区。领域层 SSOT／入口契约／提交纪律：只有父会话能写，**任何 `--allow` 都开不了**。
  - `parent`（6 行）= 父会话默认归属（软）。父会话直接写，lane 只有派单 `--allow` 显式列出时才能写。
  - 角色（6 个：`physical-exec`/`doc-audit-lead`/`mail-io`/`code-boundary`/`impl-worker`/`verify-worker`）= 该角色常设可写区。
- 切分依据（照任务给的骨架，逐条落表）：`INDEX.md`、顶层 `*.md`、`TASKS/`、`DEVICE/`、`RESOURCES/`、
  `PITFALLS/`、`.githooks/`、`versions/`、`.pi/*.md`、`.pi/settings.json`、`.pi/{agents,skills,memory,pending,host-queue,device-jobs}/`
  = **父会话专属**；`reports/`、`patches/`、`scripts/`、`archive/`、`out/`、`probes/`、`reference/` …
  = **按 lane 派单开**（各挂到日常写它的角色名下）。
- `.pi/plans/**` 为什么归 `parent`（软）而不是 `ssot`（硬）：计划目录里的 `gate.sh`/`gates/*.sh` 是
  **一次性轮次件**（轮次结束即归档），设成硬禁区会卡住派工；但它也不是 lane 的长期产物区
  （长期结论写 `reports/`，否则 `33-reports-orphan` 找不到引用）⇒ 默认父会话、派单可开。理由也写进表头与 55 的门头注释。
- 表里**没有**的路径 = 未登记 ⇒ 一律判红（fail-closed）。故意留空的是真·休眠区
  （`env-pass/`、`bootslot-b/`、`restore-259/`、`runbook`/`waydroid-ota/` 一类），要写就先登记。

## 2. 步 2：`scripts/lane-scope-check.py`（判据本体）

判据（无启发式）：改动集合 = `git diff --name-only -z --no-renames <base>` ∪ `git status --porcelain -z -uall --no-renames`，
逐条按表序取**第一条**命中的行定归属；`--lane parent` 时任意登记行合法，`--lane <角色>` 时本角色行 ∪（`--allow` ∩ 非 ssot 行）合法。
退出码：0 = 无越界 / 1 = 有越界 / 2 = 判据未核（无 git、base 不存在、表坏）。

自测（3 正 3 负，含「白名单外文件」必红 = 任务硬要求）：

```
$ python3 scripts/lane-scope-check.py --selftest
ok(S): P1 干净工作区 rc=0
ok(S): P2 本 lane 登记行（reports/**） rc=0
ok(S): P3 --lane parent 写 impl-worker 段 rc=0
ok(S): N1 白名单外文件（dl-cam/dump.bin） rc=1，理由=unregistered
ok(S): N2 ssot 硬禁区（--allow 也不能开） rc=1，理由=ssot
ok(S): N3 同状态 --lane parent 回绿 rc=0
SELFTEST OK（3 正 3 负，含「白名单外文件」必红）
rc=0
```

夹具 = 临时 `git init` 仓（1 次 commit + 1 次 checkout 复位）+ 临时表，真仓/真表**只读**。

glob 边界实测（`*` 不跨 `/`、`**` 跨层、`?` 单字符）：

```
reports/*      reports/a.md            True
reports/*      reports/sub/a.md        False
reports/**     reports/sub/a.md        True
out/mail-*/**  out/mail-20261208/x.log True
*.md           sub/a.md                False
```

改名（`git mv`）实测 = 删旧 + 加新两条，两条都要授权（`--no-renames` 保证不吞掉旧路径）：

```
$ (临时仓) python3 .../lane-scope-check.py --lane impl-worker --allow 'scripts/**'
lane-scope: base=HEAD lane=impl-worker 改动 2 条 / 派单白名单 1 条
合计 改动 2 / 越界 0        → rc=0
```

## 3. 步 3：`scripts/doctor/55-lane-scope.sh`（check-doctor 子门）

照 `_lib.sh` 契约（`== 55. … ==` + 两空格缩进 `[ok]/[FAIL]/[warn]`，退出码不参与判定）。
A1 表在且 ≥8 行 + `ssot` 覆盖七类 SSOT；A2 表结构（三列非空 + 未知 lane 名 warn）；A3 判据可跑；
A4 判据 `--selftest` 绿；S1 对**当前工作区**真跑 `--lane parent`（rc0 ⇒ ok 报改动条数，rc1 ⇒ FAIL 逐条点名 + 修法，rc2 ⇒ warn）；
S2 `--json` 形状（`ok/changed/violations`）在位。

```
$ bash scripts/doctor/55-lane-scope.sh
== 55. lane 写者边界（versions/lane-scope.tsv ↔ 工作区真实改动） ==
  [ok]   A1 归属表在，数据行 43 行（≥8）
  [ok]   A1 ssot 硬禁区覆盖领域层 SSOT 七类（INDEX/TASKS/DEVICE/RESOURCES/PITFALLS/.githooks/versions）
  [ok]   A2 表结构合法（每行 lane<TAB>path_glob<TAB>note 三列且非空）
  [ok]   A2 lane 列取值都在已知族内（ssot/parent/6 个角色）
  [ok]   A3 判据本体可跑（--help rc=0）
  [ok]   A4 判据 --selftest 绿（6 条样本：干净 / 本 lane 行 / 父会话 / 白名单外必红 / ssot 硬禁区 / 父会话回绿）
  [ok]   S2 JSON 形状在位；S1 当前工作区 6 条改动全在登记面内（--lane parent）
real 0m0.203s   （fast 预算内：整门 ≈0.2 s）
```

本节**不自己实现**越界判据（否则又是第二套正则）；判别力由 A4 的 `--selftest` 证明（N1/N2 两条负样本）。

## 4. 阴性对照（真跑，两次都判红，改动已清）

`touch .pi/tmp-scope-probe` 后跑：

```
$ python3 scripts/lane-scope-check.py --lane parent
lane-scope: base=HEAD lane=parent 改动 6 条 / 派单白名单 0 条
越界  .pi/tmp-scope-probe
      命中：归属表外（无一 lane 登记）
      该改的地方：父会话也在表外：把该路径登记进 versions/lane-scope.tsv 再写
合计 改动 6 / 越界 1      → rc=1

$ python3 scripts/lane-scope-check.py --lane impl-worker --allow 'reports/**,scripts/**'
lane-scope: base=HEAD lane=impl-worker 改动 6 条 / 派单白名单 2 条
越界  .pi/tmp-scope-probe
      命中：归属表外（无一 lane 登记）
      该改的地方：该路径不在本 lane 白名单、也不在任何登记区：…
越界  versions/lane-scope.tsv
      命中：ssot:versions/**（硬禁区）
      该行理由：vk 号/台账唯一真源；CONCURRENCY §3：lane 不提交 registry，父在 merge 时一并提交
      该改的地方：父会话专属硬禁区，派单白名单开不了：交给父会话写，或把需求报到父会话改派
合计 改动 6 / 越界 2      → rc=1

$ bash scripts/doctor/55-lane-scope.sh | tail -4      # 同一探针，走门
  [ok]   A4 判据 --selftest 绿（…）
  [FAIL] S1 当前工作区有 1 条改动落在归属表之外（父会话也判红 = 该路径没登记）：
         · .pi/tmp-scope-probe（unregistered）：父会话也在表外：把该路径登记进 versions/lane-scope.tsv 再写
         （修法：父会话在 versions/lane-scope.tsv 登记该路径的 lane 与 glob，或撤掉该改动）
```

删掉探针后回绿（同两条命令 rc=0，`git status` 无残留）：

```
$ rm -f .pi/tmp-scope-probe && python3 scripts/lane-scope-check.py --lane parent
lane-scope: base=HEAD lane=parent 改动 5 条 / 派单白名单 0 条
合计 改动 5 / 越界 0      → rc=0
$ bash scripts/doctor/55-lane-scope.sh | tail -1
  [ok]   S2 JSON 形状在位；S1 当前工作区 6 条改动全在登记面内（--lane parent）
```

## 5. 收尾证据

```
$ bash scripts/check-doctor.sh --fast | tail -2
  54-build-slot.sh 0.422s
  56-plans-hygiene.sh 0.382s
（汇总行：== 汇总: FAIL=0  WARN=1  墙钟=5.050s（预算：单门 5s / 总 6s，只 WARN） ==）
$ grep -c '55-lane-scope' scripts/check-doctor.sh      → 0 = 55 尚未接线（父会话待接，任务硬要求不改它）
```

本轮连续三次跑 `--fast`：FAIL=0，WARN 在 1–2 之间浮动（墙钟 4.6–5.1 s，均未破 6 s 总预算，也没进 55）。
两个 WARN 都不是本轮引入：①§8f 粗筛点名 `reports/reorg-comm-monitor-20261208.md`（同轮兄弟 lane 的新报告，
被引用即消，第二次跑时已消失）；②`38` 的「本仓主 .git worktree 主线前进」豁免行（存量 C 类，见该门头注释）。
本轮未引入任何新 WARN、未新增/修改任何已跟踪文件（`git diff --stat` 空），暂存区空。

## 6. 遗留（不在本次范围）

1. **接线**：`scripts/check-doctor.sh` 的 `ALL=`/`FAST=` 各加 `55-lane-scope.sh`（门头注释表同步一行）。
   实测整门 ≈0.2 s，进 fast 档安全（fast 现基线 4.6 s / 预算 6 s）。
2. **退役手写副本**：6 个 `.pi/plans/*/gate.sh` 里的 `status --porcelain` 白名单改成调本件
   （`python3 scripts/lane-scope-check.py --lane <本 lane> --allow <派单 glob>`），属 §3 步 5「退役一次性门」批次。
3. **`scripts/lane.sh`** 仍无越界检查；要让 lane 创建即带上判据，需在 `lane.sh new` 里记下派单 glob 再在收尾调本件（未做，等父会话定）。
