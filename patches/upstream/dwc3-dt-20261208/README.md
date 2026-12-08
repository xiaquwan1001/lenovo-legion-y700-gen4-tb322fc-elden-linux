# dwc3 差集上游化备料（第六十一轮 lane G，2026-12-08）—— **本轮不出件**

- **任务**：r60 归因表里 dwc3 的 5 条纯上游 DT schema 差集（`out/t82-r60/diagnostics.tsv` 行 16–20）的上游化备料。
- **落点（若将来出件）**：`Documentation/devicetree/bindings/usb/snps,dwc3-common.yaml` —— 只加一个 `usb-psy-name`
  声明（`$ref: /schemas/types.yaml#/definitions/string`）。`qcom,snps-dwc3.yaml` 与 `graph.yaml` 都不该由我们改（理由见报告 §3/§4）。
- **为何是上游问题**：`drivers/usb/dwc3/core.c:2339`（`v7.3.6-base` 就有）用
  `device_property_read_string(dwc->dev, "usb-psy-name", …)` 读这个属性，而 `v7.3.6-base` 的 `Documentation/devicetree/bindings/`
  里 0 处声明 ⇒ run C 报 `usb-psy-name … is not of type 'object','integer','array','boolean','null'`，`from schema dt-core.yaml`（通用回退 = 无人声明）。
- **与本地 DT 的关系（这就是本轮不出件的原因）**：同一条属性只有在本地 DT 采用**在飞 v17 的形状**
  （`mux-controls` + `port@0/endpoint@0,@1`，删掉私有 `port-select-gpios` 与端点上的 `mux-state`/`usb-role-switch`）之后才自洽。
  实测（同一真实 dtb 节点、纯上游 v7.3.6-base schema，`/tmp/r61-probe/repro.py`）：
  | 格子 | 改了什么 | 顶层 `unevaluated` 簇 |
  |---|---|---|
  | T0 | 什么都不改 | **19** |
  | E1 | 只在上游声明 `usb-psy-name` | **19**（没动） |
  | E3 | 声明两个私有属性 + 本地删 `port-select-gpios` | **18**（`usb-psy-name` 仍在簇里） |
  | F2 | 只把本地 DT 改成 v17 形状 | **1**（只剩 `usb-psy-name`） |
  | F3 | = F2 + 上游声明 `usb-psy-name` | **0** |
  ⇒ 前置条件在 DT 侧，不在 binding 侧；本轮硬线不许改 `arch/arm64/boot/dts/**`，故**只备料、不发补丁**。
- **未出第二枚补丁**：19 属性簇里 17 个成员上游早有声明，被拒是 `qcom,snps-dwc3.yaml:652` 的
  `unevaluatedProperties: false` 与 `allOf: $ref: snps,dwc3-common.yaml#` 组合的机制连带；三种候选改法全部试错
  （报告 §4 表：a 重声明 66 条无效/必拒、b `$ref` 挪进 `properties` 触发 `False schema does not allow`、
  c 封闭端点反而多出 `'phandle' was unexpected`）。唯一能塌簇的是放宽公共 `graph.yaml` 端点，那不该由我们提。
- **不与在飞系列撞车**：`patches/upstream/dwc3-v17-20261130/`（2026-11-30 已投，cover MID
  `<20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn>`，lore 三列表 12/12 命中）的 1/3 就是同一文件；
  评审未回时再发「补属性」是噪音。
- **回滚**：目录内无 `.patch`，无需回滚；探针全部在 `/tmp`（`/tmp/r61-probe/`、`/tmp/dwc3-r61b`），
  `git worktree remove /tmp/dwc3-r61b` 即可清掉工作树；`build/replay-20261129/pristine-7.3.6` 未被改。
- **未投递**：无 `git send-email`、无 cover、无回信、未 push、未 `git commit` 主仓、未连设备。
- **四道门状态**：`msg-style-check` / `checkpatch --strict` / `git am` / `dt_binding_check` = **not-run**
  （无补丁输入，不是 FAIL）。判据与复现命令 = `../../../reports/t82-dwc3-upstream-r61-20261208.md` §6。
