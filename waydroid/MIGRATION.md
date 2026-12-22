> 2026-12-22：拆分期仓已归并吸收回 y700-elden 工作区；下方为拆分溯源原文。

# Migration provenance

- Source: xqh/y700-elden @ 05b145253f7a2d29ca3c67936ef5e9cd1417f770
- Component: waydroid
- Migrated at: 2026-12-18T00:57:57+08:00
- File count: 104
- Method: `git filter-repo` path-glob on a fresh clone (source history untouched)
- Patterns: patches-userland/waydroid-* patches/waydroid-camera-* scripts/waydroid* scripts/wd-* scripts/wd.sh scripts/mesa-build.sh scripts/mesa-deploy.sh scripts/extract-mesa-libs.sh scripts/gapps-mirror-setup.sh scripts/wd-audio-test/* rootfs/debian/import-waydroid.sh reference/waydroid-buildtree/* reports/waydroid* reports/wd-* reports/c1-* reports/c3-* reports/c4-* reports/c5-* reports/c6-* reports/c10-* reports/*/waydroid*

## Redline ratchet

- 通用红线检查：`python3 tools/redline-check.py`（模式 `elden|TB322FC|Lenovo`；冻结基线 `tools/redline-allowlist.tsv`，来自 y700-elden@05b1452，2026-12-18）。
- 现状（2026-12-18 迁移后清理）：历史 patches/reports 与设备专用集成脚本中仍有命中；本次新增 `TRAJECTORY.md` 因迁移溯源登记 2 行，低风险清理净减 4 行，基线由 37 文件 / 187 行收紧到 36 文件 / 185 行；ratchet 只允许减少，不允许新增代码路径/新增行。
- 清理时逐步收紧 allowlist（`--update` 重生成），直到非白名单为 0。
