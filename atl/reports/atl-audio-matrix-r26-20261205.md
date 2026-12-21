# ATL 音频判据常态化 + MediaCodec 缺口取证（2026-12-05 第二十六轮 lane c）—— T105 能力面 #5/#8

> 性质：宿主侧；零 ATL 功能改动、零设备写、零外发、未 commit。GUI 全程 `vscreen exec lob-remake`（禁 `:0`）。
> 新工具件 = `scripts/atl-audio-matrix.sh`（只新增，未改 `atl-run.sh`/`atl-sandbox.sh`/`atl-audio-probe.sh`）；
> 基线前缀 `~/.local/atl-20261204`、`~/.local/atl-wrap-20261205` **只读**（md5 前后一致，§4）。
> 产物根：`out/atl-r26-20261205/`。

## §0 结论（三件事全绿）

1. **音频判据已常态化**：`scripts/atl-audio-matrix.sh` 把 audio verdict 折成矩阵常驻一列（`audible|silent|n/a|invalid`）；
   自检 **PASS=9 FAIL=0**（含 5 条 NEG）；真跑矩阵 **6 行**（5 枚样本 + 1 枚 r22 前缀确认行），tunnel 行
   **audio=audible（RMS=4632.3，parec + 专用 null-sink monitor，`--tap`）**，阈值口径原样复用（200 / 0.02，逐字从 probe 抽取）。
2. **MediaCodec 面 =「整块未构造」**：前缀 23+14+1 枚 `AMedia*` 全导出但**全是恒返回桩**，NDK API 另缺 9+ 枚；
   3 样本对该面**零需求**。详见 `reports/atl-mediacodec-gap-r26-20261205.md`（present 22 : missing 9）。
3. **不回归**：`demo_app`/`gles3jni`/`sample_sdl2_app`/`ndk_sample_endless_tunnel` 全 `5-window ran_ok`
   （与 r24/r25 矩阵同构）；`sample_unity_app` 在 wrap 前缀 = `3-native vulkan`（**既有态**：wrap 前缀没有
   T110 的 native_window 守卫，r22 前缀同命令复跑 = `5-window ran_ok`，确认行见矩阵第 6 行 + `unity-r22-confirmation/`）。

## §1 工具件：`scripts/atl-audio-matrix.sh`

- **编排**：① 沙箱行复用 `scripts/atl-sandbox-matrix.sh`（同样本集/前缀/`--opensles` 口径）；
  ② audio 列对带音频样本（默认 `ndk_sample_endless_tunnel`，`ATL_AUDIO_APKS` 可覆盖）另跑
  `atl-audio-probe.sh --tap`；③ 合并成 `matrix-<UTC>.tsv`（列 `apk stage attribution window_hit sandbox opensles audio audio_note`）。
- **阈值零漂移**：`AUDIBLE_RMS`/`NONSILENT_RATIO` 不抄常量，**运行时从 `atl-audio-probe.sh` 逐字抽取**（自检 S1 断言 = 200/0.02）；
  采集口径继承 probe（专用 null-sink monitor + **parec 优先**，PITFALLS #841/#842 的既修面）。
- **`--tap` 为什么只对 tunnel 开**：该 App 只在 `PlayTone()` 时 Enqueue，进 PlayScene 需要一次「tap to start」真实点击
  （`reports/atl-input-r25-20261205.md`；xdotool/XTEST，PITFALLS #846）。不带 `--tap` 的 silent 是「没人点」，不是「没声音」。
  其余 4 枚样本无音频输出 ⇒ `audio=n/a` + 注明「该样本无音频输出，不作为未测」。
- **自检（离线，9 断言含 5 NEG）**：S1 阈值=200/0.02；S2 POS r25 实测读数⇒audible；
  **S3 NEG 全 0⇒silent**；**S4 NEG 单阈值不足⇒silent**（双阈值同时才放行）；
  **S5 NEG verdict.tsv 缺列/坏词/越界值⇒invalid**（拒收，不默认）；S6 POS 合法 verdict 折列；
  **S7 NEG 非音频样本必须 n/a**；**S8 NEG 音频样本缺 probe 产物⇒invalid**；S9 --help 契约。
  读数：`PASS=9 FAIL=0`（`out/atl-r26-20261205/selftest.log`）。
- 踩坑留痕（本脚本内已修，不动 probe）：probe 的 verdict.tsv 用普通 `echo` 写 ⇒ 分隔符是**字面量 `\t`**，
  解析端先归一（`sed 's/\\t/\t/g'`）再按真 tab 分列；probe 产物落 `-o <dir>/<stem>/verdict.tsv` 两层目录，合并按此路径取。

## §2 矩阵读数（`matrix-20261205T150418Z-remerge.tsv`，6 行）

| apk | stage/attribution | audio | audio_note |
|---|---|---|---|
| demo_app | 5-window ran_ok | n/a | 无音频输出，不作为未测 |
| gles3jni | 5-window ran_ok | n/a | 同上 |
| sample_sdl2_app | 5-window ran_ok | n/a | 同上 |
| ndk_sample_endless_tunnel | 5-window ran_ok | **audible** | **rms=4632.3**；阈值 200/0.02；专用 null-sink monitor；parec；`--tap` |
| sample_unity_app | 3-native vulkan | n/a | wrap 前缀既有态（无 T110 守卫），见下 |
| sample_unity_app@atl-20261205-r22 | 5-window ran_ok | n/a | 确认行：r22 前缀同命令 ran_ok ⇒ 非本轮回归 |

tunnel 证据链：`audio-ndk_sample_endless_tunnel/ndk_sample_endless_tunnel/{capture.wav,verdict.tsv,rms.tsv}`，
`verdict=audible / rms=4632.3 / peak=32768 / nonsilent_ratio=0.0569 / capture=parec 14s / sandbox_rc=0`
（与 r25 实测 4632.4 同量级，复现性好）。沙箱行原件：`sandbox-matrix-20261205T145605Z.tsv`、`sandbox/`。
对比旧矩阵：r24 = 4 枚（sandbox 口径）→ 本轮 5 枚 + 确认行，`ran_ok` 面 4/4 保持，gles3jni 仍 `ran_ok`（r25 口径）。

**sample_unity_app 的 `3-native vulkan` 读数说明**：本轮矩阵统一用现役默认前缀 `atl-wrap-20261205`
（与 r24/r25 一致）；该前缀不含 T110 的 `native_window.c` 守卫，unity 在其上是既有已知态（r22 前 unity 本就
`3-native/vulkan`）。为排除「本轮引入回归」的疑义，用 `atl-20261205-r22` 前缀同命令复跑 =
`5-window ran_ok`（`unity-r22-confirmation/sample_unity_app/stages.tsv`）。本轮对 ATL 树零改动，
不存在回归面。（同轮 lane a 的 limbus/设备工作与本 lane 无共享状态。）

## §3 MediaCodec 缺口取证（指针）

一句话：**整块未构造**——前缀 23 枚 `AMediaCodec_*` + 14 枚 `AMediaFormat_*` + 1 枚 `AMediaExtractor_new`
全导出但全为桩（`mov $0x0,%eax;ret`，binary 三处 objdump 实证），NDK API 另缺 9+ 枚（getName/configureSimple/
getInputImage/getOutputImage、AMediaExtractor 其余 ~19 枚）；3 样本零需求 ⇒ 不阻塞现役读数。
补法三档与成本见 `reports/atl-mediacodec-gap-r26-20261205.md`；TSV：`out/atl-r26-20261205/mediacodec-symbols.tsv`
（31 行，present 22 / missing 9，两态都有）。

## §4 不回归 + 基线只读证明

- `baseline-md5.before.tsv` / `baseline-md5.after.tsv`：两前缀（`atl-20261204`、`atl-wrap-20261205`）各 9 关键件
  （libandroid.so/.0、libpthread_bio.so.0、libc_bio.so.0、libdl_bio.so.0、libstdc++_bio.so.0、
  android-translation-layer、dalvikvm、dex2oat）md5 **前后逐字节一致**（`cmp` 通过）。
- 真跑期间唯一前缀写动作 = 0；`unity-r22-confirmation` 只读绑定 r22 前缀（其 stages.tsv 写在 out/）。
- null-sink 收尾：`pactl list short modules | grep -c null-sink` = **0**（probe 用完即卸）；本 lane 无 vscreen 残留
  （lob-remake 会话 13:05 起常驻共享，早于本 lane 开工；孤儿游戏/Proton 进程 = 0）。

## §5 未做项与边界

- `0xd8` 真 swapchain（T109 出列项）、WebView（双档决策）：本轮不碰（PLAN §3 裁定）。
- MediaCodec 解码可见性：不投（零样本需求 + 大件成本，见 MediaCodec 报告 §3）。
- `atl-audio-probe.sh` 的字面量 `\t` 写出（普通 echo）属可改进项，但本轮**禁改**该脚本 ⇒ 只在解析端归一；
  若要修请父代理另派。
- 未写 `INDEX.md`/`TASKS/README.md`/`TASKS/NEXT.md`/`DEVICE/*`/`RESOURCES/*`；`TASKS/next/T105.md` 仅追加一节（≤25 行）。
