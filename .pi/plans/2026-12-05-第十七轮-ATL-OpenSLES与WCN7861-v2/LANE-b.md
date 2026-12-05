# lane b — WCN7861 v2 备料（2026-12-05）

- **产出**：`patches/upstream/wcn7861-bt-v2-20261205/`（cover + 0001 binding + 0002 driver + BASELINE/README/`sashiko-reply.txt`）、`reports/wcn7861-v2-20261205.md`、`out/wcn7861-v2-20261205/{apply-check,checkpatch,msg-style,preflight,gate-b}.txt`。
- **[High] 修法**：例子 `max-speed` 8000000 → **3200000**（有证据：`hci_qca.c:1339` 有 case；`btqca.h:76` 枚举止于 3500000 ⇒ 「补 8 Mbps」无码可发；树内 3200000 ×75、8000000 ×0）。不硬断言芯片能力。
- **[Medium]**：不改驱动，解释「仅 DT 缺 `firmware-name` 时回落，common schema 的 `minItems: 1` 对所有 qca 绑定一样；`btqca.c` 无 WCN7861 默认名」。
- **5×[Low]**：删本地 `firmware-name`、删顶层 `description`、Subject 改 `dt-bindings: bluetooth: qcom,wcn7861-bt: add binding`、例子 3200000；**`duplicates` 条不采纳合并**（目录内 9 个按芯片拆的 schema + wcn7850 带 5 个 deprecated 属性）。
- **门**：G1 apply 2/2 rc=0 @ `fe6ff8d5d675c`；G3 checkpatch 0001 `total: 0 errors, 1 warnings`（WARN = 固有 `FILE_PATH_CHANGES`）、0002 `0 errors, 0 warnings`；G5 msg-style `VERDICT: GREEN`；preflight `VERDICT: OK`（`PREFLIGHT_OK …033955Z`，G4 未跑/G6 warn = 无 `SEND.sh`）。
- **gate 裁定**：S2 判据与 new-file binding 冲突 ⇒ 上报，父代理裁「0 ERROR 且 WARN ⊆ {FILE_PATH_CHANGES}」并改 gate；本 lane 未改 gate、未改设计。
- **★事实纠正（父代理 2026-12-05）**：已合入板 DTS `ca0eb21c` **无 bluetooth 节点**；`max-speed = <8000000>` 只在 ① v1 binding 例子第 99 行 ② 本机未上游化的 `build/daily/…sm8750-lenovo-elden.dts:3042`。故回复草案**不是**「改已合入件」，而是「板级 BT 节点尚未上游化，随 WCN7861 板级 DTS 系列提交时写 3200000」（`sashiko-reply.txt` MAIL 2；本系列不含 DTS 补丁）。
- **零外发**：未发任何邮件/MR，未跑 `send-approval.sh`；只 `mailctl lore all <MID>` 只读取 sashiko 原文。未碰 v1 目录、SSOT、设备。
- **回滚**：`rm -rf patches/upstream/wcn7861-bt-v2-20261205/`；批准链 `send-approval.sh --withdraw --series …`；临时树 `git worktree remove /tmp/wcn-v2 /tmp/wcn-v2-apply`。
- **待父代理**：发送前须 `send-approval.sh --request` 呈用户；发前补 `SEND.sh` 让 preflight 判 G4/G6；确认板级 DTS 系列带 3200000。
