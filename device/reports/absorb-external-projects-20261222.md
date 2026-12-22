# 外部 ~/projects 归并吸收（2026-12-22）

## 结论
- 5 个拆分期仓（`armlinux-{atl,gaming,ime,phosh,waydroid}`）已归并吸收回 y700-elden 主题目录；`/home/xuqianhui/projects` 已清空删除。
- 入库净增/改：196 文件（135 新增 / 61 修改，含本报告与外部补写的 atl real-apk 报告）；`git show --stat` 见提交。
- 冲突保留本工作区 22 处（外部红线中性化/独立仓路径），未覆盖设备口径；另 `phosh/reports/pms-mr418-tyrylu-a11y-20261221.md` 为并行会话产物，未纳入本提交。

## 映射口径
- `patches-userland/<x>` → 主题 `patches/<x>` 或 `drafts/<x>`（与 `995ed7f3e8 refactor(reorg)` rename 表一致；新增 upstream/issue 草稿落 `drafts/`）。
- `reports/` `scripts/` → `<topic>/reports/` `<topic>/scripts/`；`tools/` → `<topic>/scripts/tools/`。
- `README.md` 并入主题 README 末节；`LICENSE` `MIGRATION.md` `TRAJECTORY.md` → 主题根。
- 新脚本按工作区布局改写 REPO_ROOT/路径：`atl/scripts/atl-webview-dialogs*.sh`、`phosh/.../rollback-d5.sh`、`ime/.../probe/build.sh`。
- 外部未跟踪件：`atl/out/atl-webview-dialogs-*` → `device/out/`（2.0G+174M，gitignore）；`.split-cache` → `device/external/split-cache`（548M）。
- 外部仓原件（含 .git/.pi）迁至 `<topic>/external/projects/armlinux-<topic>/`（gitignore），保留回滚面。

## 验证
- 离线自检全绿：`atl-webview-dialogs.sh --self-test` 44/44；`atl-webview-dialogs-real-apk.sh --self-test` 32/32；`ime-pipe-proto-selftest.sh --selftest` POS 7/7 NEG 8/8；`stevia-formal-ime-proto-selftest.sh --all` PASS；`osk-toggle.sh --selftest` 5；`steam-xwayland-launch.sh --selftest` 8。
- 对照：拆分期 tag `migrated-from-y700-elden@05b1452` 之后外部变更逐文件三路合并；外部新增文件全量复核存在。
