# #838 合成器/GSK 自己打的 VK 提示被当成 App 的 Vulkan 失败 ⇒ 4 枚 APK 全判 `vulkan`

> 发现：2026-12-05 12:0x（第十七轮 lane a 登记，父代理验收时修复并重跑）。
> 取证：`reports/atl-opensles-20261205.md`「★父代理验收补充」、
> `out/atl-t107-20261205/sandbox-matrix-20261205.tsv`（修前/修后两版读数）。

## 现象

ATL 的六类归因夹具（`scripts/atl-run.sh` 与 `scripts/atl-sandbox.sh` 各自抄写了一份 `attribute()`）
把带原生库的 4 枚 APK **一律**判成 `3-native / attribution=vulkan`，包括纯 Java 之外的
`gles3jni`（应 `gl`）、`sample_sdl2_app`（应 `ran_ok`）、`ndk_sample_endless_tunnel`（补了 OpenSLES shim 后应 `ran_ok`）。

## 成因

vulkan 关键词里含 `swapchain`，而 **GSK/GTK 自己**会打：

```
Gdk-WARNING: vkQueuePresentKHR(): A swapchain no longer matches the surface properties
             exactly, but can still be used to present to the surface successfully. (VK_SUBOPTIMAL_KHR)
```

这是**良性呈现提示**（窗口照常出、App 照常跑），却先命中 `swapchain` ⇒ 归因优先级里 vulkan 在 gl/ran_ok 之前 ⇒ 判据恒 `vulkan`。
两处 `attribute()` 是抄写关系，只改一处仍然会红（本轮实测：改 `atl-run.sh` 后矩阵脚本走 `atl-sandbox.sh` 的副本，读数不变）。

## 修法 / 判据

- 计数前先剥掉这两类行：`grep -avE 'VK_SUBOPTIMAL_KHR|vkQueuePresentKHR'`，再匹配 vulkan 关键词（两处同步，留互指注释）。
- 单测（阴性对照）：一行 `onWindowFocusChanged - yay!` + 一行 GSK 提示 ⇒ 必须 `5-window ran_ok vulkan=0`；
  修前是 `3-native vulkan`。
- 修后重跑矩阵（同命令）：`demo_app 5-window ran_ok` · `gles3jni 3-native gl` · `sdl2 5-window ran_ok` ·
  `tunnel 5-window ran_ok`。

## 规则

判据关键词要带上「**谁打印的**」：日志面里合成器/工具链自己的提示（GSK、Mesa、Gdk）与 App 的失败混在同一 stderr 流，
只按关键词统计必然把良性提示算成缺陷。新加归因关键词时必须配一条「良性样本必须不命中」的阴性对照；
同一逻辑抄成两份时就当两处都要改（本轮 `atl-run.sh` / `atl-sandbox.sh`）。

## 补充（2026-12-05 第二十一轮收口）：同一族的第二种行 —— GSK 自己的 `vkCreateDevice` 失败

宿主显存被占满时（实测 `LimbusCompany.exe` 持 6.9 GB / 8 GB），GTK/GSK 会打：

```
(android-translation-layer:2): Gdk-WARNING **: Vulkan: Loader Message: terminator_CreateDevice: Failed in ICD /usr/lib/x86_64-linux-gnu/libGLX_nvidia.so.595.99.02 vkCreateDevice call
(android-translation-layer:2): Gdk-WARNING **: Vulkan: Loader Message: vkCreateDevice:  Failed to create device chain.
(android-translation-layer:2): Gdk-WARNING **: vkCreateDevice(): Initialization of an object could not be completed … (VK_ERROR_INITIALIZATION_FAILED) (-3)
```

3 行/枚，命中 `vkCreate[A-Za-z]*|VK_ERROR_[A-Z_]+` ⇒ `vulkan=3` ⇒ `5-window ran_ok` 被降级成 `3-native/vulkan`，**而 `window_hit=1`（窗口照常出）**。
同宿主机同一命令三次复跑：修前 **3/5** `ran_ok`、强制 lavapipe **5/5**、修后（显存仍被占）**5/5** 且 `sample_unity` 的 `signal=2 / atl_rc=10` 照实计数。证据 `reports/atl-pthread-0xd8-20261205.md` §10。

**修法（已应用，`scripts/atl-run.sh` + `atl-sandbox.sh` 两份同步）**：`nv=` 的剥离正则加 `Gdk-WARNING|Gtk-WARNING`。
判据依据仍是「谁打印的」：App 侧行从不带这两个前缀，而 `[Vulkan Loader] ERROR: vkGetDeviceQueue: Invalid device`（App 自己的 Vulkan 死法）不带它们、继续计数。
**可复用的读法**：矩阵结果与宿主 GPU 余量耦合 —— `nv>0 && window_hit=1` 时先看这几行是不是 `Gdk-/Gtk-` 前缀，再谈「回归」。
