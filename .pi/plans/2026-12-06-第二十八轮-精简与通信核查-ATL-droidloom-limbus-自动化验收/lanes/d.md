# lane d — ATL 第二处真墙（GLES / SurfaceView），2026-12-06

判词：**可判 + 已跨**。基线矩阵 4/4 `5-window ran_ok`；`3-native gl` 是历史判据假阳性，
同一份日志回放 old=3 / new=0 即可复现（不靠重跑）。

## 命令（全部 vscreen lob-remake，未碰 :0）
1. `ATL_P2_OUT=$PWD/out/atl-r28-20261206/baseline MATRIX_TSV=…/matrix.tsv bash scripts/atl-sandbox-matrix.sh --run`
2. `ATL_GLES_OUT=…/gles-default2 bash scripts/atl-gles-surface.sh --run …/gles3jni.apk -t 45`
3. `ATL_GLES_OUT=…/gles-direct2 … --run …/gles3jni.apk -t 45 --direct`（A/B：P1 直跑）
4. `ATL_DIRECT_EGL=1 ATL_GLES_OUT=…/gles-directegl … --run …/gles3jni.apk -t 45 --direct`（A/B：X11 子窗）
5. `ATL_GLES_OUT=…/egl-probe bash scripts/atl-gles-surface.sh --probe all`
6. `bash scripts/atl-sandbox.sh --self-test` / `bash scripts/atl-gles-surface.sh --self-test`
7. `bash <本轮>/gate.sh --lane d` → **rc=0**（d1–d7 全 ok）

## 原始读数
- `baseline/matrix.tsv`：demo_app / gles3jni / sample_sdl2_app / ndk_sample_endless_tunnel 全 `5-window ran_ok window_hit=1`。
- `gles-default2`：960×540 **100160 色**；`gl=0 lifecycle=3 signal=0`；`gles-direct2` 99965 色；`gles-directegl` 99942 色。
- `gles-sdl2`：960×540 **241 色**（动画致色数波动，r18 记 139，不作阈值）。
- `egl-probe`：surfaceless PASS / x11 PASS / atl-indirect PASS / gbm FAIL(0x3003, 驱动面)。
- 判据回放（同一 atl.log）：old_regex 命中 3（全是 `waiting … mHaveEglContext: false` 行，
  在 `egl createSurface` 之前）→ new_regex 命中 0。
- 自检：`atl-sandbox --self-test` PASS=10；`atl-gles-surface --self-test` PASS=12（含 S6/S7 真失败 NEG）。
- 阴性抽测：`geom-ci`(Xvfb) `[env-unavailable] 找不到 sway.pid` ⇒ 出窗判据限 sway 档（登记不改口径）。

## 判据
`gate.sh --lane d` rc=0；无回归 = demo_app / sample_sdl2_app 仍 `ran_ok`、tunnel 不退化（均在本轮矩阵复测）。

## 回滚
`git checkout -- scripts/atl-gles-surface.sh scripts/atl-run.sh`；`rm -rf out/atl-r28-20261206/`；
`~/.local/atl-*` 与 `out/atl-20261204/` 全程只读。

## 改件
- `scripts/atl-gles-surface.sh`：调内层 `atl-sandbox.sh` 补 `-p "$PROFILE"`（原先前外层 profile 不一致 ⇒ 静默 0 色）。
- `scripts/atl-run.sh:470`：`first-errors.txt` GL 槽位正则与 `attribute()` 同步（去掉 `mHaveEglContext: false`）。
