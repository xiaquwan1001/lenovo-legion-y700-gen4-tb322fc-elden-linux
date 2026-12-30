# H05 6/6

RUN elden-20261230T044140Z，项目 6e2c1cc1557ea14f1fcebf202532fc2f27b30ef5，内核 BASE 38d060ca77529cafec597c5858bb937b4a774b27。仅主机适配；对象树 UTS 7.4.0-debug-vk189-suspend-rustbinder-g38d060ca7752-dirty；没有 boot SHA / boot_id，未上机、未部署。原卡 04:46–05:06 UTC [5/6 原报告](initial/result.md) 的 NTC 缺项由父会话在同一 H05 树接办，12-30 06:34–06:40 UTC 取证。**6/6 仅含驱动、对象及主机测试，不等于实物测温、热安全或放行。**

## 原五项复核

1. [决策表](decisions.tsv) 31 条唯一路径、32/32 个系列/路径，PSCI 文件移位已记；[补丁顺序与完整摘要](series.tsv) 最终 10 枚，前八枚独立重放 tree ca09213ecf0014aa790e4556478727cd8c5faf61，30 个文件、无越界。最后两枚仅在 H05 原有 LED 绑定与驱动上加独立 NTC。全系列相对 BASE +1427/-299。原提取/导出脚本仅记录前八枚生成历史，最终重放以 series.tsv 为准。
2. [编译](build.txt) 含初次 SMR 括号错误 rc=2 和改后 W=1 rc=0，不隐藏失败。两臂 34/34，最后增量见 [NTC 编译](ntc-build.txt)。[最终 34 个 AArch64 对象](port-objects.tsv) 逐件 sha256sum -c 全部命中。IIO=y 原已生效，列入 [53 个必要配置](config.fragment.txt)；.config 前后 cmp=0，SHA 6e9555256e7fb9ec2b8f6bb3508076e6fa57ea19bc20b6c6602d1da90ea0ffc5。
3. [历史 DT](old-dt.txt) 与 [平台锚点](platform.tsv)：两个 connector 0/1 的双向 endpoint、GPIO29、PTN3222 四对参数；同角色异口断旧再选，保留双口，不混 v19/H2 实验方案。[D05 接线矩阵](d05-wiring.tsv) 要求先有独立控制链路；实际角色与 DP 未证实。
4. SM8750 仅翻 BAT CURRENT_NOW，INT_MIN 拒绝，最大负载不充当 POWER_NOW；[PSCI 反汇编](psci.txt) 0xc4000012 / 0x80010001 / 2，限定 elden+RESET2+bootloader，NVMEM 与兜底保留。电流趋势、软进 ABL 未证实。
5. SMR 非 EXID 空闲位只写 GENMASK(30,16)，恢复原值，不置 VALID；导入活动路由并在切换前建立 DPU 只读映射，保持 IOMMU 与温控。对象、编译命令与阈值详见上述日志和初次报告。实际位宽、休眠恢复未证实。

## 第六项：独立传感器，不拿 PMIC OTST 代替

- 原 0012/0013 重放的 LED 源 blob 为 a441b9404b68eaf6d9fe0b52270a6dc7aa395b7b，等于前八枚的结果；旧 DT 无 NTC，只有 OTST/LMH/电池预算/超时，不能按台账标题推断存在 NTC。原厂参考 kernel/dts/reference/stock-elden.dts SHA 1438c5826e3c693cf310ebba05a5a2047954961b7c5c02c16f4c603631610899：243 行 200/500 mA 降流与 2166 行 0x145 和 3097 行 125000/1000 passive 是两条路径。后者是参考监测阈值，不是经验证的安全温度或原厂关断保证。
- 新增 0009/0010：按 [板级必需清单](dt-needs.tsv) 给 flash 控制器配名为 flash-ntc 的 IIO 通道。ADC5 Gen3 的 fwnode_xlate 按虚拟 SID/通道匹配；AMUX2_THM_100K_PU(1) → 0x145，IIO_TEMP/PROCESSED，qcom_vadc7_scale_hw_calib_therm 查 adcmap7_100k。独立延时检查不依赖 thermal zone 的 governor。未配置的其他板行为不变；声明半套、类型错、探测延期不静默忽略。点亮前及已启用期间约每 HZ 检查，读错、<=0 或 >=125000 拒绝/关灯；热锁存须回落至 <124000，恢复只允许下次显式启用。关通道写失败继续尝试关断。原 4ch 200/500 mA、LMH、预算和定时器保留。新增的是本地二级保护，不是校准结论。
- 命令从仓根，变量同初次报告，严格构建槽 JOBS=5。dt-doc-validate 对改后绑定 rc=0；首次单一差异 checkpatch 提示分开绑定，拆为两枚后各 scripts/checkpatch.pl --strict --no-signoff 0/0/0。KDIR="$T" BUILD_SLOT_OWNER="elden:$RUN-H05" flock -w 900 "$O/compile-1.lock" kernel/build/scripts/build-kernel.sh W=1 drivers/leds/flash/leds-qcom-flash.o drivers/iio/adc/qcom-spmi-adc5-gen3.o drivers/thermal/qcom/qcom-spmi-adc-tm5-gen3.o 返回 0；新 LED 对象 29784 B、IIO_CONSUMER 命名空间和三个 IIO 引用均在。原始 $W/ntc/build-ntc.log SHA 8d4af390c146d2ce82b2c0ed72de5de925db825a3c9181b2b6c7f2036fb5ecda（此处 W 为 H05 本地目录）。
- python3 -B "$E/ntc-host-test.py" "$T" rc=0，[测试代码](ntc-host-test.py) 直接抽取五段 C 函数，首次夹具遗漏 lock 字段编译失败，补字段后 -Wall -Wextra -Werror。**主机桩**：[3/3 路径](ntc-test.txt) torch、软件/硬件闪光，39 读、13 写；覆盖半套绑定、延期、错类型、PMIC/预算先拒、读错、零/负、热阈值上下界、在途关断、关断失败再试和过期工作项。未模拟真实锁竞争、中断、ADC 电气或热传递。
- H08 必须回读实际 DTB 的 provider、同一通道双引用、adc-tm、标签、阈值、flash 状态；**缺一不签**。D05 只读核 IIO 与 zone，恒零、越界、错通道或 defer 不放行；勿强加热。当前真实 SID、测温和持续点亮行为未证实。未改共享 DTS、发行配置或设备，无需设备恢复。

[最终证据 SHA-256](deliveries.sha256) 4f2628bbbeed8ad2c8610d9dfb13c239bb2520736fd89133cd0fbddb5f067069；旧报告及其清单保留在 initial/，不作为签收件。原日志时间及摘要见 [raw.tsv](raw.tsv)。
