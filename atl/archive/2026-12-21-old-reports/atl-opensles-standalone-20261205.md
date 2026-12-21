# ATL OpenSLES：上游 `libopensles-standalone` 自编 + 与 shim 对照（2026-12-05，父代理续做）

> 触发：`TASKS/next/T107.md` 收尾时发现 **GitLab 同组有现成实现** —— ATL `doc/Build.md:84` 的「libOpenSLES（可选依赖）」
> 指向 `https://gitlab.com/android_translation_layer/libopensles-standalone`。**不是上游能力缺口**，是未构建的可选依赖。
> 用户常设授权下直接做（备料/编译/上机级验证），零外发。

## 0. 结论

| 项 | 读数 |
|---|---|
| 构建 | `libopensles-standalone` 克隆 → `meson setup/compile/install` **rc=0**，产物 `libOpenSLES.so.1.0.1`（+`.so.1`/`.so` 软链），前缀 `~/.local/atl-opensles-20261205`（不含系统路径） |
| 符号 | `nm -D --defined-only` 命中 `slCreateEngine` + `SL_IID_*` 共 **50** 条（远多于 shim 的 7 枚） |
| 真跑 | 同一沙箱链、同前缀 `~/.local/atl-wrap-20261205`：tunnel **链接成功并跑起来**（`lifecycle=3` / `signal=0` / `inner_rc=124` / `window_hit=1`，窗口 `com.google.sample.tunnel`） |
| 归因差异 | 真库走 SDL2 → 沙箱里 EGL 起不来，日志出现 **64 条 GL 行** ⇒ 归因判 `3-native gl`（shim 档是 `ran_ok`，因为 shim 静默返回错误、不打 GL 噪声）。**两者都能过链接**，差别只在「有没有把 GL 噪声打出来」 |
| 因此 | 沙箱矩阵仍以 shim 为准（读数干净、可比）；真库用于**将来桌面集成/真音频**，并在真机上重新判 |

## 1. 构建依赖（宿主侧一次性）

- 缺 `javac`（宿主只有 JRE）⇒ `openjdk-25-jdk-headless`（89.5 MB）。
- meson 依赖 `sdl2` + `sndfile` ⇒ `libsdl2-dev libsndfile1-dev`（连带 13 个包，22 MB）。
- 两条安装命令都记在本节；回滚 = `apt-get remove --purge openjdk-25-jdk-headless libsdl2-dev libsndfile1-dev` + 删前缀。

## 2. 复现命令

```bash
build-slot take y700-elden:atl-opensles --jobs 6
cd out/atl-20261204/src && git clone --depth 1 https://gitlab.com/android_translation_layer/libopensles-standalone.git
cd libopensles-standalone
meson setup builddir --prefix=$HOME/.local/atl-opensles-20261205
meson compile -C builddir -j6 && meson install -C builddir
# 用它替掉 shim（沙箱脚本按 ATL_OPENSLES_SHIM 找 provider）：
ATL_OPENSLES_SHIM=$HOME/.local/atl-opensles-20261205/lib/x86_64-linux-gnu/libOpenSLES.so.1 \
ATL_PREFIX=$HOME/.local/atl-wrap-20261205 ATL_P2_OUT=$PWD/out/atl-t107-20261205/real-opensles \
  bash scripts/atl-sandbox.sh --run out/atl-20261204/src/atl_test_apks/ndk_sample_endless_tunnel.apk --opensles -t 45
```

## 3. 判据与已知坑

1. **`ATL_P2_OUT` 必须是绝对路径**：相对路径在 bwrap 里不可见 ⇒ `can't create app data dir … (No such file or directory)`（本轮实测一次）。
2. **前缀必须是 `ATL_PREFIX=~/.local/atl-wrap-20261205`**（带两枚 `libandroid` 补丁）；用默认 `atl-20261204` 会在第一枚 `AKeyEvent_getAction` 再次失败（回归到 P1 的形态，属预期）。
3. `ANDROID_LOG_TAGS='*:v'` 才能看见 `cannot locate symbol` 原文（fake logd 默认 INFO 阈值）。

## 4. 回滚

- 删 `~/.local/atl-opensles-20261205` 与 `out/atl-20261204/src/libopensles-standalone/builddir` 即净；
- 沙箱默认仍用 shim（`ATL_OPENSLES_SHIM` 不设即用 `out/atl-t107-20261205/lib/libopensles_shim.so`）。
- `build-slot drop` 已执行（本轮 `take` 一次）。
