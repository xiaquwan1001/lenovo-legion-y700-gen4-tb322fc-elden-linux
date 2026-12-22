> 2026-12-22：拆分期仓已归并吸收回 y700-elden 工作区；下方为拆分溯源原文。

# Migration provenance

- Source: xqh/y700-elden @ 05b145253f7a2d29ca3c67936ef5e9cd1417f770
- Component: atl
- Migrated at: 2026-12-18T00:56:36+08:00
- File count: 289
- Method: `git filter-repo` path-glob on a fresh clone (source history untouched)
- Patterns: patches-userland/atl-* scripts/atl-* reports/atl-* reports/*/atl-* packaging/atl-*

## Redline ratchet

- 当前主题布局检查入口（主仓仓根执行）：`python3 atl/scripts/tools/redline-check.py`（模式 `elden|TB322FC|Lenovo`；只扫主仓 git 跟踪的 `atl/` 下文件；冻结基线 `atl/scripts/tools/redline-allowlist.tsv`（路径相对 `atl/` 主题目录），来自 y700-elden@05b1452，2026-12-18，2026-12-22 按 `atl/` 布局重冻结）。
- 现状：历史 patches/reports 与设备专用集成脚本中仍有命中（用户 2026-12-18 裁决：先推后清，放宽）；ratchet 只允许减少，不允许新增路径/新增行。
- 清理时逐步收紧 allowlist（`python3 atl/scripts/tools/redline-check.py --update` 重生成），直到非白名单为 0。
