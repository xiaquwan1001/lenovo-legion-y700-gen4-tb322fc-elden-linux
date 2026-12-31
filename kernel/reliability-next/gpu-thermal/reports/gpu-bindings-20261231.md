# GPU 冷却档：生产核绑定与候选跨 bin 对照（2026-12-31）

**生产 vk212：8/8 热区、32/32 个绑定可见，14 个频点，max_state 13。候选 vk218：32/32 个 DT 映射与生产表相同，按 OPP 数计算有 2/5 个 bin 的最后一级超界。** 本机没有观察到丢绑定；未在 vk218 上采集，本次不调温、不改表。其他 bin 的硬件表现、能量模型（EM）实际参与情况和负载响应未证实。

## 实机怎么区分

[只读样本](artifacts/gpu-bindings-20261231/vk189.tsv) SHA-256 `9a07b1d593409c9e46c26a9bdd520aafc97182bed8a7d8ed692707bec1eb5fed`。文件名沿用 LOCALVERSION；完整 UTS `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` 对应[版本账 vk212](../../../build/versions/vk-registry.tsv#L322)。使用 elden 独占租约、桥锁与 `device-ctl who` 核对生产核与 Linux _b，经 `device-ctl put` 整文件传[采集脚本](../scripts/read-gpu-thermal.sh)到独立 /tmp 目录，sh 执行；同一 boot，pstore 空，临时文件和目录删除并检查，终态 _b、锁 free。没有切槽、改配置、写 sysfs、压测或读取整个熔丝区。最初探查把 DT 的非目录 name 当成 trip，返回非零；采集脚本仅接受带 phandle 的目标，缺映射由宿主拒绝。

- 指定 GPU speed-bin cell 为 e8 00（小端 232）。生产 compatible 为 `qcom,adreno-44050000`，候选为 `qcom,adreno-44050001`，**没有把两版驱动视为同一份**。生产实际 160–1100 MHz 频点序列在本表唯一命中 bit 2；bit 1 也有 14 档但最高 1150 MHz。候选 [A830 表](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/gpu/drm/msm/adreno/a8xx_catalog.c#L1442-L1449)同样把 232 对应到 2，另以本地 5cedc06ef711 源码核对。
- 生产 gpuss0–7 均 enabled / step_wise，采样 34.4–36.3 °C，32 条 sysfs 链接指向 devfreq-3d00000.gpu，trip index 2/3/4/5 对应 70/82/90/105 °C。DT 通过 phandle 单独解析出固定档 5/8/10/13。**105 °C 还有一个未绑定的旧 passive alert0（index 0）**，不能只按温度配对。sysfs 证明的是绑定而非已实际降到的频率。两条 900 MHz OPP 的掩码互斥，先按 bit 筛选再查重。

## 候选边界

使用 [B01 身份](../../../build/reports/artifacts/daily-elden-20261231T050528Z/B01/identity.tsv)的 Image、slim initrd 和 DTB，摘要逐一匹配。另跑 [QEMU 全链](../../../../device/scripts/qemu-full-chain-smoke.sh) 15 s，Linux、EFI-stub、/init、ramfb 4/4；这不是 GPU 验证。候选 DTB 无 /__symbols__，按实际 GPU 节点、OPP 表与各区 trip 的 phandle 读回，17 个频率/掩码对和 32 个映射一致，不依赖节点编号。

| bit | OPP 数 | 最高 MHz | 若按 OPP 注册的最大档 | 超界映射 |
|---:|---:|---:|---:|---:|
| 0 | 15 | 1200 | 14 | 0 |
| 1 | 14 | 1150 | 13 | 0 |
| 2 | 14 | 1100 | 13 | 0 |
| 3 | 13 | 1050 | 12 | 8 |
| 4 | 11 | 900 | 10 | 8 |

候选 msm_gpu_devfreq.c:192 调 of_devfreq_cooling_register；[devfreq_cooling.c](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/thermal/devfreq_cooling.c#L415-L443)可走有效非人工 EM，或 OPP 个数减一。[thermal_core.c](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/thermal/thermal_core.c#L770-L781) 对超界返回 -EINVAL，调用层记录错误继续其他 trip，不是整张表失效。这里的风险只针对 passive3。不把 13 直接改成 10，也不以降低散热力度换取可绑定。下一步在不同 bin 上核实际 max_state、绑定、温升和恢复，再评估可随设备上限变化的最高档语义。

## 复跑（仓根）

~~~sh
g=kernel/reliability-next/gpu-thermal
s=$g/reports/artifacts/gpu-bindings-20261231/vk189.tsv
python3 -B "$g/scripts/test-gpu-thermal.py"
python3 -B "$g/scripts/check-gpu-thermal.py" "$s"
# 有原始候选成品和 pylibfdt 时另加：
b=kernel/build/reports/artifacts/daily-elden-20261231T050528Z/B01/identity.tsv
python3 -B "$g/scripts/check-gpu-thermal.py" "$s" --dtb "$(awk '$1=="DT"{print $2}' "$b")"
python3 -B "$g/scripts/check-gpu-thermal.py" "$s" --require-all-bins  # 预期 rc=1，bit 3、4
~~~

初次候选解析用到了本机 pylibfdt 不提供的字符串列表方法，改读 NUL 分隔的首项后复核通过。[3 组回归](../scripts/test-gpu-thermal.py)含错 trip、异设备、重复频点、错误档、缺行和阈值边界。默认 rc=0 只说明样本自洽，不签跨档放行。
