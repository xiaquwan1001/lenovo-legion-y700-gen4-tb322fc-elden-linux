# #965 AW99706 的 actual_brightness 不一定是硬件读回

[原批 vk218](../../../build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv#L3) 的 HEAD 为 `5cedc06ef711`。复核该树下三件与 HEAD 无差异，配置 `CONFIG_BACKLIGHT_AW99706=y`：

- `drivers/video/backlight/backlight.c:197–198,209–222,244–260`：先赋 `props.brightness`，再调用更新。更新错误经 sysfs store 返回，但没有撤回赋值。没有 `get_brightness` 时，`actual_brightness` 也读这个属性。
- 同目录 `aw99706.c:315–349`：先后写 CFG4、CFG5，错误可中途返回；操作表有 `update_status`，无 `get_brightness`。两列都等于目标，仍不能排除只写了一个寄存器或都没写成。
- `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts:2233–2244`：上限 4095、默认 511；[生产样本](../../../daily-next/display-input/reports/artifacts/d02-production-20270101/sample.txt#L15)甚至在 Off/4 时两列都是 1024。都不能代替候选本轮原值。

[D02 守卫](../../scripts/d02-dpms-guard.sh#L79)在调档前记恢复目标，必须逐次核写返回、同节点双读和屏态。恢复写出错，即使读数看似正确也不重试、不允许自动回程。[隔离反例](../../../build/scripts/test-daily-d02-light.py)让两列先更新再返回 23 或 24，分别验证首次调档错误和恢复错误；同时出错时保留两码。宿主 dash 向 `/dev/full` 执行同式 `printf` 返回 1，只说明该 shell 会报告写错。以上不是设备 I²C 故障复现或亮度实测，亮暗方向和观感仍需现场核实。
