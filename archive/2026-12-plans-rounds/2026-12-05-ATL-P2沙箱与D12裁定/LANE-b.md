# LANE-b（机器人评审常设全扫，只读）

- **取证**：2026-12-05 10:40–10:58 CST（02:40–02:58Z）；报告 `reports/bot-review-sweep-20261205-b.md`（≈9.6 KB）。
- **self-test**：`python3 scripts/bot-review-check.py --self-test` ⇒ `[selftest] 64/64 PASS` rc=0（与上轮逐字同，工具未改）。
- **全扫**：`--series-dir patches/upstream` ⇒ **rc=1**；**66 目标 / 未核 38 / 结论 68 / 未处理 7（High 1 / Medium 1 / Low 5）**。
- **对照上轮（65/38/61/0，rc=2）**：+1 目标 = 新系列 `wcn7861-bt-20261205` 已投（`SENT.md` + 3 枚 MID）；+7 结论 = 该系列 sashiko 2 封回帖；未核仍 38（清单逐字相同，`cmp` IDENTICAL）；rc 2→1 = 出现未处理 `[High]`。**非网络失败、非 key 漂移**（`--key-migration-audit`：114 key / 新口径 61 / 仅旧口径 0 / 无法映射 0）。
- **`[High]` 4089ef80c414b1e5 = 真缺陷（源码级）**：`hci_qca.c:2450` 读 `max-speed`→`oper_speed`；`hci_qca.c:1312-1346` 映射表无 8 Mbps，`default → QCA_BAUDRATE_115200`；`hci_qca.c:1542-1548` 控制器切 115200 后 `host_set_baudrate(8000000)`，而 `hci_qca.c:1403` 该函数返回 void（rc 丢弃）⇒ 静默不一致。**本机板 DTS 也写 8000000**（`build/daily/.../sm8750-lenovo-elden.dts:3042`），非仅例子。
- **与 lane a 对齐**：同判「真」，并加强 ① 板级 DTS 命中、② 真机仍绿（`t83…:244` `QCA setup on UART is completed`）的解释 = 静默降速非硬失败（inference，缺一条 dyndbg 读数）。
- **抽样定性（1 Medium + 5 Low 全判）**：M1 WCN7850 固件回落 = 真（`btqca.c:828/922`）；L1「重复」= 重复为真但**「并入 wcn7850」建议判误报**（上游已按芯片拆 9 个 schema，lore `lkml.org/lkml/2025/12/17/1102`）；L2 firmware-name 逐字重复 = 真；L3 Subject 大小写/措辞 = 真（纯风格）；L4 description 写 schema 理由 = 真（纯文档）；L5 例子 max-speed = 真，与 H1 同根（改一处解两条）。
- **与 lane a 的分歧 1 处**：lane a 倾向「并入 wcn7850 binding」；本 lane 判该方向与上游近期拆分相反，建议「独立 schema + 去重」——交父代理定。
- **台账零写入**（`versions/bot-review-handled.tsv` 未改，116 行 / 末行 2026-12-04）；零外发；未碰 SSOT 与 gate。
- **gate**：`bash .pi/plans/2026-12-05-ATL-P2沙箱与D12裁定/gate.sh --lane b` ⇒ **rc=0**。
