# 2026-12-21 hexagonrpc PR #31 修复 gabin8 review：overlay `..` 路径逃逸

- 交办：用户指定 PR #31 issuecomment-7896593575，聚焦分析并解决。
- 结论：已在 `~/src/hexagonrpc-pr` 修掉并推 fork 分支 `writable-overlay` 到 `7eeb885`，回帖 https://github.com/linux-msm/hexagonrpc/pull/31#issuecomment-7899769005；**未上机**。
- 根因/修法：`overlay_phys_path()` 文本拼接 `-O` 路径由内核解析 `..`；在 `hexagonfs.c:194` 统一拒绝 `..` 段（`-EINVAL`），覆盖 open-for-write/remove/rename。
- 验证数字：修前阴性对照 `fd=1` 且 `-O` 旁文件被创建；修后 `meson test` 5/5、aarch64 46 目标 rc=0、`upstream-gate check --kind reply` rc=0（FAIL=0 WARN=5）。
- 产物/证据：`reports/hexagonrpc-pr31-dotdot-fix-20261221.md`、`kernel/patches/userland/hexagonrpc-pr31-20261127/`（8 提交 + receipt）、`reports/README.md` 索引已重生成。
