> 2026-12-22：拆分期仓已归并吸收回 y700-elden 工作区；下方为拆分溯源原文。

# Migration provenance

- Source: xqh/y700-elden @ 05b145253f7a2d29ca3c67936ef5e9cd1417f770
- Component: gaming (Limbus/AppSealing + Steam/Proton/x86)
- Migrated at: 2026-12-18
- File count (filter-repo): 192
- Commits (filter-repo): 44
- Method: `git filter-repo` path-glob on a fresh clone of the full mirror (source history untouched)
- Patterns:
  - `patches-userland/limbus-*`
  - `patches-userland/droidloom-appsealing-*`
  - `patches-userland/droidloom-single-key-*`
  - `scripts/limbus*`, `scripts/limbus-rootcap/*`
  - `reports/limbus-*`, `reports/artifacts/limbus-*`
  - `reports/g3-*`, `reports/artifacts/g3-*`
  - `scripts/win-x86*`, `scripts/fetch-x86*`
  - `env-pass/scripts/gaming-mode.sh`
  - `reference/upstream-armadaos-freedom/steam-bootstrap-BASE.env`
  - `archive/topics/WIN-X86-*`

## Tablet-side additions (2026-12-18)

来源 = 平板侧 2026-12-17/18 Steam/Proton 会话落地文件（不搬运会话 JSONL）：
- `scripts/steam/{bootstrap-user.sh,run-steam-user.sh,steam-arm64.sh}`（从 `~/g3-steam/`、`~/.local/bin/steam-*.sh` 泛化路径后加入）
- `desktop/steam-arm64.desktop`、`assets/steam-arm64.svg`
- `evidence/tablet-20261218/`：Steam 日志 + g3-steam dl/work 小件（排除大体积 tar.xz）
- `docs/STEAM-PROTON.md`：路线/根因/绕行/下一步（据平板会话实测与 PC 历史报告整理）
- `docs/plans/`：自来源仓 @05b1452 的 `.pi/plans/lane-g3-x86/PLAN.md` 与 `.pi/plans/lane-limbus-appsealing/PLAN.md`

## Redline ratchet

- 通用红线检查：`python3 tools/redline-check.py`（模式见 `tools/redline-check.py`；冻结基线 `tools/redline-allowlist.tsv`，2026-12-18）。
- 现状：历史 patches/reports/evidence 与设备侧集成脚本/夹具中仍有命中（用户 2026-12-18 裁决：先推后清，放宽）；ratchet 只允许减少，不允许新增路径/新增行。
- 清理时逐步收紧 allowlist（`--update` 重生成），直到非白名单为 0。
