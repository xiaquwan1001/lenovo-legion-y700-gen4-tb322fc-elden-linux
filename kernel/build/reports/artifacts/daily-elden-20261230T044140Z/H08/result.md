# H08 8/8

父会话补验 07:31 UTC：[三板重编](board-recheck.txt)、[逐路径判据](parent-paths.tsv)。首版 491648c4dca40a4478282b9853e129c80ea9b8f3 把 GPR 3/7 放在共用 dtsi，实编 mtp/qrd 也变成 3/7；不签该版。改为 elden 板级删旧服务再定义 3/7，另两板恢复 1/2。重新执行同入口 dtbs、CHECK_DTBS=1 定向检查均 rc=0，唯一 videocc 诊断不变；elden DTB 与首版 cmp=0，152/152，改 NTC SID 的副本仅 N9 失败。首版补丁和原始报告存本批 device/out 下 H08/parent/{initial.patch,initial/}；build.log 中首次重放号非最终号。以 [最终集成表](integration.tsv) 为准。

RUN `elden-20261230T044140Z` · 项目 HEAD `6e2c1cc1557ea14f1fcebf202532fc2f27b30ef5` · BASE `38d060ca77529cafec597c5858bb937b4a774b27`（父 `8e6c3adc3a61`，含 v3）· 本卡树 `kernel/cache/trees/active/daily-elden-20261230T044140Z-H08`（保留供父会话）· 无新提交/签收/暂存。主机适配卡：未打包、未上机、未部署，故候选 boot SHA / boot_id / UTS 发行身份均无（仅对象树 `.config` 的 kernel.release 沿用种子，不作候选身份）。唯一允许设备步骤为准备/审查，本卡未接触设备。

**结果：** H01–H07 的 23 枚补丁按卡序打入独立树全部 rc=0、0 冲突；H08 导出第 24 枚板级/SoC 增量。24 枚有序重放 tree `c8b0d3566ed471f67f32e4b0909d8889d2b6c4e7` 与本卡工作树 write-tree 逐字节一致。配置合并 0 同键冲突、H01–H07 请求值全部生效，BTI 与 Rust Binder 保留。同树 `dtbs` rc=0，0 新增 dtc 诊断（与旧生产 DTB 同为 18 条既有类别）；`CHECK_DTBS=1` 仅 1 条 BASE 既有 videocc clocks 诊断（BASE DTB 同报，非本卡引入），旧生产 DTB 的 4 类 schema 违例（WL2868C/BT/haptics/msi-iova）全部消失；152/152 属性级回读通过。

## 通过项（主机）

| 项 | 输入 → 命令和退出码 | 实测 / 阈值 | 证据（相对本目录） |
|---|---|---|---|
| 1 唯一板级写者与聚合 | H00 source/owners/additional + H01–H07 series；`tree-lease.sh take` 0；23×`git apply --check`+`apply` 0；H08 diff 仅 2 个 dts/dtsi 文件 | 24 枚补丁 24/24 哈希匹配，0 冲突，0 越权路径（其余 116 路径均为 H01–H07 自有） | [lease.log](lease.log)、[apply-H01-H07.log](apply-H01-H07.log)、[series.tsv](series.tsv)、[integration.tsv](integration.tsv) |
| 2 0001/0014/0017-18/0019 语义 | 以 0001 的 3178 行板级 DTS 为底（其中无旧 SoC GPU 块），补 0019 板级 hunk；elden 板单独覆写 GPR 3/7，dtsi 仅移植 gcc CX+MX、cci/camss、tnoc periphid；跳过旧 gpu/gmu/gpucc/gxclkctl | `lenovo,elden`；GPU `qcom,adreno-44050001` + `gmu@3d6c000` okay；`qcom/sm8750/gen80000_zap.mbn`；GPR 仅 `service@3`(q6apm,3)/`service@7`(q6prm,7)；`qcom,msi-iova` 去除；0019 五路 vsys + haptic/BT fallback + iris 板级固件 | [decisions.tsv](decisions.tsv)、[dt-readback.tsv](dt-readback.tsv) R1-R2/G1-G7/P1-P6/W10/B1/L1/L3/I2 |
| 3 配置归一 | BASE `config-pstore-blk-20261214` + 7 份 fragment；仅补 3 键；`build-kernel.sh olddefconfig` 0；`check-abi-config.sh` 0 | 5062 键 0 同键冲突；H01–H07 请求值 0 不符；`ARM64_BTI_KERNEL=y`、`BOOT_CONFIG=y`、`QCOM_SPMI_ADC_TM5_GEN3=y`、`RUST=y`、`ANDROID_BINDER_IPC_RUST=y`；ABI 27/27 | [config-merge.tsv](config-merge.tsv)、[merged.config](merged.config)、[config.fragment](config.fragment)、[build.log](build.log) |
| 4 同树 dtbs + 回读 | `build-kernel.sh dtbs` 0（DTC 含 `sm8750-lenovo-elden.dtb`，新 DTB 157121 B SHA `f7dfc9c12dd7…`）；`python3 -B dt-readback-check.py <dtb>` 0；`dtc -I dtb -O dts` 0 | 152/152 检查 PASS：双 DSI 主从/PHY/背光、触屏、两功放两马达、q6apm 3/7、WCN7861 PMU/PCIe/WiFi/BT、双 USB/PTN3222/pmic-glink、camss/cci/三传感器、WL2868C 五路、Iris 固件、ADSP 12 MiB no-map 无 reusable、ramoops 4 MiB disabled 1/2/1、PON 与 GPR 3/7 语义、NTC 0x145 双引用同 phandle+阈值 | [dt-readback.tsv](dt-readback.tsv)、[dt-readback-check.py](dt-readback-check.py)、[build.log](build.log) |
| 5 schema 与新增诊断 | `CHECK_DTBS=1 build-kernel.sh qcom/sm8750-lenovo-elden.dtb` 0；`dt-doc-validate` 21 份改动绑定 21/21 rc=0；dtc 警告与旧生产 DTB 逐条 diff 空 | 无重复节点；新 dtc 诊断 0；仅 1 条 BASE 既有 videocc clocks（BASE dtb 同报）；NTC/绑定 schema 通过 | [dtbs-check.log](dtbs-check.log)、[doc-validate.log](doc-validate.log)、[build.log](build.log) |
| 6 NTC-required 强制项 | 同树实编回读 `pmk8550_vadc/channel@145`、`/thermal-zones/flash-ntc-thermal`、`pm8550_flash` | channel@145 reg `0x145`、label `pm8550_flash_led_ntc`、ratiometric、hw-settle 200、pre-scaling 1 1、`qcom,adc-tm`；zone `thermal-sensors=<&pmk8550_vadc 0x145>` polling 0/0 passive 125000/1000；flash `io-channels=<&pmk8550_vadc 0x145>` `io-channel-names="flash-ntc"`；三处 phandle 实测同值；非 PMIC OTST | [dt-readback.tsv](dt-readback.tsv) N1-N12 |
| 7 旧 DT 属性级对照 | 旧生产 DT `device/out/vk214-pstore-v3/prod-elden.dtb`（153467 B SHA `0a4452ac…`，= boot 镜像内嵌 DTB）与 H08 DTB 全属性 diff | 边界外差异全部有结论：删 `local-bd-address`（不拷个人地址）、删 `qcom,msi-iova`（H04）、GPU 5001、BT/haptic 有序 fallback、新增 NTC/WL2868C/Iris/camss+cci、CPU OPP/watchdog 等 BASE 上游新增；其余差异为 phandle 重编号 | [dt-vs-prod.tsv](dt-vs-prod.tsv) |
| 8 可重放交付 | 私有 index：`read-tree BASE` + 24×`git apply --cached` + `write-tree`；工作树 `add -A` + `write-tree` | 有序重放 tree = 工作树 tree = `c8b0d3566ed471f67f32e4b0909d8889d2b6c4e7`；BASE 在 integration.tsv 仅引用一次（注释行） | [integration.tsv](integration.tsv)、[series.tsv](series.tsv)、[build.log](build.log) |

## 变更文件

- 本卡内核树（保留）：`arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts`（含仅 elden 生效的 GPR 3/7，删除继承的 1/2）、`arch/arm64/boot/dts/qcom/sm8750.dtsi`（+gcc MX、cci/camss、tnoc periphid；保留上游 GPR 1/2）。H01–H07 的 116 个驱动/绑定路径原样在树内，不属 H08 导出。
- 正式补丁：`kernel/dts/patches/daily-elden-20261230T044140Z/H08/0001-elden-board-dts-integration.patch` SHA-256 `f3bfecb2a30e212716192463ce798e0d7d7025e2bebcd5b56291328cb4df101a`（无 v3、无 Signed-off-by）。
- 证据目录本目录：`decisions.tsv`、`dt-needs.tsv`、`config.fragment`、`series.tsv`、`build.log`、`merged.config`、`integration.tsv`、`dt-readback.tsv`、`dt-readback-check.py`、`dt-vs-prod.tsv`、`config-merge.tsv`、`doc-validate.log`、`dtbs-build.log`、`dtbs-check.log`、`apply-H01-H07.log`、`lease.log`。本机临时件在 `device/out/daily-$RUN/H08/`。
- 未改 `accepted.tsv`、共享台账、其他卡工作树；未暂存/提交/外发/签署；无设备操作，无设备恢复读回项。

## 未解 / 未证实 / 未上机 / 未部署

- **未解/待测**：全部硬件行为（渲染、亮屏、触控、双扬声器/马达、Wi-Fi/BT、双 USB/DP、相机出帧、WL2868C 上电、Iris 硬解、电池/温控、ADC 实数、BT 地址来源策略）均需 B01/B02 打包与 D 卡真机；本卡只证 DTB 属性、编译物与回读。
- **保留的已知差异**：`local-bd-address` 有意未带入（H04 要求地址来源另核，D04 需确认 BT 地址策略）；`qcom,msi-iova` 按 H04 删除；旧生产 DT 的 `nonposted-mmio` 在 BASE sm8750.dtsi 属上游迁移，不改。
- **BASE 既有诊断（非本卡引入、未解）**：`sm8750-videocc` clocks 3 项与 qcom,sm8450-videocc.yaml 冲突（BASE DTB 同报）；`qcom,eud.yaml` schema 解析忽略（H03 已报同件）；需另卡/BASE 处理。
- **未做**：Image/模块整构建（B01）、打包与身份（B01/B02）、QEMU、真机。SKIP 无。模拟输入无。物理观察无。

## 复核命令（仓根，树保留期）

```bash
export RUN=elden-20261230T044140Z TASK=H08
E="$PWD/kernel/build/reports/artifacts/daily-$RUN/$TASK"
T="$PWD/kernel/cache/trees/active/daily-$RUN-$TASK"
python3 -B "$E/dt-readback-check.py" "$T/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb" | tail -1  # PASS=152 FAIL=0
sed -n '1,2p;$p' "$E/integration.tsv"   # 表头+BASE 行与 FINAL_TREE 行
awk -F'\t' 'NR>1 && $1 ~ /^[0-9]+$/ {print $4"  "$3}' "$E/integration.tsv" | sha256sum -c -
git -C "$T" diff --check
python3 -B kernel/build/scripts/daily-acceptance.py ready --run "$RUN" >/dev/null; true
```
