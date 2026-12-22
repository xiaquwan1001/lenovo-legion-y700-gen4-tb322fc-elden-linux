> 2026-12-22：拆分期仓已归并吸收回 y700-elden 工作区；下方为拆分溯源原文。

# Migration provenance

- Source: xqh/y700-elden @ 05b145253f7a2d29ca3c67936ef5e9cd1417f770
- Component: ime
- Migrated at: 2026-12-18T00:57:17+08:00
- File count: 108
- Method: `git filter-repo` path-glob on a fresh clone (source history untouched)
- Patterns: patches-userland/zh-ime* scripts/ime-* scripts/zh-ime* scripts/osk* scripts/deploy-zh-ime.sh scripts/check-ime-candidates.sh tools/ime-* probes/ime-* probes/kimpanel-probe.py reports/zh-ime* reports/ime-* reports/osk* reports/*/zh-ime* reports/*/ime-*

## Redline ratchet

- 通用红线检查：`python3 tools/redline-check.py`（模式 `elden|TB322FC|Lenovo`；冻结基线 `tools/redline-allowlist.tsv`，来自 y700-elden@05b1452，2026-12-18）。
- 现状：历史 patches/reports 与设备专用集成脚本中仍有命中（用户 2026-12-18 裁决：先推后清，放宽）；ratchet 只允许减少，不允许新增路径/新增行。
- 清理时逐步收紧 allowlist（`--update` 重生成），直到非白名单为 0。
