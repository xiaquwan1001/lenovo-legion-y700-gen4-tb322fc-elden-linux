# P2-D · vk216 #19、#21、#22（2026-12-31 04 UTC）

**0/3 可整撤，2 处修正、1 处补条件。** #21 两路接收端旧 lane 编号移到新图均越界；#22 Dmitry 11/12 不能当成两项 Gen2 修复，另有 DRC 被当 EOS 的静态反例；#19 两传感器保留，镜头能匹配不等于调焦时序相同。未上机、未部署。

对照[旧判断](../../../vk216-downstream-review-20261231.md)和[反向清单](../../../vk216-align-20261231.md)。D 69c52fc03802、T f69035c81d74、W 9766fd32f903；行号默认 W。D→W 的 media/i2c 与 qcom/iris 无差异。

## #19 · 两颗传感器维持，镜头补条件

T 的 media/i2c 驱动和绑定文件名未见两颗同名件。对照 probe 读数门槛（非实测）：

- 前摄 gc08a8.c:17–25,762–818，0x03f0 要 0x08a8；T gc08a3.c:52–58,1162–75 要 0x08a3，默认 24 MHz。保留 3264×2448 RGGB10。
- 后摄 s5kjns.c:17–26,689–745，0x0000 要 0x38ee；T s5kjn1.c:22–23,1144–50、s5kjn5.c:22–23,2358–65 分别要 0x38e1、0x38e5。保留 4080×3072 GRBG10。三种近名驱动的 OF 表也不匹配；两路均须同 ID、19.2 MHz、四 lane、相同模式/频率及实际连续采帧再逐颗撤。
- [GT9764 v3 和异板反馈](https://patchwork.kernel.org/project/linux-media/patch/tencent_D9A0A9BF766957BDB9C77A8EFA5941993908@qq.com/)只改绑定。T drivers/i2c/i2c-core-base.c:148,544 → i2c-core-of.c:153 → drivers/of/base.c:364–372 遍历 compatible；dw9768.c:530–535 有 gt9769。单 gt9764 不命中它；追加 gt9769 后两驱动各自命中，非跨驱动择优。试验仅开 DW9768，vin/vdd 接 camera_ldo7/5，去旧私参，保持 lens-focus。
- **调焦完成时间不同**：gt9764.c:36–96,112–142 成功写 0x03 后等 7 ms，初值 512，关电后等 100 ms。T dw9768.c:81–97,128–194,211–318,355–398,493 同为 swapped word，但普通调焦写完即返；默认 (63+32)×100×70/100 = 6650 µs 是恢复/停车每步等待下界（步长 16），非普通写等待。初值 0，默认不写 0x07，不能照搬 0x7c；1 s autosuspend 在断电前，不保证断电后间隔。须比较写后首帧与稳定帧远近清晰度、反复关开实测电源间隔及挂起恢复，再仅撤镜头。

## #21 · 修正“按独立 PHY 重画”

[v8 第 6 枚及评论](https://patchwork.kernel.org/project/linux-media/patch/20261202-add-support-for-camss-on-sm8750-v8-6-a07210023c55@oss.qualcomm.com/)仅给六路数量，无 csiphy_res；仍需 7–11 时钟、CSID 调频、980 CSID/VFE、TPG，及[系列](https://patchwork.kernel.org/series/1229265/) 1/3 绑定、13–15 SoC/CCI/MCLK。T camss.c:4532,6462 的 Glymur 资源插入、匹配表重排和第 6 枚上下文不同；第 5 枚 Eliza 冲突非 SM8750 硬依赖。等拆分，不单取 6。

W camss.c:6789 有内置资源，sm8750-lenovo-elden.dts:2254–2372 直连。[第 13 枚](https://patchwork.kernel.org/project/linux-media/patch/20261202-add-support-for-camss-on-sm8750-v8-13-a07210023c55@oss.qualcomm.com/) isp@ac04000 下 port N ↔ 独立 csiphyN 输出 port 1，输入 port 0 ↔ 传感器，各边双向；启用 PHY，vdda-0p9/1p2 转接 L1F/L3G。N=3 后 CCI0/I²C0@56、MCLK3、672 MHz；N=4 前 CCI1/I²C0@31、MCLK4、336 MHz。[第 16 枚 QRD](https://patchwork.kernel.org/project/linux-media/patch/20261202-add-support-for-camss-on-sm8750-v8-16-a07210023c55@oss.qualcomm.com/)仅借图，不借同地址的 CCI1/JN1/24 MHz/700 MHz。

T camss.c:5315–5359,5373–83 无资源表走非 legacy，经可用 PHY 的 0:0 找 sensor；缺边可能 continue。**即使接对边，CAMSS 自身 endpoint 也须从 0–3 改为 1–4**：5290–98 按 base=1 减，0 返回 EINVAL（camss-csiphy.h:24 上限 4）。两路逐一验 notifier、媒体链、RAW 帧内容、切换与恢复后再撤 #21。

## #22 · 保留，分清重合点

iris_probe.c:450 → iris_platform_vpu3x.c:198 是 Gen2。[Neil 11 枚](https://patchwork.kernel.org/series/1222157/)按行为而非贴片判：W 有运行中 START 空操作、STREAMON 重置序号、START 重配、恢复清 stopped、启动期挡 LAST、Gen2 输入不对齐、VP9 seek 与首次未变 PSC 分流、错误 LAST 记账（iris_vidc.c:615 前、iris_vdec.c:413–482,619–678、iris_hfi_gen2_response.c:364–380,707–715）。[3](https://patchwork.kernel.org/project/linux-media/patch/20261125-topic-iris-decoder-drc-fixes-v1-3-58b9f6b3fe86@linaro.org/)分支内更新最小数，W 在 S_FMT 公共尾部更新且空 crop 回填（330–350），非原样。[另案色彩 v3](https://patchwork.kernel.org/project/linux-arm-msm/patch/20261128023628.24408-1-xiaqinghuan@mail.ustc.edu.cn/)在 TRY_FMT 补默认，W 初始化及 S_FMT:351–364 补 709 限幅，不能推出单独 TRY_FMT 一致。

- [Dmitry v2](https://patchwork.kernel.org/series/1247965/) [11](https://patchwork.kernel.org/project/linux-arm-msm/patch/20261218-iris-gen1-fixes-v2-11-5eaaf1d8b652@oss.qualcomm.com/) flush 等待及 [12](https://patchwork.kernel.org/project/linux-arm-msm/patch/20261218-iris-gen1-fixes-v2-12-5eaaf1d8b652@oss.qualcomm.com/) drc_sufficient 置真来自 Gen1；共享 START/DPB 代码仍会影响 Gen2，非 W 重配等价物。Gen2 另看 [2 延迟 CAPTURE](https://patchwork.kernel.org/project/linux-arm-msm/patch/20261218-iris-gen1-fixes-v2-2-5eaaf1d8b652@oss.qualcomm.com/)、[3 保留旧参考至关键帧](https://patchwork.kernel.org/project/linux-arm-msm/patch/20261218-iris-gen1-fixes-v2-3-5eaaf1d8b652@oss.qualcomm.com/)、[19 旧序列结束再报变更](https://patchwork.kernel.org/project/linux-arm-msm/patch/20261218-iris-gen1-fixes-v2-19-5eaaf1d8b652@oss.qualcomm.com/)、[20 非停止且非两种 LAST 空帧回队](https://patchwork.kernel.org/project/linux-arm-msm/patch/20261218-iris-gen1-fixes-v2-20-5eaaf1d8b652@oss.qualcomm.com/)；W:418–420 对 streaming 空帧非普通 LAST 标 ERROR。
- [18](https://patchwork.kernel.org/project/linux-arm-msm/patch/20261218-iris-gen1-fixes-v2-18-5eaaf1d8b652@oss.qualcomm.com/) 用 vb2_is_streaming，[Neil 6](https://patchwork.kernel.org/project/linux-media/patch/20261125-topic-iris-decoder-drc-fixes-v1-6-58b9f6b3fe86@linaro.org/)及 W 用 start_streaming_called，不能视为同谓词。[17](https://patchwork.kernel.org/project/linux-arm-msm/patch/20261218-iris-gen1-fixes-v2-17-5eaaf1d8b652@oss.qualcomm.com/)两处挡 DRC_LAST；W iris_vb2.c:308–316,347–358 和 iris_buffer.c:937,956 三条 LAST 共用仅查 stopped 的 helper（含 [Neil 11 错误路径](https://patchwork.kernel.org/project/linux-media/patch/20261125-topic-iris-decoder-drc-fixes-v1-11-58b9f6b3fe86@linaro.org/)）。普通 PSC_LAST 可置 DRC_LAST，未通知特例可清 LAST，不能一概而论。替换需独立跑 seek、首次/中途改分辨率、错误 LAST、真正 drain、色彩往返及恢复；DRC 不发 EOS，drain 仅一次，不混贴。

## 复核边界

仓根 Python 3、Git、上述对象：[脚本](check.py.txt) 执行 python3 -B kernel/upstream/reports/artifacts/vk216-p12-20261231/p2-d/check.py.txt。实得 ID 排除 3/3、OF 候选 1→2、两路旧/旧号新图/新号新图均 真假真；未 stopped 的 DRC_LAST 发 EOS 谓词 W/v2 为真/假，普通 LAST 真/真，已 stopped 均假。仅源码和谓词，非 DTB 或运行验证。

Patchwork API 1.2 linux-media 标题 GC08A8/S5KJNS/GT9764 返回 0/1/5，[唯一 JNS 为绑定且有流程批评](https://patchwork.kernel.org/project/linux-media/patch/20261027051048.213177-3-xiaqinghuan@mail.ustc.edu.cn/)。另查 sm8750 camss 自 12-01、iris: vdec 自 11-20、gen2 decoder capture 自 12-18，无更新命中；不覆盖异名及其他树。上述 Neil 11、色彩、Dmitry 8、镜头 v3、CAMSS 6/13 共 23 项 UTF-8 diff SHA256 与[清单](../../vk216-align-20261231/manifest.tsv)相符；另核 QRD 和 JNS 原 diff。未重编、未查全后续版本。
