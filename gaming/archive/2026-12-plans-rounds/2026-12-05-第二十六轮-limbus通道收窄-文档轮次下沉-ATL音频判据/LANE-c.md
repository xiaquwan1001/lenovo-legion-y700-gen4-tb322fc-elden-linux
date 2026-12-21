# LANE c — ATL：音频判据常态化 + MediaCodec 面缺口取证（2026-12-05 第二十六轮）

## 目标（一句话）
把「音频到底出声没」从一次性实验变成**矩阵的常驻一列**（`scripts/atl-audio-matrix.sh`，自检含 NEG），
并对 **MediaCodec/MediaExtractor 面**做首次只读缺口取证（present/missing 符号清单 + 「整块未构造 vs 部分缺」判决 + 成本）。

## 第一件事
`cd /home/xuqianhui/y700-elden && git rev-parse --show-toplevel`；读 **必读**：
`reports/atl-capability-r22-20261205.md` §1（11 行矩阵）、`reports/atl-audio-r24-20261205.md`、
`reports/atl-input-r25-20261205.md`、`TASKS/next/T105.md` 末三节、`TASKS/next/T108.md`、
`PITFALLS/README.md` 的 **#838/#841/#842/#844/#845/#846**（判据噪声与音频采集坑，先读再动手）。

## 已知事实（别重做）
- 矩阵现态：`scripts/atl-sandbox-matrix.sh --run --opensles` 4 枚全 `5-window ran_ok`；默认档 5/5 `ran_ok`
  （前缀 `~/.local/atl-20261205-patched` 或 `atl-20261205-r22`；基线 `~/.local/atl-20261204`、`~/.local/atl-wrap-20261205` **只读**）。
- 音频：shim（`out/atl-t107-20261205/lib/libopensles_shim.so`）已从桩升级为**真实现**（libpulse-simple 后端，
  `--self-test` PASS=14 FAIL=0），`atl-audio-probe.sh --run tunnel --tap` = **audible（RMS=4632.4, rc=0）**，
  无 `--tap` = **silent（RMS=0.0, rc=1）** ⇒ 该 App 必须真实点击才出声（T108 已收口，不是 ABI bug）。
- 判据口径：`AUDIBLE_RMS=200` / `NONSILENT_RATIO=0.02`；采集只指向**专用 null-sink 的 monitor**；
  采集器 **parec 优先**（`pw-record --target` 有静默回退坑 #841）。
- 归因夹具会把 GSK 良性 `Gdk-WARNING/GTK-WARNING … VK_SUBOPTIMAL_KHR` 误判成 vulkan 失败 ⇒ 已在
  `atl-run.sh`+`atl-sandbox.sh` 两处修（#838），**别再"修"一遍**。
- 矩阵样本目录 `out/atl-20261204/src/atl_test_apks`（`ATL_TEST_APKS` 可覆盖）；GUI 一律 `vscreen exec lob-remake`。

## 任务
### ① 音频判据常态化（交付件）
新脚本 `scripts/atl-audio-matrix.sh`：
- `--run`：跑矩阵（复用 `atl-sandbox-matrix.sh` 的样本集与前缀口径），**每行多一列 `audio`**
  （`audible|silent|n/a`）；对 `ndk_sample_endless_tunnel`（唯一带音频的样本）用
  `atl-audio-probe.sh` 同源手法（专用 null-sink + parec 优先 + `--tap`）取 verdict；
  其余样本记 `n/a` 并写清「该样本无音频输出，不作为未测」。
- `--self-test`：**离线**，至少 3 条断言，其中**至少 1 条 NEG**（如：全 0 夹具 ⇒ silent；正弦夹具 ⇒ audible；
  verdict 解析对缺列/越界值必须拒），输出 `PASS=<n> FAIL=0` 且含字样 `NEG`。
- 产物：`out/atl-r26-20261205/matrix-<UTC>.tsv`（≥5 行，1 行 tunnel + audio=audible）、`selftest.log`。
- 阈值/采集口径**不许放宽**；`--tap` 只对需要点击的样本用，并在报告里写清为什么。

### ② MediaCodec 面缺口取证（只读）
- 对 ATL 前缀（用现役默认档）`nm -D`/`readelf -Ws`/`objdump -T` 抓
  `AMediaCodec_*`、`AMediaExtractor_*`、`AMediaFormat_*`、`ANativeWindow_*`、`AAsset*` 的 present/missing。
- 对 3 个样本 so（沙箱内 `libgame.so` / gles3jni / sdl2）抓 `nm -u`（未定义 NDK 符号）当**需求侧**证据；
  `readelf -d` 记 DT_NEEDED。
- 判决：`整块未构造`（前缀里一个都没有）vs `部分缺`（有部分），并列出**样本真正需要但目前缺**的符号清单，
  给「补法与成本」（沿 `patches-userland/atl-20261205/` 的 thin shim 先例）。
- 产物：`out/atl-r26-20261205/mediacodec-symbols.tsv`（列 `symbol<TAB>present|missing<TAB>needed_by<TAB>notes`，
  **≥10 行且 present/missing 两态都出现**，否则判据无对照）、报告 `reports/atl-mediacodec-gap-r26-20261205.md`。

### ③ 不回归 + 基线只读证明
- `out/atl-r26-20261205/baseline-md5.before.tsv` / `.after.tsv`（`~/.local/atl-20261204`、
  `~/.local/atl-wrap-20261205` 下 `libandroid.so`/`libpthread_bio.so.0`/`libopensles` 等关键件 md5），前后必须一致。
- 报告 `reports/atl-audio-matrix-r26-20261205.md`：矩阵前后对照（旧 4 枚/5 枚 → 本轮）、tunnel 的 RMS、
  selftest PASS/FAIL、MediaCodec 结论一句话 + 指针、未做项（`0xd8` 真 swapchain = T109 出列项、WebView 不碰）。

## 边界
- 白名单写：`scripts/atl-audio-matrix.sh`、`reports/atl-audio-matrix-r26-20261205.md`、
  `reports/atl-mediacodec-gap-r26-20261205.md`、`out/atl-r26-20261205/`、`TASKS/next/T105.md`（追加一节 ≤25 行）。
- **禁写**：`INDEX.md`/`TASKS/README.md`/`TASKS/NEXT.md`/`DEVICE/*`/`RESOURCES/*`、基线前缀、
  `scripts/atl-run.sh`/`atl-sandbox.sh`/`atl-audio-probe.sh`（要改先回父代理说明为什么要改）。
- GUI：只用 `vscreen exec lob-remake`；**禁在用户 `:0` 建窗**（#833）；用完 `vscreen` 残留为 0。
- 需要自编就 `build-slot take y700-elden:atl-r26 --jobs N` 并 **drop**（失败也 drop）；长命令套 `timeout -k`。
- 零外发（不建 issue/PR、不发信）。

## 回执（四段）
```
结论：<一句话 + PASS/FAIL/未证实>
产物：<路径列表>
关键数字：<矩阵行数与 ran_ok 数 / tunnel RMS 与 verdict / selftest PASS×FAIL / MediaCodec present:missing 计数>
复现：<两条最小命令：matrix --self-test、matrix --run>
```

## 升级条件
vscreen 起不来 / 宿主无 PipeWire / 采不到音频图（rc=2）、矩阵出现非 `ran_ok` 回归、需要改基线前缀或
`atl-run.sh` 归因正则、或 MediaCodec 面需要自编大件 —— 任一命中就停手落盘回父代理。
