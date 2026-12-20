# #839 GLThread「surface 到手前的正常等待」被当成 GL 失败 ⇒ `gles3jni` 长期被判 `3-native/gl`

> 发现：2026-12-05 14:0x（第十八轮 lane c 定因，父代理独立复核矩阵与截图）。
> 取证：`reports/atl-gles-surface-20261205.md`、`out/atl-t108-20261205/matrix-20261205.tsv`、
> `out/atl-t108-20261205/gles3jni/window.ppm`（960×540、16 061 色）。

## 现象

`gles3jni` 在 ATL 沙箱里被归因夹具判 `3-native / attribution=gl`，看起来像「GLThread 拿不到 EGL surface」
这类真缺口，并因此被列进 T105 的「真墙②（GLES/SurfaceView 呈现）」。

实际这枚 APK **本来就能跑**：窗口出来了、`window_hit=1`，从 X11 Composite 窗口 pixmap 抓到
960×540 的四边形网格（16 061 种颜色），`lifecycle=3`、`signal=0`。

## 成因

GLThread 在 surface 到手前会周期打印**正常等待**行：

```
mHaveEglContext: false
mWaitingForSurface: true
```

归因夹具按 `gl` 关键词计数时把它算成了 GL 失败（`gl=5`…），于是 `ran_ok` 永远排不到。
与 **#838** 同类：**同一 stderr 流里「工具/框架的正常噪音」与「App 的真失败」混在一起，只按关键词统计必错**。

## 修法 / 判据

- 计数前剥掉等待行（`grep -avE 'mHaveEglContext: false|mWaitingForSurface: true'` 一类），再匹配 GL 关键词。
- 阴性对照：`gles3jni` 必须 `5-window ran_ok` 且 `window.ppm` 颜色数远大于纯色（实测 16 061 色）；
  真 GL 失败样本（如 `gbm` 后端探针）仍须判 `gl`。
- 修后矩阵 4/4：`demo_app`/`gles3jni`/`sample_sdl2_app`/`ndk_sample_endless_tunnel` 全 `5-window ran_ok`；
  `tunnel --no-opensles` 仍 `3-native/native_symbol`（判据仍有牙）。

## 规则

**窗口/帧缓冲级证据 > 日志关键词**：判「某呈现路径坏了」必须同时有「窗口存在 + 像素非纯色」这类证据，
否则先怀疑归因而不是实现。归因夹具每加一类关键词，都要配一条「框架正常噪音不得命中」的阴性对照
（本条与 #838 是同一根因的第二次实例，已两次踩到）。
