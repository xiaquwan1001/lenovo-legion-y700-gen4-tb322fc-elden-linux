# Elden 主线板级节点与供电路由备料（2027-01-01，UTC+8）

**已知节点关系里，DT 已证的是连接，不是硬件供电或实测。** M31 USB 高速 PHY 的 `phys` 指向外置 NXP PTN3222（`redriver@4f`），PMIH0108 的 `phy@fd00` 是另一节点；两颗 eUSB2 转接器在日用/增量树共用 L15B/L5B；UFS 四条输入各自可追到 `vph_pwr`；SMPS4（G 组 `vreg_s4g_0p75`）父输入与 UFS 链无关且仍缺，禁止猜接。本轮只做离线资料与宿主检查，未上机、未部署、未提交、未外发、未改已投快照。

## 1. 节点、绑定与驱动归属

| 对象 | 节点（绑定/驱动） | 关键属性 | 归属与说明 |
|---|---|---|---|
| M31 USB 高速 PHY | `phy@88e3000`；`qcom-m31eusb2-phy` 驱动；SoC/板级 PHY 绑定 | `phys = <&...>` 指向 NXP PTN3222 `redriver@4f`；`vdd`/`vdda12` | 不是 PMIH0108 repeater 的消费者；vk218 成品 DTB 解引用 `phys` 与 `redriver@4f` 的 phandle 均为 `0xb8` |
| 外置 NXP PTN3222 | `i2c@a94000/redriver@4f`，`compatible = "nxp,ptn3222"`；`ptn3222` 驱动 | `vdd1v8`→L15B，`vdd3v3`→L5B | USB 数据路径实际 peer；两颗转接器共享两路轨的软件描述 |
| PMIH0108 repeater | `pmic@7/phy@fd00`，由 `pmih0108.dtsi` 默认提供可用节点；`phy-qcom-eusb2-repeater.c`；`qcom,snps-eusb2-repeater.yaml` | `vdd18`→L15B，`vdd3`→L5B | 驱动在 probe 用 bulk_get 取电、init 时 enable；**已投供电/UFS 两枚缺这两项**，日用树已有，增量只补输入不选中它当 PHY peer |
| PM8550VE G 组 SMPS4 | `regulators-3/smps4`，`qcom,pm8550ve-rpmh-regulators`，`qcom-rpmh-regulator.c` | 缺 `vdd-s4-supply` | D 组 `regulators-1` 有 `vdd-s4-supply = <&vph_pwr>`，但那是不同 PMIC bank，不能套用；生产 40 路中唯 S4G 父输入未解，挂在 `regulator-dummy` 下 `use/open=0/0` 且无子项 |
| UFS 主控/PHY | `ufs@1d84000`（`ufshcd-qcom`）与 `phy@1d80000`（`qcom-qmp-ufs-phy`） | HC：`vcc`=L17B、`vccq`=L1D；PHY：`vdda-phy`=L1J、`vdda-pll`=L3G | 四条链分别经 BOB2/S7I/S1D/S7I 到 `vph_pwr`，均不含 S4G；L3G 同时供 USB HS PHY 与 PCIe/USB-DP PHY 等，不能靠关 L3G 做隔离 |
| WL2868C 输入 | `pmic@2f`；`wl2868c-regulator.c` | `vin*`→`wl2868c_vsys` 占位 | 原厂/驱动/仓内均无输入轨映射，保持占位，不属本轮 USB/UFS 链 |

## 2. 已知节点/消费者关系

完整逐项见[节点/消费者矩阵](node-consumer-matrix.tsv)，读数原件见[rails-decision-20270101.md](../../../reliability-next/board-power/reports/rails-decision-20270101.md)与[votes.tsv](../../../reliability-next/board-power/reports/artifacts/rails-20270101/votes.tsv)。

1. **USB PHY 的 `phys` 指向 PTN3222，不是 PMIH0108。** vk218 成品 DTB 用 libfdt 比对 `phy@88e3000` 的 `phys` 与 `redriver@4f` 的 phandle 一致；生产 `88e3000.phy` 驱动为 `qcom-m31eusb2-phy`，`5-004f` 为 `ptn3222`。原厂 8/8 匹配底树 overlay 也用外置 NXP，但那是软件描述，不是八块板或原理图。
2. **PMIH0108 repeater 两路供电共享 L15B/L5B。** 生产窗口 `c400000.spmi:pmic@7:phy@fd00` 绑定 `qcom-eusb2-repeater`，`vdd18`=L15B（父 S3G→VPH）、`vdd3`=L5B（父 BOB1→VPH），但该窗口 `enable_count=0/0`；PTN3222 同两路为 `1/1`。零计数只对应本窗口，不能推断该器件不用电。驱动在 probe 即取两路，因此“节点默认可用但无 supply”是投稿组合的静态缺口；缺项版本是否实际启动告警或失败**未证实**。
3. **两颗转接器共享供电，但数据路径走 PTN3222。** `vdd1v8/vdd18`→L15B（L15B 的 use/open 4/5，其中三票来自音频）、`vdd3v3/vdd3`→L5B（1/2）；计数不是电流或实测电压。不要据此说两者都处于使能状态。
4. **UFS/VPH 消费者与 S4G 分离。** HC `vcc`=L17B→BOB2、`vccq`=L1D→S7I；PHY `vdda-phy`=L1J→S1D、`vdda-pll`=L3G→S7I，末端均 `vph_pwr`，本次使能计数 1/1。四路不含 S4G；`VCCQ2` 未描述不等于实物不需要。S4G 在生产中父级未解、无子消费者，合并原厂树中仅 OCP notifier 的 `periph-6a4-supply` 引用它；Linux 零计数不能推断其他处理器不用该轨。
5. **原厂 USB PHY 还描述 `vdd_refgen`→L1F**，vk218 的 M31 驱动当前只取 `vdd` 与 `vdda12`，**不主张供电描述全等**。两臂 HS PHY 在投稿板 DTS 中为 disabled 且无 `phys`，与生产核不同；USB 节点上游化依赖在飞 dwc3/mux 系列。

## 3. 上游拆分建议

1. **保持已投供电/UFS 两枚不动**（[SENT.md](../../../dts/drafts/elden-dts-boot-draft-20261216/SENT.md)）：UFS、vph_pwr、PMIC include 与 regulators 保持不变；不为修“整板供电判断”而改动已发快照，不把 G 组 SMPS4 猜接到 VPH。
2. **PMIH0108 repeater 两路输入作为独立小增量**：现有[无需签名本地增量](../../../reliability-next/board-power/patches/0001-elden-pmih0108-supplies.patch)只加 `&pmih0108_eusb2_repeater { vdd18-supply; vdd3-supply; }`，保留原厂与板级参考描述，不把 `phys` 改指 PMIC。正式上游前须按内核线规则整理真实提交头/DCO，本次不代签、不重投、不复制第二份补丁。
3. **M31 PHY + PTN3222 + 双口 mux/wakeup 单独成系列**：与已投供电/UFS 解耦，按最终节点核 `phys`、角色/mux 与休眠恢复；不利用本叶资料绕过在飞 [USB 双口 v19](../../../upstream/reports/vk216-align-20261231.md)。
4. **S4G 父输入暂缓**：不作为 UFS 补丁的一部分，也不随 PMIH0108 增量绑带；等原理图/Lenovo 带 supply 的板 DTS/通断测量后再单独修。
5. **评审提纲**见[drafts/upstream-split-review-20270101.md](../drafts/upstream-split-review-20270101.md)：逐项分开“提交、合入、可替换、从日用撤除”，不能以 schema 清零代替行为验证。

## 4. 缺失证据

- **硬件侧**：L15B/L5B 在 PMIH0108 与 PTN3222 两器件引脚上的物理共享、S4G 真实父输入、UFS 各轨实际电压/时序。现有原厂 8/8 是 DT overlay 描述，不是原理图或实测。
- **运行时**：投稿组合缺失 PMIH0108 两路 supply 时的实际启动/探测日志、USB 恢复行为；PMIH0108 repeater 是否在需要时使能；`vdd_refgen` 是否需在 M31 驱动描述。
- **DT 工具局限**：三组对照中删 `#phy-cells` 有诊断，但故意把 `vdd3` 接错到 L15B 时 repeater schema 无诊断、仅板级检查拒绝；故 `dt-validate` 通过不等于端点正确，必须解 phandle/父链核对。

## 5. 复核与最小 DT/绑定验证步骤（仓根）

本轮已跑离线项（结果：`test-rails.py` 6/6 OK；`rails.py` 与 `votes.tsv` diff 空；`shellcheck` 静默；`git diff --check` 空）：

```bash
set -euo pipefail
p=kernel/reliability-next/board-power
python3 -B "$p/scripts/test-rails.py"
python3 -B "$p/scripts/rails.py" | diff -u "$p/reports/artifacts/rails-20270101/votes.tsv" -
shellcheck "$p"/scripts/*.sh
```

需要固定内核 Git 对象、原厂包、`cpp`/`dtc`/`fdtoverlay`/`dt-validate` 时再跑（本轮未声称执行；不以宿主头文件或相近提交替代）：

```bash
t=kernel/cache/src/mail-schedule-dts
python3 -B "$p/scripts/rail_trees.py" --linux "$t" | diff -u "$p/reports/artifacts/rails-20270101/linux.txt" -
python3 -B "$p/scripts/rail_trees.py" --stock device/backup/official-rom-15.10.259 | diff -u "$p/reports/artifacts/rails-20270101/stock.txt" -
python3 -B kernel/upstream/scripts/msg-style-check.py "$p/patches"
"$t/scripts/checkpatch.pl" --no-tree --strict --no-signoff "$p"/patches/*.patch
```

候选 DT 的最小验证顺序（选定独立树后，产物身份另记）：

1. **文本应用**：在已含两枚已投补丁的 `ca0eb21c2777` 后应用 PMIH0108 增量，`git apply --check`；确认只新增 `&pmih0108_eusb2_repeater` 两行 supply。
2. **编 DTB**：只走 `kernel/build/scripts/build-kernel.sh` 编 `qcom/sm8750-lenovo-elden.dtb`（禁止裸 `make`；不写板外共享脚本）。需在独立树且配置已定后执行，并记录 DTB SHA-256。
3. **反解端点**：`dtc -I dtb -O dts` 或 `libfdt` 解引用，确认 `phy@88e3000` 的 `phys == redriver@4f` phandle、`pmih0108_eusb2_repeater` 的 `vdd18/vdd3` 与 PTN3222 `vdd1v8/vdd3v3` 指向同一对 L15B/L5B，UFS 四路与 `vph_pwr` 根不变；不能只看 schema。
4. **绑定检查**：`dt-validate`（含 `qcom,snps-eusb2-repeater.yaml`）与板级 `CHECK_DTBS` 对比基线诊断增量，预期不新增；已知负例：删 `#phy-cells` 应报，vdd3 错轨 schema 不一定报但端点检查必须拒绝。
5. **运行时前门**：先按[日验收/放行规则](../../../upstream/reports/elden-kernel-roadmap-20261231.md)做 QEMU 全链对照（只验证通用启动），再在租约内上机核 B01 身份、启动日志、regulator 投票与 USB 恢复；缺项版本是否影响启动仍须实测，不以本叶静态结论代替。
