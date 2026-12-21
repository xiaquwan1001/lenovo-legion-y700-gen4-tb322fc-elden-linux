# 2026-12-21 维护压力下一轮归档（P2）

来源 = `device/reports/maintenance-pressure-next-20261221.md`（依据 `device/reports/maintenance-pressure-audit-20261221.md` §3）。
性质：**归档（git mv，字节不变）/ 删除明确生成副产**；不碰设备、不外发、不动 `kernel/cache`/`device/backup`/`device/out`、不动 `kernel/audio` 与 `kernel/sensors`。

- 归档：**22 个文件**（`MANIFEST.tsv` 中 `action=archive` 行；含 3 个旧报告目录 + 12 个单文件）。
- 删除：**6 个 kbuild 生成副产**（`action=delete` 行；`*.mod` / `*.mod.c` / `Module.symvers` / `modules.order`，源 `.c`/`Makefile` 保留可重编）。
- 逐件原路径 / 字节 / sha256 / 依据见同目录 `MANIFEST.tsv`。

## 回滚

- 归档件（逐行按 `orig_path` ← `archive_path`）：
  ```bash
  mkdir -p "$(dirname <orig_path>)" && cp -a <archive_path> <orig_path>
  ```
  或在同一提交后 `git revert <commit>`。
- 删除件：`git checkout <commit>^ -- <orig_path>`（同时回退 `.gitignore` 中新增的 4 条规则）。
- 备注：本目录被 `device/archive/.ignore`（`*`）覆盖，默认 `rg` 不检索；查历史用 `rg --no-ignore device/archive/2026-12-21-maintenance-next ...` 或直接 `cat`。
