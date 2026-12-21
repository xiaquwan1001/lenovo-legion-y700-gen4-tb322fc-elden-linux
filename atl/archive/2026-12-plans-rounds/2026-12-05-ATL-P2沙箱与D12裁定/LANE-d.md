# LANE d — ATL 真墙①原生库 wrap/导出表（2026-12-05）

结论：`failed to link libgame.so` = **9 枚缺符号**，分两段：2 枚 ATL `libandroid` API 缺口（窄改，已修）+ 7 枚 OpenSLES（整库缺失，非 wrap 表一行）。
修后缺项 9→7；用一次性 LD_PRELOAD 实验桩补齐 7 枚 ⇒ `finished linking libgame.so`、`lifecycle=3`、`signal=0`、`rc=124`（跑满时间盒）。

- 改成：`out/atl-20261204/src/android_translation_layer/src/libandroid/input.c`（+17 行）→ 补丁 `patches-userland/atl-20261205/000{1,2}-*.patch`（各一件事，`patch -p1 --dry-run` 绿）。
- 构建：`ninja -C …/build -j6` = 6 step / **0.706 s**（`build-slot take y700-elden:atl-wrap --jobs 6` 后跑，收工 drop）。
- 前缀：只新建 `~/.local/atl-wrap-20261205`（`cp -a` 旧前缀 + 覆盖 `libandroid.so.0`）；旧前缀 md5 未变（`6707f5c8…`）。
- 复跑（lob-render，`stages.tsv` 在 `out/atl-wrap-20261205/{before,}/<apk>/`）：tunnel native_symbol→native_symbol（缺项变小）；
  gles3jni gl→gl ✅；demo_app ran_ok→ran_ok ✅；sdl2 gl→ran_ok ⚠（A/B 证明与补丁无关，是「ATL_PREFIX 是否为 RUNPATH 前缀」的环境敏感性，见报告 §6）。
- 复现脚本：`scripts/atl-wrap-repro.sh`（`bash -n` 绿、`--help` rc=0、缺项为空时 `--check` rc=0；当前新前缀 rc=1=还剩 7 枚 OpenSLES）。
- 未通点：`slCreateEngine` + 6×`SL_IID_*`；`cfg.d/bionic_translation.cfg:8` 只做了 `libOpenSLES.so → .so.1` 映射，前缀里没有该库，源码树 `grep SL_IID` = 0。
- 下一最小实验：造/收 `libOpenSLES` provider（`libsles_standalone` 或 150 行以内桩，`slCreateEngine` 返回 12），装成 `<prefix>/lib/…/libOpenSLES.so.1`，
  以 `scripts/atl-wrap-repro.sh --check` rc=0 + tunnel 跑到 `5-window` 为验收；走「真实现 / 最小桩」需裁决。
- 回滚：`rm -rf ~/.local/atl-wrap-20261205 ~/.local/atl-copy-test` + `git -C …/android_translation_layer checkout -- src/libandroid/input.c`。
- 纪律：零设备写、零外发、零 `:0` 建窗；每次 APK `timeout -k 20 150 … -t 45`；未改 `scripts/atl-run.sh`，未碰 SSOT。
