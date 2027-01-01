# 板级节点上游化评审提纲（无签名草稿，2027-01-01）

> 只作评审安排，不是待发邮件，也不是新补丁；正式补丁以[已投两枚](../../../dts/drafts/elden-dts-boot-draft-20261216/README.md)和[本地输入增量](../../../reliability-next/board-power/patches/0001-elden-pmih0108-supplies.patch)为准，一件只存一处。发信须另过 `send-gate.sh` 与用户二次核对。

## 拆分单元

| 单元 | 内容 | 依赖/边界 | 当前证据 | 缺什么才能推进 |
|---|---|---|---|---|
| U1 板级供电与 UFS | 已投 0001/0002：PMIC include、`chosen`、`vph_pwr`、6 个 regulator bank、UFS HC/PHY | 已发，不改快照、不重投 | [files SENT](../../../dts/drafts/elden-dts-boot-draft-20261216/SENT.md)、[P1-C 复核](../../../upstream/reports/artifacts/vk216-p12-20261231/p1-c/README.md) | 维护者意见；运行时签收另计 |
| U2 PMIH0108 repeater 输入 | `&pmih0108_eusb2_repeater { vdd18-supply = <&vreg_l15b_1p8>; vdd3-supply = <&vreg_l5b_3p1>; }` | 独立小增量，保持 `phys` 仍指 PTN3222 | 原厂 8/8 描述、日用/增量端点、驱动 probe bulk_get | 真实提交头与 DCO；缺项运行时影响未证实；是否与 U1 合发由维护者定 |
| U3 USB HS PHY + PTN3222 + 双口 mux/角色 | 两臂 HS PHY、`phys`/角色/唤醒 | 依赖在飞 dwc3/mux 系列；不借本叶扩 USB 范围 | vk218 `phys` phandle、原厂描述、P1-C 供电对照 | 端点图、双口主从、同角色换口、休眠拔插与失败恢复 |
| U4 G 组 SMPS4 父输入 | 只涉及 `regulators-3/smps4` 的 `vdd-s4-supply` | 无走线证据，禁止猜接 `vph_pwr` | 生产 S4G 唯缺父输入；OCP notifier 引用 | 原理图/Lenovo 带 supply 的板 DTS/通断测量 |
| U5 WL2868C 相机输入 | 保持 `wl2868c_vsys` 占位 | 不属 USB/UFS 链 | [WL2868C 取证](../../../reliability-next/board-power/reports/wl2868c-input-rails-20261216.md) | 同上，硬件一手资料 |

## 评审要点（U2）

- 说明只补输入、不禁用节点、不把 PMIC repeater 选为 PHY peer；引用驱动 `phy-qcom-eusb2-repeater.c` probe 取电与 init 使能两步。
- 强调两颗 eUSB2 转接器共享 L15B/L5B 是原厂/参考描述，硬件实测未做；`enable_count` 不是电压/电流。
- 不宣称修复启动故障；不把 `vdd-s4-supply` 从 D 组 `regulators-1` 套到 G 组。
- 负例与验收：见[决策报告第 5 节](../reports/board-nodes-decision-20270101.md)；`dt-validate` 通过后仍须解引用 phandle 验证端点。

## 禁止动作

- 不代签 `Signed-off-by`、不在本轮外发、不改已投快照/发信账/版本台账。
- 不在无设备证据时写“已修复”；不裸 `make`；不经由本叶修改共享脚本或索引。
