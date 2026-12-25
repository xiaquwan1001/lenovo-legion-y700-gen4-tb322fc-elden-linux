# versions/feature-registry.md — 功能注册表说明（人读入口）

> 唯一数据真源 = `versions/feature-registry.tsv`（9 列，制表符分隔；字段口径与淘汰政策写在文件头注释）。
> 机器入口 = `scripts/feature-registry.py`。本文件只做导航，不重复抄表。

## 一分钟用法

```bash
python3 scripts/feature-registry.py --help      # 用法与判据
python3 scripts/feature-registry.py --check     # 机检（只读；坏行 rc!=0）
python3 scripts/feature-registry.py --selftest  # 阳性+阴性夹具自检（临时目录，不污染仓库）
python3 scripts/feature-registry.py --list      # 列功能（id/major/state/upstream/feature）
python3 scripts/feature-registry.py --show <id> # 看单条全部字段
```

## 大版本周期轮换（默认干跑）

```bash
# 进入新大版本：先干跑列候选，再人工逐条复核
python3 scripts/feature-registry.py --prune --major 2027.01
python3 scripts/feature-registry.py --prune --major 2027.01 --apply   # 旧 major 的 active 行 -> deprecated
# 确认不再使用/被取代后退役；retired 行保留可考证，不删行
python3 scripts/feature-registry.py --retire <id> --apply
python3 scripts/feature-registry.py --check
```

- `major` = `YYYY.MM`；本轮种子全部 `2026.12`。
- `state` = `active` → `deprecated` → `retired`；`retired` 行保留原 `id` 与 `git_refs`，不删行。
- 状态变更一律加 `--apply` 才写盘；不加只打印 `DRY-RUN`。
- 每次变更后必须 `--check` rc=0；仓外构建树只在 `notes` 标注，不入 `code_artifacts`。

## 相关报告

- 本轮落地与自证读数：`reports/feature-registry-20261219.md`
- 同类台账写法参考：`versions/kernel-local-ledger.tsv` + `scripts/kernel-local-ledger.py`
