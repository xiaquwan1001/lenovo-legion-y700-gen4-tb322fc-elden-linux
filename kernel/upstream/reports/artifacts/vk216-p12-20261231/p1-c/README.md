# vk216 #24 · P1-C 反向复核（2026-12-31 UTC）

**4/4 投稿 diff 校验相符，3 份诊断 DTB，0 项可直接撤。两处调序：先补查供电系列带出的 repeater，再谈扩外设；GPU 开启时同步核温控，不能把 W 温表当纯追加。** 按键可独立先验；GMU 默认维持；microSD 与 DSP 不提速。未上机、未部署。

[旧判断](../../../vk216-downstream-review-20261231.md) → [对齐记录](../../../vk216-align-20261231.md)。T=`f69035c81d74`，W=`9766fd32f903`；`git diff 69c52fc03802 9766fd32f903 -- arch/arm64/boot/dts/qcom/{sm8750-lenovo-elden.dts,sm8750.dtsi}` 无差异。行号未标 W 均为 T。

## 已投：分开算实际覆盖

- **[供电/UFS](https://patchwork.kernel.org/series/1257464/) → 维持 UFS，修正整板供电判断。** 15137115 后 HC/PHY 都 okay，TLMM215 低有效 reset（`ufs-qcom.c:1648`），[HC](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/ufs/host/ufshcd-pltfrm.c#L132-L192) VCC/VCCQ 1300/1200 mA， [PHY](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/phy/qualcomm/phy-qcom-qmp-ufs.c#L1348-L1351) 两路均有消费者。按顺序追到 VPH：L17B→BOB2、L1D→S7I、L1J→S1D、L3G→S7I，W 相同。未给 VCCQ2 不等于实物不需要，缺项走假设已开。15137116 仅注释；chosen 有 cells 和 ranges，非空，ABL 必需性未证实。撤 UFS 差异前验冷启枚举、负载校验与休眠恢复。
- **[自动评论](https://patchwork.kernel.org/api/1.2/patches/15137115/comments/)两处缺供电均能独立复现。** 对 [RPMh 表](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/regulator/qcom-rpmh-regulator.c#L1468-L1516)（551 行传 supply_name）逐个解引用，投稿组合和 W 都是 40 路缺 1：G 组 SMPS4 无 `vdd-s4-supply`，不在上述 UFS 链。新引入 PMIH0108 repeater 默认可用，投稿缺 2/2，W:2649 接 L15B/L5B；[驱动](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/phy/qualcomm/phy-qcom-eusb2-repeater.c#L73-L152) bulk_get 与 init 时 enable 分开，非已证实启动失败。查实走线、实际投票和 USB 恢复前不能撤 W 连接或猜接 G 组。
- **[相机输入](https://patchwork.kernel.org/series/1233413/) → 改为只比 VIN。** 原件第 46 行撞占位说明；抽四属性后 0/4→4/4，与 W 一样全指 `wl2868c_vsys`，不证明同轨。[WL2868C](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/regulator/wl2868c-regulator.c#L149-L235) LDO1/2、3/4、5、7 取对应父源；控制电先取既有 VSYS，仅 `-ENODEV` 退 VIN7，延时后释放 reset。非新增启动时序。核线、两摄上下电和采帧后再撤输入差异。
- **[Iris v2](https://patchwork.kernel.org/series/1254961/) → 维持去重。** 最终 okay、`qcom/sm8750/LENOVO/elden/vpu35_4v.mbn` 同 W:3303，SoC 已挂 video_mem；`iris_platform_vpu3x.c:47–50,198–200` 单 Gen2，[显式名](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/media/platform/qcom/iris/iris_firmware.c#L81-L125)不是缺文件后再试 `vpu35_p4.mbn`。验路径、PAS、解码重开再撤板段，不涵盖 #22 或暖启。

## 下一批的撤件门槛

- **GPU/Zap 优先 → 加温控门。** W:2423 启用 GPU，T 的 GMU 无 status 已可用；[A830 5001](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/gpu/drm/msm/adreno/a8xx_catalog.c#L1406-L1448) 另需 SQE/GMU/AQE，非 Zap 一件。`adreno_gpu.c:82–102,539–598` 显式 Zap 直取 W 的 `qcom/sm8750/gen80000_zap.mbn`，不走普通固件前缀搜索；`a8xx_gpu.c:819–841` 仅特判 `-ENODEV`，不是缺文件也成功。核板签名、渲染及恢复后撤对应段。
- **热表分拆 → 先查覆盖。** gpuss0 原 105°C alert0、125°C critical 仍在，但 map0 从 alert0 不限档变 70°C 固定 5；82/90/105°C 为 8/10/13，最后绑定新 passive3。17 个 OPP 按 bit 0–4 过滤为 **15/14/14/13/11**（`a6xx_gpu.c:2650,2703`）。若按 OPP 数注册，后两档 bin 的 max 仅 12/10，13 超界[返回 EINVAL](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/thermal/thermal_core.c#L771-L781)；`devfreq_cooling.c:425–443` 也可能按 EM 计。非本板必现；实读 bin、max_state、绑定和热响应后才换表。
- **按键维持优先**：依赖供电件引入的 PMK8550 两个 disabled PON 节点及 PM8550 GPIO。W:2654 开电源键、resin 指音量下（`pm8941-pwrkey.c:325,471`）；音量上另需 GPIO6 低有效、上拉配置核对、15 ms 和唤醒（W:1290,2630；`gpio_keys.c:819–829`）。三键事件与唤醒实测后撤。
- **microSD 维持暂缓**：W:2806 还需 GPIO55、两态 pinctrl、L9B/L8B；后者范围 1.8–3.008 V。`sdhci-msm.c:2696`→`sdhci-pltfm.c:92`→`sdhci.c:4605` 确实屏蔽 SDR104/50、DDR50，不证明固定 3.3 V。分速测电压、文件系统写后断电重读前留限制。
- **DSP 分验**：T SoC:2725/6576 回退 SM8550 ADSP、SM8650 CDSP；[PAS](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/remoteproc/qcom_q6v5_pas.c#L927-L938) 读主件和索引 1，单字符串可能直接报错；273/346 另取并认证 DTB。保留 W 的 `qcom/sm8750/{adsp,cdsp}` 各 `.mdt`、`_dtb.mdt` 和分片；两路分别验 PAS/RPC，ADSP 另验 W:2681–2755 的 1/2→3/7、SID 与音频回包再撤，不给 CDSP 套 GPR。

仓根执行 `python3 -B kernel/upstream/reports/artifacts/vk216-p12-20261231/p1-c/check.py.txt`（[脚本](check.py.txt)，需 cpp/dtc/libfdt；默认使用仓内原件）。按[清单](../../vk216-align-20261231/manifest.tsv)核四份 API diff，T 顺贴供电两枚、Iris，再试相机全件与仅 VIN，对照 W；诊断带符号，非生产构建。仅查四条原线程及固定树，更新版、固件库存、运行时均未证实。
