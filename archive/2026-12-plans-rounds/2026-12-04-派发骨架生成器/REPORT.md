# REPORT: 2026-12-04 派发骨架生成器（Q6）— 验收读数

## 0. 交付件

| 件 | 行数 | 作用 |
|---|---|---|
| `scripts/round-new.sh` | 250 | `round-new.sh <slug> --lanes a,b [--date D] [--root DIR] [--dry-run] [--force]` 生成 `PLAN.md` + `gate.sh`；`selftest` 子命令 |
| `.pi/plans/2026-12-04-派发骨架生成器/gate.sh` | 92 | lane R 的可执行门（语法 / 生成结构 / 空门必红 / 不覆盖 / 用法错 ×4 / 自检 / dry-run） |
| `.pi/AGENT-OPS.md` §6 | +1 行 | 派发轮入口指针（与 `scripts/lane.sh` 并列） |

## 1. 验收读数

| # | 判据 | 命令 | 读数 |
|---|---|---|---|
| 1 | 生成器自检 | `bash scripts/round-new.sh selftest` | **18/18 PASS** |
| 2 | lane R 门 | `bash .pi/plans/2026-12-04-派发骨架生成器/gate.sh` | **rc=0**，22 项全 ok |
| 3 | 生成样张 | `bash scripts/round-new.sh 门检示例 --lanes a,b --root /tmp/x --date 2026-12-04` | 产出 `PLAN.md`（lane 表 2 行 + 不改动声明 + 复核安排 + 裁定记录）+ 可执行 `gate.sh`（`bash -n` 通） |
| 4 | 生成索引 | `python3 scripts/gen-scripts-index.py` | rc=0（新入口已注册） |

## 2. 阴性对照（门会红）

| 对照 | 做法 | 实测 |
|---|---|---|
| **空门不许绿** | 生成后不改任何判据，直接跑 `gate.sh` | **rc=1**，输出 [`FAIL] A1 未填写判据（模板占位）` ×4（2 条/lane × 2 lane）✅ |
| 未知 lane | `gate.sh --lane nosuch` | rc=2 ✅ |
| 不覆盖 | 同名同日期重复生成 | rc=1 且 `PLAN.md` 的 md5 不变 ✅ |
| `--force` | 同上 + `--force` | rc=0 覆盖 ✅ |
| 用法错 ×4 | 缺 slug / 空 `--lanes` / `2026-13-01`（不存在的日历日）/ lane 名含空格 | 全部 rc=2 ✅ |
| `--dry-run` | 生成计划 | rc=0 且**不建目录** ✅ |

## 3. 设计取舍

- **模板放 `fail` 占位而不是空函数体**：「生成了但什么也没判」的绿门比没有门更糟（验收门禁的反作弊口径）。
- **不替人决定提交面**：生成器不 `git add`；派发目录是否入库由父代理收口时定。
- **不重写历史 gate**：`.pi/plans/*/gate.sh` 已有 7 份是各轮已验收的判据，生成器只对新轮生效。

## 4. 未做

- 没有把「轮次登记」自动接进 `TASKS/NEXT.md`：那属 SSOT 写入，需要父代理裁定口径（本件只做机器可读骨架）。
- 模板不含具体判据库（A/S/X 分类的现成片段）：目前留 TODO，避免「生成即通过」的诱导。
