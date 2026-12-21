# kernel/wifi-bt 旧报告归档（2026-12-21）

来源 = `kernel/wifi-bt/reports/` 顶层文件名含日期 `< 2026-12-07` 的旧报告（仓库清理 R3 lane c，依据 `device/reports/maintenance-pressure-next-20261221.md` §5.1 候选 1）。
性质：**纯归档（git mv，字节不变）**；不碰设备、不外发。

- 逐件原路径 / 归档路径 / 字节 / sha256 见同目录 `MANIFEST.tsv`。
- 本目录被 `kernel/wifi-bt/archive/.ignore` 与本目录 `.ignore`（`*`）覆盖，默认检索跳过；查历史用 `rg --no-ignore kernel/wifi-bt/archive/2026-12-21-old-reports <pattern>` 或直接 `cat`。

## 回滚

- 按 `MANIFEST.tsv` 逐行（`orig_path` ← `archive_path`）：
  ```bash
  mkdir -p "$(dirname <orig_path>)" && git mv <archive_path> <orig_path>
  ```
- 或整批回退本次提交：`git revert <commit>`。
