# 2026-12-21 hexagonrpc PR #31 修复 gabin8 review：overlay `..` 路径逃逸

- 交办：用户指定 PR #31 issuecomment-7896593575，聚焦分析并解决。
- 结论：已在 `~/src/hexagonrpc-pr` 修掉并推 fork 分支 `writable-overlay` 到 `7eeb885`，回帖 https://github.com/linux-msm/hexagonrpc/pull/31#issuecomment-7899769005；**未上机**。
- 根因/修法：`overlay_phys_path()` 文本拼接 `-O` 路径由内核解析 `..`；在 `hexagonfs.c:194` 统一拒绝 `..` 段（`-EINVAL`），覆盖 open-for-write/remove/rename。
- 验证数字：修前阴性对照 `fd=1` 且 `-O` 旁文件被创建；修后 `meson test` 5/5、aarch64 46 目标 rc=0、`upstream-gate check --kind reply` rc=0（FAIL=0 WARN=5）。
- 产物/证据：`reports/hexagonrpc-pr31-dotdot-fix-20261221.md`、`kernel/patches/userland/hexagonrpc-pr31-20261127/`（8 提交 + receipt）、`reports/README.md` 索引已重生成。

- 后续（2026-12-21 用户指示）：把「未上机」记为待办 `.pi/pending/ledger.jsonl` **B35**，并先完成主机侧备料：`out/hexagonrpc-pr31-20261221/`（7eeb885 静态件 sha `64118d67…` 83968 B + aarch64 static `test_overlay` sha `abb37f15…` qemu rc=0）；上机脚本 `reports/artifacts/hexagonrpc-pr31-20261221/{device-test.sh,device-device.sh}`（dry-run/语法通过，未执行）；报告 `reports/hexagonrpc-pr31-device-prep-20261221.md`。本轮未动设备。
