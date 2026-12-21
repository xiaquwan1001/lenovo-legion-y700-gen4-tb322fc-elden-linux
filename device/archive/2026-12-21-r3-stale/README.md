# 2026-12-21 R3 过时生成物归档

来源 = `device/reports/maintenance-pressure-next-20261221.md` §1.4/§5（候选 5，lane a）。

- 归档：**1 个文件**（`MANIFEST.tsv` 一行）。
- 对象：`device/versions/scripts-inventory.tsv` —— 692 行（含 5 行头注）机器生成清单，通篇为分仓前旧根 `scripts/` 路径；唯一生成器 `static-scan.py` 已随元数据迁出仓库（`~/backup/y700-meta-20261221`），无法重生成，属过时生成物。
- 逐件原路径 / 字节 / sha256 / 依据见同目录 `MANIFEST.tsv`。

## 回滚

- 归档件（按 `orig_path` ← `archive_path`）：
  ```bash
  cp -a device/archive/2026-12-21-r3-stale/scripts-inventory.tsv device/versions/scripts-inventory.tsv
  ```
  或在同一提交后 `git revert <commit>`（git mv 恢复原路径，同时回退指针改动）。
- 备注：本目录被 `device/archive/.ignore`（`*`）覆盖，默认 `rg` 不检索；查历史用 `rg --no-ignore device/archive/2026-12-21-r3-stale ...` 或直接 `cat`。
