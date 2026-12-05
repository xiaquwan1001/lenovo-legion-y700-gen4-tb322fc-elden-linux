# atl-opensles-audio-20261205（第二十四轮 lane b）

- `01-atl-opensles-shim-r24.diff`：`scripts/atl-opensles-shim.sh` 相对 r23（git 07e9dabf4e）的全量 diff——OpenSLES shim 从「恒 FEATURE_UNSUPPORTED」升级为真实现（libpulse-simple 后端），self-test 从 PASS=11/FAIL=2 → PASS=14/FAIL=0，rc 语义修复（FAIL>0 ⇒ exit 1）。
- `sl_opensles_shim.c`：`--build` 生成的 C 源快照（脚本内嵌 heredoc 产物）。
- 应用方式：`git apply 01-atl-opensles-shim-r24.diff && bash scripts/atl-opensles-shim.sh --build`。
- 证据与阻塞点：`reports/atl-audio-r24-20261205.md`（§4 输入 ABI 失配 = probe silent 的根因，非 shim 问题）。
