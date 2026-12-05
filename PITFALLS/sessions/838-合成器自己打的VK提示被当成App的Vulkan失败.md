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
