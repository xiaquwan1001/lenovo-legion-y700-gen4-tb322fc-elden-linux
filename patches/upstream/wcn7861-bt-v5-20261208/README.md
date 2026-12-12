# wcn7861-bt-v5-20261208 —— WCN7861 走 WCN7850 fallback（v4 + 两条机械修）

状态：**备料完成，零外发**（`git send-email` 未跑；`scripts/send-gate.sh request` 本目录也未调用）。
基线 = `../wcn7861-bt-v4-20261206/`（2026-12-07T05:22:22Z 已投，patchwork `15060414`）。
单补丁、只改 `qcom,wcn7850-bt.yaml`，收件人与门禁形态同 v4。

**本目录 = v5 的唯一待发件。** `../wcn7861-bt-v5-prep-20261208/` 是 r53/r56 的草稿态（同两条修、
无回信稿），已被本目录取代：批准/发送一律以本目录为准，勿据那份取指纹。

## 相对 v4 的两条机械修（依据 `versions/bot-review-handled.tsv`）

| # | bot 行 | v4 | v5 |
|---|---|---|---|
| ① | `d0e59673f329f074` | 例子 `firmware-name = "qca/nvm.bin", "qca/rampatch.bin"` | `firmware-name = "nvm.bin", "rampatch.bin"`（`btqca.c:825/913` 无条件 `snprintf("qca/%s", …)`，写前缀会去找 `qca/qca/...`；同树其它 binding 例子全是裸名） |
| ② | `8fe020bdfd21e16d` | `then: required: - firmware-name`（单条目仍过 `qcom,bluetooth-common.yaml` 的 `minItems: 1`） | `then.properties.firmware-name.minItems: 2` + 原 `required`（`hci_qca.c:2779` 取到 1 条时 `firmware_name[1]=NULL` ⇒ `btqca.c:823-841` 回落 WCN7850 rampatch） |

commit message 同步改写（裸文件名 + 两条目理由；不点 `drivers/` 路径，避免 R4 warn）。Subject 升
`[PATCH v5]`。**没有其它改动**：驱动 0 行、dts 0 行。

## 第三条（`76d382fdaabc328c`，fake fallback）= 设计取舍，**本轮不改代码**

答在 `reply-luiz.txt`（回 Luiz 那封）：引 Krzysztof 2026-12-05 原话（`<cdf8bf24-…@kernel.org>`
「why it cannot use same fallback since driver code is THE SAME?」）+ 说明「软上就是 WCN7850：同 vregs、
同 UART/patch 路径，只有镜像名不同，而镜像名来自 `firmware-name`」。

**若 H19 裁成「独立 compatible」**（不在本目录落实），改回点：

1. `compatible:` 的 `oneOf`（7861 pair + 裸 7850 enum）改回 `enum: [qcom,wcn7850-bt, qcom,wcn7861-bt]`；
   `if/then` 的 `contains: const: qcom,wcn7861-bt`、`minItems: 2`、`required` 全部保留（①②与之正交）。
2. 复活 v3 的 0002：`hci_qca.c` 的 `of_device_id` 表加 `{ .compatible = "qcom,wcn7861-bt" }`。
3. 单补丁形态（`EXPECT=1`）扩成 2 枚 + cover，收件人表不变。

## 门禁

- `./gate.sh <pristine 树>`：apply → `dt_binding_check`（按**诊断文本**判，#470/#471）→ reverse。
- 判别力自检：`--selftest`（例子整行去掉 ⇒ required 红）、`--selftest-minitems`（例子只写 1 条 ⇒ minItems 红）。
- `bash scripts/send-gate.sh send --series patches/upstream/wcn7861-bt-v5-20261208 --dry-run`（无参 `./SEND.sh` 同义）期望 **1 封 / 13 RCPT**。
- 读数与原始输出见本目录 `GATES.md` 与 `reports/wcn7861-bt-v5-prep-20261208.md` §2。

## 已定（2026-12-09）

- **H19 = A（现案）**：用户 2026-12-09 会话内裁定保持 fallback pair；下面「若 H19 裁成独立 compatible」的改回点**保留但本轮不执行**。
  依据 = 上游 `hci_qca.c` 无 WCN7861 专属代码（下游那些来自本仓补丁），sashiko 的「software cannot use such to match」不成立。
- **AI 披露已加**：补丁 `---` 撕线之下 4 行（`*** AI-assistance disclosure ***`），commit message 一字未动；
  补丁 sha256 `cd8f43f1…890d` → **`389cb8f9…1080`**（`BASELINE.tsv:7` 已同步）。复跑：`msg-style` GREEN、`mailinfo` rc=0、`dt_binding_check` GATE PASS。
- 发送日 = **2026-12-15**（B17）；当日必须重跑 preflight（receipt <24 h）。

## 未决 / 留给下发前

1. **发送日未定**（人拍）：12-09..12-17 每天都有已排件撞键，详见报告 §5（建议 12-15 让位或 12-18）。
2. 发前门链（唯一入口 `scripts/send-gate.sh --series patches/upstream/wcn7861-bt-v5-20261208`）：`check`
   （含 G8 频门，按 UTC 日判，跨日必红）→ `request` → 用户二次核对 `approve` → `send --dry-run` → `send`。
   旧入口 `send-approval` / `send-preflight` 已由 `send-gate.sh` 取代。
3. `BASELINE.tsv` 的 tree_ref 留空 ⇒ preflight 需显式 `--base t86-7.4-rc5`（本地无 bluetooth-next 克隆）。
4. 回信 `reply-luiz.txt` **与补丁分开按线程回**（`In-Reply-To` = Luiz 那封的 MID），不并入本 dry-run。
