# 闪光灯与外置 NTC（2026-12-31）

**vk216 的 3 枚保护补丁中，0 枚可整撤。** [P2-F 复核](../../upstream/reports/artifacts/vk216-p12-20261231/p2-f/README.md)只比源码和整数模型：日用 D `69c52fc03802`、主线窗口 T `f69035c81d74`、试迁 W `9766fd32f903`。本次迁移未上机、未部署，不改变限流或温度阈值。

## 先核关断，再比保护

- **关断重试**：[首次开启与回滚双失败](reports/flash-stop-decision-20261231.md)主机注入，原件 0/24 自主重试，[候选补丁](patches/0001-qcom-flash-retry-stop.patch) 24/24。按本灯掩码读回清零再退账；候选未上机、未部署。[vk212 实机样本](reports/artifacts/flash-stop-20261231/vk189.tsv)有灯控但无外置 NTC 引用，不能替 vk218 签收。
- **四路 OTST**：最大闪光、仅 STATUS2 bit5 置位、无其他负载或更低上限时，模型给出 T **1000 mA**、D/W **200 mA**。不是实测电流，也不能据此判定哪一档适配硅片。
- **外置 NTC**：thermal 与灯控 IIO 共用 `0x145`，不能互证标定。PM7 表每档递增 1024，`125000` 不能直接认作 125 °C；实温、断短路响应和降温复归未证实。片内 OTST 不能替代外置探头。

从仓根运行[复核脚本](../../upstream/reports/artifacts/vk216-p12-20261231/p2-f/check.py.txt)，标准输出应与[原结果](../../upstream/reports/artifacts/vk216-p12-20261231/p2-f/result.txt)逐字节一致。需 Python 3、Git 和 `kernel/cache/src/elden-75-window` 中的 D/T/W 对象；脚本不执行驱动或注入故障。

~~~sh
python3 kernel/upstream/reports/artifacts/vk216-p12-20261231/p2-f/check.py.txt
~~~

## 撤件条件

编号按 [vk216 实际清单](../../build/reports/artifacts/daily-elden-20261230T152154Z/B01/series.tsv#L15-L20)，日用补丁留在原位。更换目标树后逐项对照，保护行为需上机验证。

| 日用件 | 可以撤下的条件 |
|---|---|
| [#13 电池预算与限流](../../thermal/patches/daily-elden-20261230T044140Z/H05/0005-qcom-flash-limits.patch) | 确认电池来源、电流方向及内阻单位；持续灯、软件闪光、外触发三入口均核四路降额、LMH、计时及出错关断。 |
| [#17 NTC 绑定](../../thermal/patches/daily-elden-20261230T044140Z/H05/0009-dt-bindings-flash-ntc.patch) | 等效绑定覆盖实际通道和量纲，或板级描述与消费者一并迁移。 |
| [#18 NTC 保护](../../thermal/patches/daily-elden-20261230T044140Z/H05/0010-flash-ntc-guard.patch) | 在三入口验证温标、断短路、过热关断、降温复归、写失败与卸载；仅有被动热区不够。 |

**上游对照**（沿用 [P2-F 的查询范围](../../upstream/reports/artifacts/vk216-p12-20261231/p2-f/README.md#L27)）：[PMI8950 v3](https://patchwork.kernel.org/series/1251350/) 可参考硬件操作分派，但两路实现不等于本板四路。[片内降额](https://patchwork.kernel.org/series/868671/)与[释放顺序](https://patchwork.kernel.org/series/1187007/)也不覆盖电池预算和外置 NTC。另见[电池属性撤稿复盘](../../../device/archive/20261219-reports-old/reject-handling-20261201.md#L21-L30)：本地驱动与绑定不能证明主线上已有消费者。

## B18 历史备料

以下两版是 libcamera 控制与 DTS 监测方案，不是上表的日用补丁。[补丁格式核对](reports/b18-patch-check-20261231.md)：11 月 13 日的 libcamera 初版缺文件头，仅供对照。[11 月 17 日主机报告](../../../device/archive/20261219-reports-old/主机侧-B18-20261117.md)的编译结果不能证明关断等效。

| 版本 | libcamera | DTS | 配套说明 |
|---|---|---|---|
| 2026-11-13 | [0001](camera/patches/b18-flash-led-20261113/0001-libcamera-simple-expose-flash-subdevices-as-camera.patch) | [0002](dts/patches/b18-flash-led-20261113/0002-arm64-dts-qcom-sm8750-lenovo-elden-add-flash-LED-NTC.patch) | [初版](thermal/patches/b18-flash-led-20261113/README.md) |
| 2026-11-17 | [0001](camera/patches/b18-flash-led-20261117/0001-libcamera-simple-expose-flash-subdevices-as-camera-controls.patch) | [0002](dts/patches/b18-flash-led-20261117/0002-arm64-dts-qcom-sm8750-lenovo-elden-add-flash-LED-NTC.patch) | [重做版](thermal/patches/b18-flash-led-20261117/README.md) |

[H05 初次交付的 NTC 行](../../build/reports/artifacts/daily-elden-20261230T044140Z/H05/initial/platform.tsv#L9)引用的是[重做版第 24 行](thermal/patches/b18-flash-led-20261117/README.md#L24)。该表由[交付清单](../../build/reports/artifacts/daily-elden-20261230T044140Z/H05/initial/deliveries.sha256#L17)固定哈希，保留当时的路径，不作为取件入口。
