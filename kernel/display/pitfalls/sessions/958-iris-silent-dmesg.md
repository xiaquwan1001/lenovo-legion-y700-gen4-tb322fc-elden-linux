# #958 dmesg 没有 Iris 字样不能判定硬解不可用

旧能力表把「17 个相机节点、日志搜不到 iris」连在一起，后者本身不是判据。2027-01-01 同一生产 boot 的[读回](../../../daily-next/media/reports/artifacts/iris-vk212-20270101/readback.txt)中，保留的 2684 行日志不区分大小写搜 iris 为 0，模块却是 Live；[H.264](../../../daily-next/media/reports/artifacts/iris-vk212-20270101/h264.txt#L145-L153) 和 [HEVC](../../../daily-next/media/reports/artifacts/iris-vk212-20270101/hevc.txt#L145-L153) 都实际使用 Iris。空日志文件或读失败也不能当成「零错误」。

[验收脚本](../../../daily-next/media/scripts/iris_framemd5.py)把两个问题分开：能力看驱动、capture 格式、实际解码器和有序对帧；异常看 FFmpeg stderr 和[非空、前缀完整的内核日志](../../../daily-next/media/scripts/iris-probe.sh)。[离线反例](../../../daily-next/media/scripts/test-iris-framemd5.py)分别覆盖干净但无 Iris 字样、空日志、六类内核报错、错节点、软解回退和坏帧。不要为获得一行正向日志清空 dmesg、重载模块或更换固件。
