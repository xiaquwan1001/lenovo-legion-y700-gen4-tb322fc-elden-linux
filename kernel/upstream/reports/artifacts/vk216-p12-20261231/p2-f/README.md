# P2-F · 闪光灯反向复核（2026-12-31 UTC）

**3 枚中 0 枚可整撤；2 处需修正：四路 OTST 限值不等价，外置 NTC 数值不能直接当作校准后的摄氏毫度。** 另有 1 个清通道重试盲区。仅源码与整数模型，未上机、未部署。沿用[上一轮编号与基线](../../../vk216-align-20261231.md)：D `69c52fc03802`、[T](https://github.com/torvalds/linux/commit/f69035c81d74357401522b7e4275fa6d7f482a85)、W `9766fd32f903`。D/W 同板 DTS、同 `drivers/leds/flash/leds-qcom-flash.c`（下称 F；未标树的行号取 D）。

| 件 | 旧判断 → 复核 | 撤件条件 |
|---|---|---|
| #13 电源与控制 | 保留电池预算 → **维持并修正 OTST 等效性**。T 不只是少电池；片内过温也会给出更大的电流，且外触发不走相同检查。 | 有等效电池来源、单位与方向证据，三入口限流、四路降额、LMH、计时与错误关断均对照后再拆；资源释放可独立对齐。 |
| #17 NTC binding | 保留 → **补条件**。只给 `qcom,spmi-flash-led.yaml` 增加成对的 `io-channels` / `io-channel-names=flash-ntc`，单通道、声明毫摄氏度；电源三属性属于 #13，板节点不在这三枚内。 | 等效 binding 覆盖实际通道及量纲，或板与消费者一并迁移；仅删 schema 不会关掉运行时保护。 |
| #18 NTC guard | 外置独立保护 → **修正温标、关断范围**。确有独立于片内 OTST 的输入，但与 thermal zone 共用一次传感链，不能互相证明标定，重试也非无条件。 | 替代路径须实测温标、断短路、降温复归、持续灯/内外触发、写失败与卸载，不能只保留 passive trip。 |

## 入口与差异

- `arch/arm64/boot/dts/qcom/` 下 `pm8550.dtsi:58–62` 的 `led-controller@ee00` 由 `sm8750-lenovo-elden.dts:2611–2625` 开启，通过 fallback `qcom,spmi-flash-led` 匹配；后摄 `:2325` 指向同一灯。源 1、4 → 位 0、3（掩码 0x9），只支持 F:1175–1210 的四路 0x07；三路会被 F:1032–1043 拒绝。总上限 torch/flash 1/2 A，总步长 10/25 mA，闪光最长 1280 ms。
- [T 驱动](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/leds/flash/leds-qcom-flash.c#L290-L317) 与 F:482–514 比较：假设最大闪光、无其他负载和更低电池上限，STATUS2 仅 bit5 / 仅 bit4 / 两位同置，T 按 OTST2 优先为 **1000/500/500 mA**，D/W 按 OTST1 优先为 **200/500/200 mA**。寄存器位相同，哪个策略适配硅片未证实。T:636–643 外触发只切模块和选通；F:810–815、903–910、927–932 均到 `qcom_flash_apply`，先关旧输出，临时压低阈值读 OTST，尝试恢复全部阈值，错误不再开灯；再核电池、按步长向下取整、核 NTC。四路 LMH 看累计**闪光** ≥1 A，不含 torch。10 ms 定时 T:400–404 与 F:576–578 分别写 0x81/0x80，1280 ms 同为 0xff，不能只测最大值判等效。

## 电池与传感器

- `pmic_glink.c:182–193` 将父 OF 节点传到辅助设备，`qcom_battmgr.c:1777–1795,1829–1848` 同源注册电池、USB、无线。`power_supply_core.c:651–685,701–730` 的 `devm_power_supply_get_by_reference()` 可取首个同父引用，**不判类型或唯一性**；不能直接替 F:274–332 的枚举（无电池 defer、重复拒绝）。#13 依赖 POWER_SUPPLY；F:226–240 配通道还须 IIO 可达且为 IIO_TEMP。
- F:335–377 以 µV、µΩ 算安全放电上限，取 4.5 A 与 `(OCV−2.85 V)/R` 的较小值，扣负向放电，再以负载电压、90% 和 3.9 V 算 LED 电流。D `qcom_battmgr.c:566–575,1539–1549,1579–1580`、W `:648–657,1632,1671–1672` 对 OCV、R 直接传值；板 `:1313` 配合 #11 翻转 CURRENT_NOW，不能只取 T 的 USB 输入限流。**模型**：3.5 V、200 mΩ、放电 2 A → 800 mA；方向反或误把 200 mΩ 填成 200 µΩ 均放至 2 A；放电达 3.25 A 或 OCV 到下限 → 0，F:722–726 拒绝。三次读非原子，运行中 NTC 工作者不重算预算；固件量纲及插拔瞬态未证实。
- 板 `:1128–1139,2616–2617,3317–3326` + `qcom-adc5-gen3.h:11,53`：SID 1、AMUX2 100 kΩ 上拉 → `0x145`，thermal 与 IIO 同号。`drivers/iio/adc/qcom-spmi-adc5-gen3.c:321–358,396–417,585–589` 匹配虚拟通道并用 PM7 100K 表，`drivers/iio/inkern.c:735–745,757–760` processed 倍率 1。`qcom-vadc-common.c:121–290,354–365,533–556` 的 168 点 Y 值均按 **1024** 递增，100 kΩ → 25600、5412 Ω → 102400；不是每档 1000。若每档代表 1°C，125000 约对应 **122.07°C**，非 125°C；这是表格推断，不是实温，不能据此直接改阈值。`drivers/thermal/qcom/qcom-spmi-adc-tm5-gen3.c:155–165,252–256,310` 可复用测温与越阈通知，但反算也用同表，板区无灯的 cooling-map。
- F:248–266 读错或 ≤0 拒绝（含真低温），≥125000 锁热，严格 <124000 解锁。D/W 正反模型 ADC 码 **443/444 → 125046/124954；455/456 → 124055/123979**。不能以两处都写 125000 证明实温一致。

## 关断边界与公开对照

F:617–676,741–768：开灯后约 1 s 轮询；仅软件闪光另排 timeout，外触发有硬件计时，torch 无硬件计时。已 enabled 后清通道失败会置 `ntc_stop`，即使降温仍重试；**反例**：首次开通道写报错且回滚清通道也报错，`enabled` 仍假，不排重试，提前返回也未退账、未关模块。是否发生写已到达而总线报错未证实。清通道成功后模块/LMH 写错也不走该重试。F:1111–1135,1267 的 clamp 失败靠 devres 逆序释放 V4L2、注销 LED、取消工作；`drivers/leds/led-class.c:623–626` 注销请求 OFF 并 flush，不证明总线写成功，F:1276–1282 无独立 shutdown。

截至 2026-12-31 04:15 UTC 查 Patchwork 1.2 `linux-arm-msm`，`leds-qcom-flash` 14 条、`flash thermal` 2 条。核读 [12 月 22 日 PMI8950 v3 2–3/4](https://patchwork.kernel.org/series/1251350/) 原 diff：15119280 抽 hw_ops，可借分派；15119279 新增两路 0x01，非本板四路，不带上述预算/NTC。另核 [13724492](https://patchwork.kernel.org/series/868671/) 为片内降额，[14893774](https://patchwork.kernel.org/series/1187007/) 为释放前递减，不能再叠数组释放。未列入[原 manifest](../../vk216-align-20261231/manifest.tsv)，无原哈希可比；状态不作合入证明。本地无 next 对象，next 范围沿用旧报告，未遍查其他列表、评论或更晚版本。

仓根运行 [离线复核](check.py.txt)：`python3 kernel/upstream/reports/artifacts/vk216-p12-20261231/p2-f/check.py.txt`。依赖 Python 3 标准库、Git 与本地 D/T/W 对象。表格和部分常数从源码读取，分支为手工整数模型，非驱动执行、DTB 或实机结果。
