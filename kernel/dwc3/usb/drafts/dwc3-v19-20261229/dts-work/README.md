# dwc3 v19 board DTS 新形状片段（sm8750-lenovo-elden）

- 文件：`board-dts-v19-snippet.dts`（片段，非独立可编 .dts）；
  验证记录：`dtbs-check.log`。
- 目标 binding：`../0001-work/usb-hs-mux.yaml`（v19 0001），形状契约见
  `../SCHEMA-CONTRACT.md`。
- 基线：`kernel/dts/patches/replay-20261210/0001-arch-arm64-board-dts-and-configs.patch`
  里的 `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts`（现役 v4 形状，
  `port-select-gpios` + 端点 `mux-state`/`usb-role-switch`）。
- 硬件映射（`kernel/usb/reports/dwc3-v18-hwtest-plan-20261216.md` §1.5）：
  select = `<&tlmm 29 GPIO_ACTIVE_HIGH>`；state 0 = 长边 `connector@0`
  （旧 `usb_con_main`），state 1 = 短边 `connector@1`（旧 `usb_con_second`）；
  两口均为 `usb-c-connector`。

## 1. 片段对应板 DTS 的位置 / 替换清单

| 旧板 DTS 位置（replay-20261210） | v19 片段做法 |
|---|---|
| 无独立 `usb-hs-mux` 消费节点 | 顶层 `/` 新增 `usb_hs_mux_ctrl: mux-controller`（`gpio-mux`）与 `usb_hs_conn_mux: usb-hs-mux`（`mux-controls` + `usb-role-switch` + `ports/port@0`、`port@1`、`port@2`） |
| `&usb`：`port-select-gpios = <&tlmm 29 GPIO_ACTIVE_HIGH>;` | 删除（v19 无此私有属性；gpio 引用移到 `usb_hs_mux_ctrl` 的 `mux-gpios`） |
| `&usb`：`ports/port@0/endpoint`（label `usb_dwc3_hs`，带 `usb-role-switch` + `mux-state = <0>`，remote 指 `pmic_glink_hs_in`） | 保留 label `usb_dwc3_hs`，删 `usb-role-switch`/`mux-state`，`remote-endpoint = <&usb_hs_mux_ctrl_hs>`（mux 上游 `port@2`） |
| `&usb`：`ports/port@2`（label `usb_dwc3_hs2`，`mux-state = <1>`） | 整个 `port@2` 删除；`usb_dwc3_hs2` label 消失 |
| `&usb`：`ports/port@1`（SS，`usb_dwc3_ss`，来自 `sm8750.dtsi`） | 不动（保持 `sm8750.dtsi` 里的定义，片段不重列） |
| `&pmic_glink/connector@0/ports/port@0/endpoint`（`pmic_glink_hs_in`，remote 指 `usb_dwc3_hs`） | `remote-endpoint = <&usb_hs_mux_conn0>`（mux `port@0`，state 0） |
| `&pmic_glink/connector@1/ports/port@0/endpoint`（`pmic_glink_hs_c2_in`，remote 指 `usb_dwc3_hs2`） | `remote-endpoint = <&usb_hs_mux_conn1>`（mux `port@1`，state 1） |
| `&tlmm/eusb_mux` pinctrl（`pins = "gpio29"`） | 保留，改由 `usb_hs_mux_ctrl` 节点 `pinctrl-0` 引用（`&usb` 上保留亦幂等） |
| `i2c@a94000` 的 `typec-mux@42/43`（fsa4480）与 `redriver@4f` | 不动（orientation/mode switch，不是 HS 口选择） |
| `&usb_dp_qmpphy`、SS graph（`usb_dp_qmpphy_out` ↔ `pmic_glink_ss_in`）、SBU 端点 | 不动 |

替换后 `usb_dwc3_hs` / `pmic_glink_hs_in` / `pmic_glink_hs_c2_in` 为链路端点，
`usb_hs_mux_ctrl_hs` / `usb_hs_mux_conn0` / `usb_hs_mux_conn1` 为 mux 侧新 label。

## 2. 未决点

1. **connector 节点在现有板 DTS 的具体位置**：现役板 DTS 的两口在
   `&pmic_glink` 下（`connector@0` / `connector@1`，自带 `reg = <0>/<1>`、
   `power-role/data-role = "dual"`）；片段按此假设只改两口 `port@0/endpoint`
   的 `remote-endpoint`。若后续把 connector 提到根节点（旧 v10 样张的
   `usb_con_main`/`usb_con_second`），label 与 `port` 结构需同步调整。
2. **`usb-hs-mux` 节点摆放层级**：片段放根 `/`（与 `pmic_glink` 同级），
   无 `reg`；若上游要求挂到某个 bus 下，需确认该总线
   `#address-cells/#size-cells` 允许无 reg 子节点。
3. **gpio-mux 节点 label 重命名**：旧板 DTS 的 `usb_hs_mux` 是 gpio-mux；
   片段把 gpio-mux 改名 `usb_hs_mux_ctrl`、把 `usb_hs_conn_mux` 留给
   `usb-hs-mux` 节点，避免与 binding 节点名混淆；其它草稿/脚本若引用
   `&usb_hs_mux` 需同步。
4. **gpio-mux probe 把 GPIO29 拉低（GPIOD_OUT_LOW）而不保留固件电平**
   （见 hwtest plan §2.3 第 6 条），与本片段形状无关，仍为已知缺口。
5. **`idle-state` 故意不写**（`MUX_IDLE_AS_IS`），防 deselect→select
   之间打错电平；若上游 review 要求显式 idle-state 需再评估。
6. **需同步的其它草稿指针**：
   - `../SCHEMA-CONTRACT.md`（节点/端口形状已一致，无 label 名约定）；
   - v19 0002/0003 驱动草稿（`usb-hs-mux.c`、`roles/class.c`）需按同一 label
     无关的 port/reg 读取实现，不依赖 DTS label 名；
   - 旧 v18 板 DTS 样张/测试计划里 `usb_hs_conn_mux` 节点（v18 形状含
     `usb-controller` 与 `mux-state`）在本片段中不再兼容，相关文档需注明
     v19 替换关系（`dwc3-v18-hwtest-plan-20261216.md` 的旧形状章节）。

## 3. 验证口径与限制

- 校验树：`/tmp/dwc3-v19-dtscheck`（`/tmp/dwc3-v19-usb-testing` 的 git worktree，
  HEAD `190437dbf`），临时放入 `usb-hs-mux.yaml`、replay 板 DTS 及其
  `sm8750.dtsi` 本地补丁（因 usb-testing 基线已含部分同名节点，scratch 里删除了
  重复的 `gpu@3d00000`/`gxclkctl`/`gpucc`/`adreno_smmu`/`qfpm`/`gmu@3d37000` 副本与
  重复 `gcc power-domains`；这些改动只在 /tmp scratch，未改仓库）。
- `dt_binding_check DT_SCHEMA_FILES=usb/usb-hs-mux.yaml`：rc=0，0 诊断。
- 板 DTB：DTC 编译通过；`CHECK_DTBS=1 DT_SCHEMA_FILES=usb/usb-hs-mux.yaml`
  0 诊断；全量 `CHECK_DTBS=1` 中 `usb-hs-mux|usb_hs_mux|port@|usb-role-switch`
  命中 **0 条**（其余告警均为板 DTS 既有未上游属性，如 `usb-psy-name`）。
- 反向验证：临时删 `usb-hs-mux` 的 `usb-role-switch` 后 dtbs_check 报
  `'usb-role-switch' is a required property` ⇒ schema 确实在检查该节点。
- 未做实体板 DTS 改写/未改仓库其它文件/未 commit/未发信。
