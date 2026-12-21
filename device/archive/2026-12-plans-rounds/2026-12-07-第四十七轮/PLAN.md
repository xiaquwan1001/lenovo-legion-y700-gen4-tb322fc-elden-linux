# 第四十七轮（2026-12-07）PLAN —— P0 前缀端到端：step5 装库后 `ndk_sample_endless_tunnel` 真跑

> 第四十五轮把 `--step 5`（OpenSLES）接进 P0 链，判据只到「前缀里库在 + 7/7 符号」；
> 本轮回答更下游的问题：**用 P0 前缀（`~/.local/atl-20261204`）跑 OpenSLES 那枚 APK，能不能到 `5-window`**。
> r36 那次验收用的是 `~/.local/atl-wrap-20261205` 前缀（人工装的真库），P0 链产物本身没跑过端到端。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **a** | `scripts/atl-run.sh`（默认前缀 = P0）跑 `ndk_sample_endless_tunnel.apk`：判据 = `stage=5-window` / `ran_ok` / `window_hit=1` / `opensles` 走真库（无 preload shim）＋ 同前缀回归 `demo_app`（`ran_ok`）、`gles3jni`（`gl`，允许） | L0（vscreen 虚拟屏，不碰 `:0`） | `reports/atl-p0-e2e-r47-20261207.md`、`TASKS/next/T105.md`、`TASKS/next/T107.md`（指针） | `bash gate.sh --lane a` |

**禁止**：SMTP / issue·MR 评论 / push / 在用户 `:0` 建窗（一律 `vscreen exec`，见全局规则 16）。

## 判据

- ① `atl-run.sh` 对 `ndk_sample_endless_tunnel.apk` 的 `stages.tsv` 含 `5-window`，`verdict.txt` = `ran_ok`，`window_hit=1`；
- ② 日志里**没有** `LD_PRELOAD` 注入 shim 的痕迹（真库路径 = `$ATL_PREFIX/lib/x86_64-linux-gnu/libOpenSLES.so.1`）；
- ③ 同前缀回归：`demo_app` `ran_ok`、`gles3jni` 仍 `gl`（与 r36 同口径，不因装库而回归）；
- ④ 报告含三枚 APK 的原始 `stages.tsv`/`verdict` 行与命令；阴性对照 = 用 `ATL_PREFIX` 指向**没有** OpenSLES 的旧前缀跑同一枚 APK
  ⇒ 必须回到 `3-native/native_symbol`（证明判据能区分，不是恒绿）。

## 收尾（L0）

`gate.sh --all`、`docs-health --brief`、`check-doctor.sh` ⇒ FAIL=0；reports 索引/孤儿双 rc=0；`git commit`。
