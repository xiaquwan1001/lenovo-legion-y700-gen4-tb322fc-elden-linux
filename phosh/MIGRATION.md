> 2026-12-22：拆分期仓已归并吸收回 y700-elden 工作区；下方为拆分溯源原文。

# Migration provenance

- Source: xqh/y700-elden @ 05b145253f7a2d29ca3c67936ef5e9cd1417f770
- Component: phosh
- Migrated at: 2026-12-18T00:56:58+08:00
- File count: 414
- Method: `git filter-repo` path-glob on a fresh clone (source history untouched)
- Patterns: patches-userland/phoc-* patches-userland/phosh-* patches-userland/stevia-* patches-userland/gmobile-* patches-userland/pms-* patches-userland/wayland-protocols-* patches-userland/upstream/* patches-userland/withdrawn/* patches/phoc-* patches/phoc* patches/phosh-* scripts/phoc* scripts/phosh* scripts/build-phoc* scripts/build-phosh* scripts/stevia* scripts/gesture* scripts/lisgd-* scripts/deskstack-* scripts/greetd-initial-session.sh scripts/setup-session-greetd.sh scripts/start-desktop.sh scripts/zero-to-desktop-check.sh scripts/glycin-bwrap-shim.sh scripts/a11y-click.py scripts/atspi-probe.* scripts/scale.sh scripts/ux-* tools/cursor-capture.c tools/uimdrag.c tools/uinput-* reports/phoc* reports/phosh* reports/stevia* reports/gmobile* reports/pms-* reports/wayland-protocols* reports/gesture* reports/deskstack* reports/greetd* reports/glycin* reports/atspi* reports/a11y* reports/ux-* reports/*/phoc* reports/*/phosh* reports/*/stevia*

## Redline ratchet

- 通用红线检查：`python3 tools/redline-check.py`（模式 `elden|TB322FC|Lenovo`；冻结基线 `tools/redline-allowlist.tsv`，来自 y700-elden@05b1452，2026-12-18）。
- 现状：历史 patches/reports 与设备专用集成脚本中仍有命中（用户 2026-12-18 裁决：先推后清，放宽）；ratchet 只允许减少，不允许新增路径/新增行。
- 清理时逐步收紧 allowlist（`--update` 重生成），直到非白名单为 0。
