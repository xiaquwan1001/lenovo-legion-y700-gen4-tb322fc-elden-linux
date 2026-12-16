# stevia 分栏 D5/D6 上机实验产物 — r117 lane A（2026-12-16）

- 报告：`reports/stevia-d5d6-device-r117-20261216.md`
- 回执：`reports/artifacts/r117/STEVIA-D5D6-DEVICE/receipt.md`
- 补丁/部署记录/回滚：`patches-userland/stevia-split-kbd-r117-20261216/`
  - `0005-device-ctl-normalize-wlr-randr-normal.patch`（r117 实机增量；叠在 r116 0004 上）
  - `device-ctl-full-d6.diff`（scripts/device-ctl 相对 HEAD 的完整 D6 diff = 0004 + 0005）
  - `rollback-d5.sh`（回滚到 v3 `fc67b798…a439`）
  - `README.md`
- 主机 out：`out/stevia-d5d6-device-r117-20261216/`
  - `phosh-osk-stevia.d5-r117`（新件，sha256 `8b13616a04ace09d6a803a8e05c21097f11e45b4254874a202df092a3a7319ab`，2 304 944 B）
  - `backup/phosh-osk-stevia.v3-fc67b798`（在役回滚件 `fc67b798…a439`，2 303 480 B）
  - `logs/00..12-*.log`（补丁应用、静态门、构建、设备前后态、部署、D5 验证、D6 标定/回放、几何量测、收尾健康、device-ctl diff）
  - `screenshots/01..15-*.png`（横屏分栏、布局菜单、长按 q/e、逐键输入、竖屏分栏、逐键回放、复原）
  - `touchcalib-portrait/`（TouchPoints 三点标定帧 + readings.tsv）
  - `work/stevia-src` + `work/_b`（r117 构建树）
