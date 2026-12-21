# r70 仓库整理 — L1 计划（2026-12-09）

L1 = 仓库整理域负责。4 条 lane，叶子子代理各 1（writer 唯一），总深度 2。

## lane 表

| lane | 范围 | writer | gate | 禁改面 |
|---|---|---|---|---|
| A 脚本整理 | `scripts/` + `bin/` + `.pi/` 工具（找 check-doctor §06 管不到的） | lane-scripts | `out/repo-hygiene-r70/lane-scripts/{findings.md,raw-*}` | 禁改 `scripts/cell-egress-proxy.sh`；修复仅限三类（见任务书） |
| B 文案/文档 | 死链/过期口径/重复段/指针漂移；不碰 INDEX.md §0 | lane-docs | `out/repo-hygiene-r70/lane-docs/findings.md` | 禁改 INDEX.md/TASKS/PITFALLS/versions |
| C 源码整理 | `patches-userland/`、`patches/` 残留、`wt/`、`build/` 可归档件 | lane-src | `out/repo-hygiene-r70/lane-src/findings.md` | tracked 一律不动，只出建议 |
| D 编译情况 | uname↔versions↔img sha 三列对齐、过时构建命令残留、ABI 门、设备进程 | lane-build | `out/repo-hygiene-r70/lane-build/findings.md` | 禁重跑 vk-identity.py；设备只读 + device-lock |

## 执行修复三类（只这三类，均要 before/after）
(i) `scripts/`/`bin/` bash -n 语法修（备份到 `out/repo-hygiene-r70/backup/`）
(ii) 未被 git 跟踪的临时件 → `.pi/trash/<日期>-repo-hygiene/`（不 rm）
(iii) 死链/错字精确 edit（单文件 ≤5 处、不在禁改面）

## gate
`gate.sh`：四份 findings.md 存在 + 关键数字行可 grep + 造坏自测（临时坏脚本 bash -n 必红）。
