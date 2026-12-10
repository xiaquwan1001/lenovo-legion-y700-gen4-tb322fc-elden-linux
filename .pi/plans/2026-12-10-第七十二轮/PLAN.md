# PLAN: 2026-12-10 第七十二轮 — 真机 UX 抽检常驻 + 9 条用户报障 + B14 实发 + aw86927 bot 判读

## 1. lane 表

| lane | 方向 | 标签 | 产物 |
|---|---|---|---|
| **a** | 真机只读取证：电源键/传感器/外接键鼠 | physical-exec | `reports/ux-device-forensics-r72-20261210.md` |
| **b** | 输入法四条的逐行定因 | worker | `reports/ux-ime-line-r72-20261210.md` |
| **c** | 外接键鼠与壳层手势定因 | worker | `reports/ux-input-shell-r72-20261210.md` |
| **d** | 壳层应用两条（bettbox 双图标 / 文本选择） | worker | `reports/ux-shell-apps-r72-20261210.md` |
| **e** | stevia T116/T117 修复+部署 | worker | `reports/stevia-t116-t117-r72-20261210.md` |
| **f** | phoc T114 tap 判定上机 | worker | `reports/phoc-t114-tap-r72-20261210.md` |
| **g** | 会话反复重启取证（core/backtrace） | physical-exec | `reports/session-abort-forensics-r72-20261210.md` |
| **h** | T114 上游化草案（三案 + issue/MR 双形态） | researcher | `patches/upstream/phoc-osk-activate-intent-20261210/` |
| **i** | T118(4b) stevia 候选栏常驻（构建中） | worker | `reports/stevia-candidate-only-r72-20261210.md` |
| **j** | T124 GPU 挂死复现（取证中） | physical-exec | `reports/t124-gpu-hang-repro-r72-20261210.md` |
| **k** | T115 二阶缺陷：Alt+Tab 不聚焦搜索框（实现中） | worker | `reports/phosh-alt-tab-r72-20261210.md` |
