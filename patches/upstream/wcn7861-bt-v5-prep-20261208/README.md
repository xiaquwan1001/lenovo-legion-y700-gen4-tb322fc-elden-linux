# wcn7861-bt-v5-prep-20261208 —— WCN7861 走 WCN7850 fallback（v4 基础上的两枚机械修）

状态：**备料完成，未外发**（零外发；设计层冲突等 H19 人裁，本目录不落实设计层改动）。
基线 = `../wcn7861-bt-v4-20261206/`（**只读历史件，本轮未改**）。
单补丁、只改 `qcom,wcn7850-bt.yaml`，与 v4 相同的收件人与门禁形态。

## 相对 v4 的变化（依据 `versions/bot-review-handled.tsv` 两条已判「red（机械修成立）」的 Medium）

| # | bot 行 | v4 | v5（机械修） |
|---|---|---|---|
| ① | `d0e59673f329f074` | 例子 `firmware-name = "qca/nvm.bin", "qca/rampatch.bin"` | 删 `qca/` 前缀：`btqca.c:825`/`:913` 会无条件 `snprintf("qca/%s", …)`，写 `qca/` 前缀实际加载 `qca/qca/...`；同树其它 binding 例子都是裸名 |
| ② | `8fe020bdfd21e16d` | `then: required: - firmware-name`（单条目能过 `qcom,bluetooth-common.yaml` 的 `minItems: 1`） | `then` 里补 `firmware-name: minItems: 2`：驱动 `device_property_read_string_array(…, firmware-name, 2)` 只取到 1 条时会回落 WCN7850 rampatch |

提交说明同步改写（裸文件名 + minItems 理由）；Subject 升 `[PATCH v5]`。**没有其它改动**。

## 第三条 Medium（`76d382fd…`）＝设计层冲突，**本轮不动**

fallback compatible 对 vs 独立 compatible（`qcom,wcn7861-bt` 单独成 enum + 驱动加 of_device_id）
是设计取舍，等 H19 人裁。**若裁成「独立 compatible」**，v5 的一键改回差异点（最小 diff，不在本目录落实）：

1. `compatible:` 从 `oneOf: [ {items: [qcom,wcn7861-bt] + const qcom,wcn7850-bt}, enum [qcom,wcn7850-bt] ]`
   改回 `enum: [ qcom,wcn7850-bt, qcom,wcn7861-bt ]`；标题、`if/then` 的 `contains: const: qcom,wcn7861-bt` 不变；
   `minItems: 2` 与 required 不变（①②两条机械修与该裁决正交，仍然成立）。
2. 新增第二个补丁：`drivers/bluetooth/hci_qca.c` 的 `of_device_id` 表加 `{ .compatible = "qcom,wcn7861-bt" }`
   （即 v3 的 0002 复活）。
3. 本目录单补丁形态（EXPECT=1、收件人表）需扩成 2 枚系列 + cover（参照 v3 目录）。

## 门禁

- `./gate.sh <pristine 树>`：apply → `dt_binding_check`（按**诊断文本**判，#470/#471）→ reverse。
- 自检（判别力）：
  - `./gate.sh <树> --selftest`：例子删掉 `firmware-name` 整行 ⇒ 必红（required）；
  - `./gate.sh <树> --selftest-minitems`：例子只写 1 条 ⇒ 必红（minItems，本轮新 NEG，对应机械修 ②）。
- `./SEND.sh --dry-run` 期望 **1 封**，收件人同 v4。
- 风格门：`python3 scripts/msg-style-check.py 0001-*.patch`（读数见 GATES.md）。

## 未决 / 留给下发前

1. **H19 人裁**（设计层）：裁前本补丁不发；裁成独立 compatible 则按上表「一键改回」重排成 2 枚系列。
2. 门 1 `send-approval`（用户二次核对）+ preflight 当日重跑（G8 频率键按 UTC 日判）——均沿用 v4 流程，
   但 receipt 按本目录系列名重出。
3. BASELINE.tsv 的 tree_ref 留空 ⇒ preflight 需显式 `--base t86-7.4-rc5`（本地无 bluetooth-next 克隆）。
