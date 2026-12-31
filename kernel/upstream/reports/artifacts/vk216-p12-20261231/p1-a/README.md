# P1-A · vk216 双 USB-C 与电池（2026-12-31）

**3 项，整撤 0。#9 修正仲裁等价假设，#10 补共享范围，#11 修正限流恢复与单位适用范围。** 未上机、未部署。D=`69c52fc03802`、T=`f69035c81d74`、W=`9766fd32f903`；行号默认 W。T 对照指 T 驱动配 D/W 板描述，不是 T 自带此板。

## #9 双口：不只是画新图

- **旧：**[v19](https://patchwork.kernel.org/series/1255816/)可试换 HS mux，保留 DWC3/UCSI。**补条件：**`sm8750-lenovo-elden.dts:1316–1378,3190–3229`，UCSI 按 `con->num - 1` 找 connector；长/短边 HS 直连 DWC3 **port 0/2 的 endpoint**，`mux-state=0/1`。GPIO29 触发 `drivers/usb/dwc3/drd.c:590–690`，注册两 endpoint 而非控制器 switch；`roles/class.c:133–143,167–193,227–234` 查远端 endpoint。v19 2/3 查有标记父设备下的 **port**，未命中再走普通连接查找；3/3 新文件 `usb-hs-mux.c:234–337` 要独立 mux，port 0/1 注册，port 2 反查控制器。只换类不改 W provider，两 endpoint 都不匹配，回查带标记的控制器又无该 switch，预期 defer；换 T 原控制器但留旧图则两口共用同一 switch，无选线。须移走旧 GPIO 消费者，另设 gpio-mux、`mux-controls`、双向 HS 图和控制器 switch；[配置](../../../../../build/reports/artifacts/daily-elden-20261230T152154Z/B01/final.config.txt) `MUX_GPIO=m`，还需模块可用。SS/DP 非替换对象。
- **新反例：**两口依次 HOST，再首口 NONE，目标口轨迹如下。`drd.c:502–576` 固定长边优先，等待口 `.get` 为 NONE；v19:45–58,159–170 先来先占，等待口读回请求值。故反序时**连切换发生在哪次事件都不同**。

|事件顺序|D/W|v19|
|---|---|---|
|长、短、长退|0→0→1|0→0→1|
|短、长、短退|1→0→0|1→1→0|

- W 同角色异口仍 flush worker，`core.c:195–230,280–354,417–426` 退旧并查 xHCI halt/DEVCTRLHLT 才换 GPIO；失败可锁存错误，后续 NONE 也会被挡，不是自动回滚。最后 DEVICE→NONE 默认仍 peripheral，同口可只调 `pre_set_role` 关 VBUS override（`dwc3-qcom.c:643–657`），不是物理隔离。v19:61–153 同角色不转发，选线或角色失败恢复旧请求，可能复活已退口；回选也失败留 `active_port=-1`。T `drd.c:450–474` 异步返回 0，后续硬件失败不会触发此回滚。[S1](../../../../../usb/reports/dwc3-v19-sashiko-20261229.md)拒绝重叠而非等价接管。
- `typec/ucsi/ucsi_glink.c:375–389,424` 落 SM8550，仅延迟 PDO，无 USB4_IMPLIES_USB。已连接 UFP 但 USB flag=0 时，T `ucsi.c:1389–1399` change 路径因 quirk 为假仍可报 HOST，注册时却过滤；W `1350–1408,2011–2014,2065–2071` 两处均 NONE，注销还清角色并 put。v19 不含这些。**撤件门：**先确定是否接受优先级和读回变化，再分验两向主从、重叠/快拔、无数据、注销重探、失败恢复、休眠及换线前电气静默；不能凭回调成功撤控制器保护。

## #10 PTN3222：维持独立，不是长边专用开关

D/W 同 DTS:2087–2105,3249–3255，`sm8750.dtsi:3272,3389` 共用 M31 → `phy-qcom-m31-eusb2.c:193,290,311` → `phy-nxp-ptn3222.c:26–50,63–65,79–109,127`。C1 数组在 repeater init 解除复位后写 `06←40,07←22,08←65,0a←03`（十六进制），失败复位断供；没有按端口判断或切口重调。T 无此写序列。撤前两边分别对照无覆盖/等效初始化的枚举、误码与恢复，短边是否需要同值未证实。

## #11 电池：通用写接口不等于最后请求必生效

- `qcom_battmgr.c:1863–1864,1889–1908,1942–1955` 按父节点，DT:1306–1313 的 8750 排在 8550 前（`drivers/of/base.c:368,1169`）。T 回落 8550，D/W 选 8750，USB 仍注册 sm8350 描述符。W 反向由父属性触发，含 INT_MIN 防护；[我方 v3](../../../../../power/drafts/battmgr-sdp-20261129-v17/SENT.md)只去 POWER_NOW。`661–683,992–1036,1650–1661` mAh 枚举让 FULL/DESIGN 可读，不对原值乘千，COUNTER 独立，未列 CHARGE_NOW。**[14999142](https://patchwork.kernel.org/series/1215491/)虽标题两款，实际在 else 无条件赋单位；[15113563](https://patchwork.kernel.org/series/1249563/)显式限两款，T 回落会命中，新增 8750 后反而不命中。**均非本板单位证明。
- `usb-psy-name` 指向 qcom-battmgr-usb，DT 用 `phys` 而非旧 `usb-phy`。`gadget/composite.c:2310–2321` → `dwc3/gadget.c:3191–3215` → `core.c:2334–2430`，找不到 psy 可暂存 mA 待 notifier；**已有 psy 但服务 down** 则工作项乘千写 µA，-EAGAIN 只记 debug。W `1208–1227,1688–1699,1730–1735,1818–1855` SET 校长度/属性/result，成功才记请求，GET 另存读值。前次成功 500000，down 时新报 100 mA，若无后续写，UP 开通知成功且仍 SDP，会重试 **500000 而非 100000**；首次无缓存则不写，前次 0 也会重放。不限端口。T 通用 SET 无此恢复；[15010744–45](https://patchwork.kernel.org/series/1218921/)筛选同为 SDP/CDP/PD（不含 DCP/PPS），但提前写记 pending 返回成功，重试前清 pending。撤前核固件原值/方向、早写与重启换源、拒绝/超时及实际限流读回。

仓根运行 `python3 kernel/upstream/reports/artifacts/vk216-p12-20261231/p1-a/check.py.txt`：[源码断言与串行示例](check.py.txt)实跑如上，非 DTB 或硬件测试。Patchwork API 1.2 上述 7 个 diff UTF-8 SHA256 与[清单](../../vk216-align-20261231/manifest.tsv)一致，v19 本地三枚亦一致；[矩阵](../../vk216-align-20261231/matrix.tsv)中系列 T 可贴、W 第 2 枚冲突。未追新 revision、评论或维护树，未测并发、固件及电气时序。
