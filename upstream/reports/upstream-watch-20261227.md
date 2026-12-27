# upstream-watch 复扫（2026-12-27，网络恢复）

命令：`python3 upstream/scripts/upstream-watch.py --manifest upstream/versions/upstream-watch.tsv --check --json`（随后 `--emit-tasks`）
前置修复：`fcfffeea1f` 修正 `fixtures-design-drafts` 非法 topic（`fixtures`→`device`），`--validate` rows=38 OK。

## 数字

- `checked=28, actionable=5, error=0, skipped=10`（网络恢复后 0 个网络错误；上一轮有 5 个 SSL 超时）
- 5 个 ACTIONABLE 已按幂等 key 建单（`--emit-tasks`，均 `new`）：
  - `phosh-app-grid-preload` → `t-20261227-1d9e64`（issue#607 closed; mr!2022 merged 76dda83206fb; commit c7d8f097）
  - `phosh-app-grid-overshoot` → `t-20261227-c899a8`（mr!2007 merged ce5350cedb7b; commit 0c31539a）
  - `gmobile-elden-panel-131` → `t-20261227-a3d1c8`（mr!131 merged 1ef79d06bd4a; commit 4865aa8d）
  - `gtk-gtk4-shell-api` → `t-20261227-9d1e5f`（mr!10010/mr!9851 opened; mr!10387 merged ce40c24363e9; issue#2132 opened）
  - `phosh-2005-power-mode` → `t-20261227-ec2ead`（mr!2005 merged 754124168d60）

## UNCHANGED 摘要

pms!418（opened/issue#26 opened）、phoc!838（issue#438/mr!838 opened）、stevia!350、wayland-protocols#343、atl!383、ime#57、droid-juicer!46、gtk4-layer-shell#134、pipewire#5659、hexagonrpc#31/#33、phosh!2018、phoc#829/#437、gtk!10837/#8610、ATL 8 MR（368/369/373/374/375/376/379、383 见上）、audioreach-topology#99、iio-sensor-proxy #378/#383/#441/#437/#415 均未变。

## 退役棘轮（只读）

`python3 upstream/scripts/upstream-retire-check.py --check --manifest upstream/versions/upstream-watch.tsv --baseline upstream/versions/upstream-patch-baseline.tsv` → `registered=103 unregistered=0 retirable=5`，rc=0。
