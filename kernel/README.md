# elden 内核

[构建](build/scripts/build-kernel.sh) · [日用验收](build/drafts/vk214-daily-acceptance.md) · [主线路线](upstream/reports/elden-kernel-roadmap-20261231.md) · [上游投递](upstream/README.md)

[env-build.sh](../device/scripts/env-build.sh) 从 [current-tree](general/patches/current-tree) 读取相对仓根的内核路径，`KDIR` 可覆盖。目录名里的 `-next` 不是 Linux 的 linux-next，也不决定编译哪棵树。

- [日用测试](daily-next/)：同一候选的[启动与恢复](build/reports/daily-d00-window-20270102.md)、[显示和触控](daily-next/display-input/)、[音频](daily-next/audio-haptics/)、[无线](wifi-bt/reports/vk218-bt-peri-20261231.md)、[USB](usb/reports/dwc3-v19-hwtest-result-20261229.md)、[媒体](daily-next/media/)、[传感器](daily-next/platform/)和[挂起](daily-next/suspend/)。[历史 RUN](build/reports/artifacts/) 的签收与文件摘要绑定。
- [保护与恢复](reliability-next/)：供电、温控、看门狗、[pstore](reliability-next/pstore/)、[Iris 暖启](reliability-next/iris-shutdown/)和 [USB 恢复](reliability-next/usb-recovery/)。
- [主线对齐](mainline-next/)：基线、回移、板级节点与子系统差异。跨子系统的同一系列按 `<系列>/<子系统>/drafts/` 组织，如 [DWC3](dwc3/)。

## 构建踩坑

- 裸 `make` 会按宿主架构改写 `.config`。[配置片段](build/patches/)经 [apply-kernel-fragment.sh](build/scripts/apply-kernel-fragment.sh) 解析依赖；[模块化边界](MODULAR-BOUNDARY.md)由 [构建前检查](build/scripts/kbuild-sanity.sh) 校验。
- 引导分区上限 96 MiB。ABI 相关配置变化后，即使 UTS 同名也要重编并[部署整套模块](build/scripts/deploy-modules.sh)。
