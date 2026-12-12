# LANE-a — ATL T107 OpenSLES 面（第十七轮，2026-12-05）

**结论**：真库不存在（`ldconfig -p | grep -i opensles` 空；NDK 那批是 1 字节 `slCreateEngine` + 4 字节 bss 的链接 stub，`DT_NEEDED` 是 bionic）
⇒ 自编 15 KB thin shim，UUID 与符号形状逐条抄 AOSP `frameworks/wilhelm`（commit `5674f27e4c…`，原件落 `out/atl-t107-20261205/provenance/`）。

- **shim**：`scripts/atl-opensles-shim.sh`（`--build/--check/--path/--self-test`，PASS=11）；产物 `out/atl-t107-20261205/lib/libopensles_shim.so`，
  `nm -D` = `slCreateEngine`(T) + 6×`SL_IID_*`（各 8 字节 `D`，指向 16 字节 UUID 常量）；`slCreateEngine()` 返回 `SL_RESULT_FEATURE_UNSUPPORTED`(12) ⇒ 音频不可用。
- **挂载**：`scripts/atl-sandbox.sh` 新增 `--opensles/--no-opensles`（默认自动探测），形态 = bwrap `--ro-bind <shim>` + `--setenv LD_PRELOAD`，
  **只在沙箱进程树内可见**；系统路径/两个 ATL 前缀 md5 全程未变。self-test 现 10 条（新增 S8/S9/S10）。
- **两处真 bug 已修**：①`OPENSLES_MODE` 未 export ⇒ `--__inner` 按 auto 跑、`--no-opensles` 的 argv 成了假账（S10 盯住）；
  ②换前缀到 `atl-wrap-20261205` 时 `RUNPATH` 硬编码旧前缀 ⇒ 补 `ATL_LD` 第 4 段 `java/dex/…/natives`（旧前缀读数不变）。
- **判据**：tunnel `native_symbol/signal=1/rc=134`（`neg-noshim2/`）→ `signal=0 / lifecycle=3 / inner_rc=124 / window_hit=1（Endless Tunnel）`；
  verbose 原件有 `hooked symbol slCreateEngine…` + `finished linking libgame.so`。
  `gles3jni` counters `gl=3/signal=0/lifecycle=3`（与基线一致；attribution 被一行 GSK `vkQueuePresentKHR … VK_SUBOPTIMAL_KHR` 推到 vulkan，三配置 A/B 复现，与 shim/前缀无关）；
  `demo_app` 仍 `5-window/ran_ok`；`sdl2` `gl=0/lifecycle=4`。
- **矩阵**：`scripts/atl-sandbox-matrix.sh`（`--help/--run/--self-test`，PASS=5）⇒ `out/atl-t107-20261205/sandbox-matrix-20261205.tsv`（4 枚，列 apk/stage/attribution/window_hit/sandbox/opensles）。
- **`--net` 语义：已落定** = 保持「默认不断网、`--net` 才 `--unshare-net`」；理由 = 与 P1/P2 基线同构（写进 `--help` 与报告 §7）。
- **回滚**：`--no-opensles` 取消挂载；`rm -rf out/atl-t107-20261205/{lib,src,…}` 净；`git checkout -- scripts/atl-sandbox.sh` + 删两新脚本。
- **未做（需决策/批准）**：上游化（在 `bionic_translation` 里做 OpenSLES 子项目 / 给 ATL 报缺口行）——外发零动作。
- gate：`bash .pi/plans/2026-12-05-第十七轮-ATL-OpenSLES与WCN7861-v2/gate.sh --lane a` = rc 0。
