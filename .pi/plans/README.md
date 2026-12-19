# .pi/plans/ — 派单与轮次计划的**扁平**目录

> 2026-12-12 起（用户指令「拆门禁耦合，扁平化管理」）：
> **新轮次 = 一个单层文件 `.pi/plans/YYYY-MM-DD-<slug>.md`，不再造目录、不再带 per-plan `gate.sh`。**

## 为什么

到 2026-12-12，本目录堆了 **92 个目录**（其中 72 个是日期前缀的轮次目录、71 个各带一份一次性 `gate.sh`）
+ 54 个单层 md。这带来三处耦合：

1. **形状耦合**：`scripts/doctor/56-plans-hygiene.sh`（§56）当年要求「每个目录必须有 `PLAN.md` + 可执行 `gate.sh`」
   ⇒ 想少造一层目录就得先改门，想加一句说明也得先造目录；
2. **门禁重复**：每个轮次的 `gate.sh` 是一份一次性验收脚本，跑完即弃，但会被 `check-doc-assets.sh` / §45 B 层
   一并扫描，成为「管理面体积」的大头；
3. **指针漂移**：搬动目录会让 `TASKS/**` 里的 `.pi/plans/<slug>/PLAN.md` 断链（本轮归档 58 个时就改写 1 处）。

## 现行口径

| 情形 | 写法 |
|---|---|
| 某个轮次/批次的派单 | `.pi/plans/YYYY-MM-DD-<slug>.md`（单文件；正文 = 目标 / lane 表 / 验收 / 回退） |
| 验收判据 | 优先复用 `scripts/doctor/**` 已有子门；一次性判据写进 md 的 `## gate` 代码块（人读 + 可复制执行），**不入库可执行件** |
| 常设工作面 | `lane-*/` 目录仍允许（长期单例：`PLAN.md` + 可选 `gate.sh`；§56 的 `lane-*` 豁免） |
| 工具链方案（`s2-74/` 一类） | 目录允许（跨多轮共用），但不再新建 |

§56 的 A4 判据：**mtime ≥ 2026-12-13 的日期前缀目录 ⇒ FAIL**（提示改为同名 `.md`）。
历史目录不动；要清理时整目录搬到 `archive/2026-12-plans-rounds/<slug>/` 并在其 `MANIFEST.tsv` 追加 `dir<TAB>files`。

## 已归档

2026-12-12 归档 **58 个** 2026-12-03 → 2026-12-09 的轮次目录 → `archive/2026-12-plans-rounds/`
（`MANIFEST.tsv` 已追加 58 行；`TASKS/next/T82.md` 的 `gate.sh` 路径同步改为 archive 路径）。
现存目录 = 19 个 `lane-*`（常设）+ 14 个 2026-12-10 → 12-12 的近期轮次 + `s2-74`。

2026-12-19 归档 **14 个** 2026-10-07 → 2026-11-20 的单层旧计划 md（零活跃引用、已闭环轮次）→ `archive/2026-12-19-retired-plans/`
（判据与逐件 `MANIFEST.tsv` 在该目录 `README.md`；同批有活引用的旧计划一律未动，逐条列在那里）。

## 检查

```bash
bash scripts/doctor/56-plans-hygiene.sh            # A1–A4 + W1
bash scripts/doctor/56-plans-hygiene.sh --selftest # X1–X5（假树，不碰真目录）
```
