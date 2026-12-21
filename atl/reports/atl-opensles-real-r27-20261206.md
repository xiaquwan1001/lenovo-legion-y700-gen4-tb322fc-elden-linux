# T107 续做：真库 `libOpenSLES.so.1` 在沙箱档也 `5-window ran_ok` + **audible**（2026-12-06 第二十七轮 lane d）

> 一句话：T107 里「真库留桌面集成/真机、矩阵继续用 shim」这条口径可以改——**上游现成的
> `libopensles-standalone` 在沙箱档里既跑到 `5-window ran_ok` 又真出声**（`audible` RMS=5174.4），
> 且没有过去那种「SDL2 后端打 64 条 GL 行 ⇒ 归因 gl」的噪声（`gl=0`）。
> 过程中还修掉两个会让这条判据**跑不起来**的真缺陷（脚本缺 `+x`、相对 `-o` 路径必失败）。

## 1. 读数（三跑，全部 `vscreen lob-remake`，不碰 `:0`）

| 跑 | OpenSLES 实现 | stage / attribution | 窗口 | 音频判据 | 原始目录 |
|---|---|---|---|---|---|
| A | **真库** `~/.local/atl-opensles-20261205/lib/x86_64-linux-gnu/libOpenSLES.so.1` | `5-window` / `ran_ok`（`lifecycle=3 signal=0 gl=0`） | `window_hit=1`（960×540） | **audible** RMS=5174.4 peak=30054 ratio=0.0694 | `out/atl-audio-r27-real-opensles-b/` |
| A′ | 同上（修完相对路径缺陷后重跑，`-o` 用相对路径） | 同上 | 同上 | **audible** RMS=5174.4（逐位相同 ⇒ 可复现） | `out/atl-audio-r27-real-opensles-c/` |
| B | 我们的 thin shim（r24，`out/atl-t107-20261205/lib/libopensles_shim.so`） | `5-window` / `ran_ok`（`lifecycle=3 signal=0`） | `window_hit=1` | **audible** RMS=5044.0 peak=32768 ratio=0.0669 | `out/atl-audio-r27-shimbase/` |

复现命令（设备无关，纯宿主）：

```sh
# 真库档：把 shim 路径换成真库即可（沙箱只把该文件 ro-bind + LD_PRELOAD，不改任何前缀）
ATL_OPENSLES_SHIM=$HOME/.local/atl-opensles-20261205/lib/x86_64-linux-gnu/libOpenSLES.so.1 \
  scripts/atl-audio-probe.sh --run out/atl-20261204/src/atl_test_apks/ndk_sample_endless_tunnel.apk \
    --tap -o out/atl-audio-r27-real-opensles-c
# shim 档（A/B 对照）：同样命令，去掉 ATL_OPENSLES_SHIM
```

阈值与采集面沿用 `reports/atl-audio-r23-20261205.md` §2（专用 null-sink monitor，`AUDIBLE_RMS=200`、
`NONSILENT_RATIO=0.02`），本轮没有改阈值、没有改 probe 的判据。

## 2. 与旧口径的差别（两处更正）

| 旧说法（T105/T107 2026-12-05） | 本轮实测 |
|---|---|
| 「shim 本身不产生声音」 | **shim r24 起是真实现**：`slCreateEngine` 造真对象图，`Enqueue`/`SetPlayState(PLAYING)` 把 PCM 经 `libpulse-simple` 写宿主 ⇒ shim 档 RMS=5044.0 = audible。「不发声」那句是 r23（只导出符号、恒返回 `SL_RESULT_FEATURE_UNSUPPORTED`）的旧事实 |
| 「真库替 shim 后 SDL2 后端在沙箱内打 64 条 GL 行 ⇒ 归因 gl，真库留桌面集成/真机」 | 真库档 `gl=0`、`5-window ran_ok`、audible。回归可比性也保住了（两档 stage/attribution/lifecycle 完全一致）⇒ **真库现在可以直接用在沙箱矩阵里** |

## 3. 本轮修掉的两个真缺陷（都会让上面的判据跑不起来）

1. `scripts/atl-audio-probe.sh` **缺可执行位**（`-rw-rw-r--`）：文档里写的 `scripts/atl-audio-probe.sh --run …`
   直接 `Permission denied`（实测 rc=126）。已 `chmod +x`（与 `scripts/` 其余入口一致）。
2. `-o/--out` 与 APK 参数**给相对路径必失败**，且报错完全看不出原因：
   `can't create app data dir out/…/appdata/ndk_sample_endless_tunnel.apk_/ (No such file or directory)`
   （沙箱把这两个值当 `--bind` 目标与 appdata 根；相对路径在内层解析不到）。
   已在这两个脚本的参数解析后统一绝对化（`case "$OUT_ROOT" in /*) ;; *) OUT_ROOT="$PWD/$OUT_ROOT" ;; esac`，APK 同理），
   并用 A′ 跑复验：同一命令改成相对 `-o` 后读数逐位相同。

自检（离线，不建窗、不跑 APK）：
`scripts/atl-sandbox.sh --self-test` = **PASS=10 FAIL=0**；`scripts/atl-audio-probe.sh --self-test` = **PASS=2 FAIL=0**
（静音夹具 RMS=0.0 ⇒ silent rc=1；440 Hz 正弦 RMS=6950.5 ⇒ audible rc=0，判据有牙）。

## 4. 未做 / 下一步（都不阻塞）

- **没改矩阵默认**：`scripts/atl-sandbox-matrix.sh` 仍走 shim。是否把默认换成真库 = 一次口径决定
  （真库要 `libSDL2-2.0.so.0` + `libsndfile.so.1`，shim 只要 `libpulse`；本机两者都在）。
- **上游面**：`libopensles-standalone` 本来就是 ATL `doc/Build.md:84` 的可选依赖（不是缺口），
  因此 T107 的「②正解 = 在 bionic_translation 补 OpenSLES 子项目」前提仍应作废；要提的只有
  「ATL 文档里把 OpenSLES 标成交付前置」这类建议，**外发需批准**（本轮零外发）。

## 5. 回退

删 `out/atl-audio-r27-*` 即净；脚本改动 = `git checkout -- scripts/atl-audio-probe.sh scripts/atl-sandbox.sh`
（`chmod +x` 位随 `git checkout` 一起回退）。
