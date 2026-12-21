# patches/replay-20261204-lts — **空目录（无补丁）**：T101 的 QMP combo PHY 假设已被否证

本目录成立于 2026-12-04（第十轮 lane A），用途是「`phy@88e8000` 在 7.2.15 树上不 match」这条
定因假设的补件落点。**结论 = 该假设不成立，无补件可放**，因此这里只有本 README，没有 `.patch`。

## 否证的读数（全部主机侧可复跑，细节见 `archive/20261219-reports-old/t101-lts72-qmpphy-gap-20261204.md`）

| 判据 | 命令 | 读数 |
|---|---|---|
| 符号在 | `grep -n PHY_QCOM_QMP_COMBO drivers/phy/qualcomm/{Kconfig,Makefile}` | 两树都有；`Kconfig:59` / `Makefile:11` |
| 配置在 | `grep '^CONFIG_PHY_QCOM_QMP_COMBO' .config` | 两树均 `=y` |
| 编进内核 | `cat drivers/phy/qualcomm/.built-in.a.cmd` | 含 `phy-qcom-qmp-combo.o`；`vmlinux` `strings` 命中 `qcom-qmp-combo-phy` = 1 |
| match 表在 | `grep -A3 'qcom,sm8750-qmp-usb3-dp-phy' drivers/phy/qualcomm/phy-qcom-qmp-combo.c` | 两树均 `.data = &sm8750_usb3dpphy_cfg` |
| cfg 一致 | 逐行 diff `sm8750_usb3dpphy_cfg`（44 行） | **零差异** |
| 真机确实 probe 过 | `grep 'probe of 88e8000.phy' out/t67-lts-device-20261203/dmesg-dbg.txt` | `-517` ×2 后 **`returned 0 after 229 usecs`** |

⇒ 7.2.15 侧 `drivers/phy/qualcomm/` 相对 7.3.6 的差量只有 v10（glymur/hawi/sm8475/PCIe multiphy）
件，sm8750 combo 的注册、`of_device_id`、cfg 数据三处全部等价。缺件定因**不成立**。

## 该假设最终被什么取代

T101 的定因已收口为「面板驱动 `panel-novatek-nt36536` 未登记 Kconfig/Makefile ⇒ DSI 不注册成
component ⇒ DPU master 不完整」，补件 = `patches/replay-20261229-lts/0004-*.patch`；随后 `0005-*.patch`
修 DSC 打包（四条竖带）。两者已上机验证（T101「2026-12-03 16:5x 结项」）。
