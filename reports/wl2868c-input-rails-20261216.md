# WL2868C 输入轨（VSYS / VIN12 / VIN34 / VIN5 / VIN7）本地取证 — 2026-12-16

## 0. 结论（一句话）

**仍不可确定。** 本地所有可查来源（原厂 overlay、原厂 base FDT、5 个原厂 vendor DTBO、原厂 `camera.ko` 驱动、上游/Pengyu/日常板 DTS、仓库全部 `.dts/.dtsi`、在机只读 regulator summary）均**没有任何一条**把 WL2868C 的 VSYS/VIN12/VIN34/VIN5/VIN7 映射到某路 SPMI PMIC（apps_rsc 6 bank）或 `vph_pwr`——
原厂 DT 从根上没 describe 这些输入（下游驱动也从不 request 它们），所以不是「藏起来了」，而是**软件侧不存在这条连线**。
按验收口径：**不下猜测结论、不改草稿 DTS 的 supply 指向**；`wl2868c_vsys` 占位固定 regulator 与四条 `vin*-supply = <&wl2868c_vsys>` 保持现状。

## 1. 查过的源与实测读数

| # | 来源（可复跑路径） | 命令/位置 | 结果 |
|---|---|---|---|
| 1 | 原厂板 overlay `backup/stock-elden/elden.dts` | `12692-12753` 行 `i2c_wl2868c@2F`；全文件 `grep -c -E "vin12-supply\|vin34-supply\|vin5-supply\|vin7-supply\|vsys-supply"` | 节点只有 `pinctrl-0`/`reg`/`compatible` + 7 个 `ldo_N`（每个仅 `regulator-name`/min/max/`ldo-channel`）；supply 属性 **0 条**（节点内 `grep -c supply` = 0，全文件 = 0） |
| 2 | `reference/stock-elden.dts` | `cmp -s backup/stock-elden/elden.dts reference/stock-elden.dts` → 0（same）；supply 计数 0 | 与 #1 同一份，无新信息 |
| 3 | 原厂 live base FDT `reports/artifacts/t86-nt36536-v3-20261203/live-base-fdt-20261203.dts` | `834-900` 行 `pmic@2f`（`willsemi,wl2868c`）；节点内 `grep -c supply` = 0；全文件 supply 模式 = 0 | 有 `ldo1..5,7`（`camera_ldo*`），**无任何 supply 属性** |
| 4 | 原厂 vendor DTBO 5 个候选 `reports/artifacts/t86-nt36536-v3-20261203/vendor-dtbo/dtboa-entry{47..51}.dts` | `grep -l -E "vin12-supply\|vin34-supply\|vin5-supply\|vin7-supply\|vsys-supply" *.dts` | 命中文件 **0**；entry47/48/49/50/51 的 `i2c_wl2868c@2F` 均只有 7 个 LDO 子节点（例如 entry51 `:16574` 起），无 input supply |
| 5 | 原厂 vendor 驱动 `backup/stock-elden/vendor_dlkm/camera.ko` | `strings camera.ko \| grep -c {vin12,vin34,vin5,vin7,vsys}`；同时确认含 `will,wl2868c` 与 `wl2868c_i2c_probe` | 5 个词计数全 **0**；下游 wl2868c 驱动只注册 LDO 输出，**从不读取/约束输入轨** ⇒ 即使运行期也不会留下输入轨记录 |
| 6 | 原厂内核 Image `backup/stock-elden/kernel` | `strings kernel \| grep -c` 上述词 | 全 **0**（wl2868c 驱动在 `camera.ko`，不在 Image） |
| 7 | 上游 / 日常板 DTS | `reference/upstream-pengyuluo/sm8750-lenovo-elden.dts:766` 仅注释 `/* i2c_wl2868c@2F */`；`out/dwc3-v18-20261216/board-dts-v18.dts:2189` 起 `pmic@2f` 只有 6 个 LDO + `reset-gpios`/`pinctrl`，grep `wl2868c_vsys\|vsys-supply\|vin12-supply` = 0 | 无映射；上游已有 `wl2868c` 节点本身也只有 `vsys-supply = <&wl2868c_vsys>` 占位（`wl2868c_vsys` 注释明写「SPMI PMICs that generate it are not described yet」，属占位声明而非布线证据） |
| 8 | 全仓 `.dts/.dtsi` 扫描 | `rg --no-ignore -l "vin12-supply\|vin34-supply\|vin5-supply\|vin7-supply\|vsys-supply" --glob '*.dts' --glob '*.dtsi' out archive backup reference` | 命中的 `sm8750-lenovo-elden.dts` 副本全部是**我们自己的 v10/草稿改动**（`wl2868c_vsys` 占位）；其余命中是 linux 树里无关板卡（sun50i / tegra / sm8250 等）。原厂/日常来源 **无命中** |
| 9 | 在机只读取证（mainline 当前运行内核 `7.4.0-rc6-debug-vk189-…`） | `ssh root@192.168.7.1 'cat /sys/kernel/debug/regulator/regulator_summary'`，存档 `reports/artifacts/wl2868c-input-rails-20261216/regulator-summary-vk189-20261216.txt`（115 行） | `grep -ci wl2868c` = **0**；`camera_ldo1..5,7` 全部挂在 `regulator-dummy` 下（`use=0 open=1..3`），**无父轨**；`vph_pwr`（3.7 V fixed，`use=8 open=12`）是 43 个 `vreg_*` 的根电源，但 summary 中没有任何 consumer 把它连到 `camera_ldo*`。软件 regulator 树只给出「候选电源集合」，**无法证明物理连线** |

## 2. 为什么不能从现有材料反推（不猜轨）

- **电压约束不足以判别**：WL2868C 各 LDO 输出 = 1.128/1.288 V（LDO1/2）、2.816/2.824/2.808 V（LDO3/4/5）、1.800 V（LDO7）；输入可以接 `vph_pwr` 3.7 V，也可以接任意 ≥ 输出+dropout 的 BOB/LDO 轨（6 个 bank 里 43 条 `vreg_*` 都在候选集合内），没有一条材料排除或确认其中任何一条。
- **原厂软件链路止步于 LDO 输出**：原厂 DT 只描述 WL2868C 的输出（7 个 LDO 给 s5kjns/gc08a8/gt9764 用），下游驱动也只注册输出；输入轨纯属板级硬连线，既不在 DT 也不在驱动里。
- **在机 dump 只能证明「当前软件树没建父关系」**（因为 DT 用占位），不能区分真实接到 `vph_pwr` 还是某路 `vreg_*`。

## 3. 建议（未改任何草稿/补丁）

1. 投递稿保持现状：`wl2868c_vsys` 占位 + 四条 `vin*-supply = <&wl2868c_vsys>`，并在 commit/cover 中继续保留「board wiring is not documented」的诚实说明（当前 `patches/upstream/elden-dts-boot-draft-20261216/` 已是该形态）。
2. 要得到真实映射，需软件仓之外的一手资料：TB322FC 主板原理图/Lenovo 开源内核源码里带 supply 的板 DTS、或实板电气测量（量 WL2868C 各 VIN 引脚对地导通到的 PMIC 轨）。在得到这些证据前不改 DTS。
