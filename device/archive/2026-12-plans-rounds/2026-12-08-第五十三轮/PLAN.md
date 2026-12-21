# 第五十三轮（2026-12-08）PLAN —— WCN7861 v5 备料（两条机械修，设计层留 H19）+ 通信 lane

> 来源 = r50 lane D 复扫的 3 条 `[Medium]`（已 `--record` 入账）：其中 **2 条是一行机械修**（`reports/../versions/bot-review-handled.tsv`
> 的 `d0e59673…` 与 `8fe020bd…` 两条），第 3 条（`76d382fd…`）是**设计层冲突**、等 **H19** 人裁。
> 按项目口径「立项/备料/门禁/文本起草不等放行」，本轮只把 **v5 备料**做出来，**不外发**。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **A** | **WCN7861 v5 备料**：在 `v4` 单补丁基础上出 v5 两枚修 —— ① 删 `examples:` 里 `qca/` 前缀（`btqca.c` 会再拼一次 `qca/` ⇒ 例子误导板级 DTS）② `then` 里补 `firmware-name: minItems: 2`（驱动 `device_property_read_string_array(…, 2)` 只取 1 条时回落 WCN7850 rampatch）；**不进 H19 的设计取舍**（fallback 对 vs 独立 compatible）⇒ 若设计层裁决变了，v5 要能一键改回。附 `gate.sh --selftest` 新增「只写 1 条 ⇒ 必红」用例、SEND.sh dry-run 期望 1 封、风格门跑一遍 | L1 worker（`custom.ustc-pool/ustc-glm`） | `patches/upstream/wcn7861-bt-v5-prep-20261208/`、`reports/wcn7861-v5-prep-r53-20261208.md` | `gate.sh --lane a` |
| **B** | **通信 lane（D10 常设）**：窗口从 `2026-12-07T12:04:38Z`；圆桌复扫 + 机器人评审复扫（`--sent-mids "$(mktemp)"`）；只读 | L1 `mail-io` | `reports/comm-lane-r53-20261208.md` | `gate.sh --lane b` |

## 判据

- **A**：① v5 补丁目录在盘且 `BASELINE.tsv`/`README.md`/`gate.sh`/`SEND.sh` 齐（形态同 v4）；② 两条机械修各有**判据**：删前缀 = `grep -c 'qca/' 例子段` 为 0 且 `dt_binding_check` 仍绿；`minItems: 2` = selftest 新增用例能把「只写 1 条」判红（阴性对照），正常例子判绿；③ `SEND.sh --dry-run` = **1 封**、收件人与 v4 一致；④ 风格门（`scripts/msg-style-check.py` 或既有门）读数照抄；⑤ 明写「未外发」与「H19 未裁前不改设计层」。
- **B**：窗口/INBOX 计数/圆桌逐条/复扫 rc 与三档/零外发声明。

## 边界

- A 只写 `patches/upstream/wcn7861-bt-v5-prep-20261208/` + `reports/`；**不动 v4 目录**（历史件只读）；不发送、不动 `versions/` 台账以外的状态；`dt_binding_check` 需 pristine 树 ⇒ 用现成树（`build/daily` 或 v4 的 `BASELINE.tsv` 指定件），拿不到就诚实 SKIP 并写缺什么。
- B 只读；网络命令 `timeout -k`；不改 `TASKS/`。

## 收尾（L0）

`gate.sh --all` rc=0 → 台账指针（`TASKS/next/T56/T7` 或 `UPSTREAM.md` §7 行内）→ `reports-index` → `docs-health` → `check-doctor` → session → commit。
