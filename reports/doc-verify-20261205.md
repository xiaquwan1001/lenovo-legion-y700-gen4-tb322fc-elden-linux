# 文档核实报告 — 2026-12-05 第十八轮 lane b（只读）

> **只读声明**：本报告为唯一新件；未改动任何既有文档、未跑生成器、未 commit。全部结论带 `file:line` + 可复现命令（命令均套 `timeout -k`）。

## 1. docs-health 唯一 FAIL：`AGENTS.md` 11 KB > 10 KB — 下沉方案

现值（命令：`timeout -k 10 30 ~/.pi/agent/bin/docs-health --brief`）：
`FAIL size y700-elden/AGENTS.md: 11 KB > 10 KB`（1 FAIL / 0 WARN / 177 文档）；实测 `wc -c AGENTS.md` = **10892 B**（75 行）。

| 待移行号区间 | 内容 | 字节（现算） | 去处 |
|---|---|---|---|
| `AGENTS.md:33-47` | 外发三前提细则 / send-approval 流程全文 / 风格硬线全文 / 常设授权六类细则 | **2238 B**（`python3 -c` 按行求和） | `.pi/AGENT-OPS.md`（项目专属外发闸，正文归此；`AGENTS.md:32` 保留一行指针「外发闸全文 = `.pi/AGENT-OPS.md`」） |
| `AGENTS.md:48` | **（沿革）2026-11-27「默认一律允许」**——已被 12-01 口径显式覆盖（行内自述「历史口径…已被本条取代」） | **430 B** | 删除或沉 `.pi/AGENT-OPS.md` 沿革节（常驻层不留已废口径） |

改后预估：10892 − 2238 − 430 + 指针行 ~60 B ≈ **8284 B ≤ 10240 B**，余量 ~1.9 KB；硬规则（发送前二次核对、device-lock 闸、AI 披露三前提）以指针形式保留，不丢。备选：区间 33-47 属跨仓外发纪律，也可上提 `~/.pi/agent/rules/publish-ci.md`——但其中 `send-approval.sh`/`device-lock.sh` 是本项目脚本，**首选 `.pi/AGENT-OPS.md`**。

## 2. 最近 3 轮会话 vs 文档（`timeout -k 10 60 bash scripts/recent-sessions.sh 3`）

- **偏差①（文档写了 / 会话推翻）：WCN7861 v2「未发」已过时。** `TASKS/NEXT.md:23` 与台账 D14 行写「**未发**（台账 D14）」；但会话 `.pi/sessions/2026-12-05T02-26-23-186Z_*.jsonl` 明确「v2 已投…250×3」，物证 `patches/upstream/wcn7861-bt-v2-20261205/SENT.md:13`（`Result: 250 × 3`，MID `<20261205050048.2994538-1…>`，05:00:48Z）。同时 `INDEX.md:92`（§0 最新核对日期 2026-12-05 12:3x CST）仍写「WCN7861 v2 备料（…未发）」。**以会话 + SENT.md 为准**（INDEX §0 写于 04:3xZ 发信之前；按 `INDEX.md` §2 时间序裁决，会话有实测证据者胜）。
- **偏差②（会话做了 / 文档核对点滞后）：** 会话 2026-12-04T22-00 收口 T51 结项 / C3 全部 done / D13 定因（touch-to-wake 不支持，`PITFALLS #822`）；`TASKS/next/T51.md:5` 已带 ★ 结项节（一致），C3/D13 台账行本轮未逐条回查（不可核部分如实注明：需 `TASKS/NEXT.md` C3/D13 行现读，缺本轮命令输出）。
- **偏差③（结构性）：`INDEX.md` 存在两个 §0** —— `INDEX.md:92`（核对日期 2026-12-05 12:3x，现行）与 `INDEX.md:208`（核对日期 2026-12-02，**陈旧副本整段残留**，见第 5 节）。任何「§0 唯一状态入口」的读者会读到两份矛盾状态。以 `INDEX.md:92` 为准。
- 最新会话 `.pi/sessions/2026-12-05T05-12-57-505Z_*.jsonl` 无 assistant 文本，无可核对结论。

## 3. SSOT 反引号路径死链现查（脚本 = 提取 `` `路径` `` → `os.path.exists`，排除 `…`/`< placeholder>`/`##`/`file:line`/通配符/花括号展开后实存者）

**真死链（复现：`ls <路径>` 报 No such file）**：
- `INDEX.md:332` 与 `PITFALLS/README.md:427` 引 `docs/architecture.md:419` —— **`docs/architecture.md` 不存在**（`git log --all -- docs/architecture.md` 空，从未入库；另有 8 个 `reports/*` 引用同一路径）。真死链，需改指向或补件。
- `SESSIONS/README.md:5,30` 引 `RESOURCES.md`、`SESSIONS/README.md:170-195` 引 `CAMERA-2026-10-04-subagent.md`/`WCD939X-2026-10-04.md`/`G1-22-2026-10-05.md`/`UEFI-RESOURCES-2026-10-05.md`/`UEFI-UFS-BRINGUP-2026-10-05.md`/`KMOD-ALIGN-2026-10-05.md`/`BOOTCHAIN-2026-10-05.md`/`DT-UI-2026-10-05.md`/`CAMERA-2026-10-05.md` —— 均不存在于 `SESSIONS/`（该 README 自述「2026-10-14 从 RESOURCES.md §4 迁出时冻结」，正文是快照；属**快照内历史引用**，建议在文件头加一句「历史引用不保证现存」而非逐条修）。
- `SESSIONS/README.md:108` `archive/vk43-honest-gap`、`SESSIONS/README.md:203` `out/local-exp/expB-ufs-unpatched.img`、`reports/README.md:1343,2289` `out/r21-sbstop`、`PITFALLS/README.md:277` `patches/uefi/20261106R31`（实存的是 `-logfsdump` 后缀件）、`PITFALLS/README.md:220` `out/boot-elden-vk158.img`（实存 `.manifest`；`out/boot-elden-vk124-merged.img`/`out/boot-elden-dtbo3.img` 同况，`PROGRESS.md:42,55`）、`PROGRESS.md:36` `out/q28-bonded-dsi-2026-10-12.txt` —— `out/`/`archive/` 类多与 lean-audit 收尾顺序（出仓）相关，删除前按 lean-audit 口径走 bundle，不算「链错」而是「件已挪」，但**引用未更新**。
- `INDEX.md:141,162` `backup/out-history-20261105`：本地不存在但 `INDEX.md:141` 同行已写明「实际已于 2026-12-03 归档到 pan:backup/arch…」——**有出处的挪移，非死链**（列此备查）。
- 排除的假阳性：花括号展开引用全部实存（`reports/{forky-abi20-abi21-rebuild,phoc-059-rebase-device,stevia-059-rebase-device}-20261203.md`、`TASKS/{G1,G2,…}.md`、`patches/upstream/wcn7861-bt-20261205/{SENT,README}.md` 均在）；`TASKS/README.md:40` `D##/T##` 是书写形式；`PITFALLS/README.md` 的 `sessions/142…/317…/336…` 相对链接全部实存。

## 4. 数字对账

- `timeout -k 10 240 bash scripts/check-progress-counts.sh --selftest` → **rc=0**，输出 `G1 完成 36 / 在范围 38 [✅33 🟢3 🟡2 ❌2]`、`G2 完成 10 / 在范围 13 [✅7 🟢2 🎯1 🟡3]`。
- `TASKS/README.md:14`（G1 **36/38**）、`:16`（G2 **10/13**）、`:24`（同值 + 口径公式）与 selftest 输出同值；`INDEX.md:15`（`check-progress-counts` G1 36/38 · G2 10/13）同值。**三处同源同值，无异常。**
- 说明：`grep -o ✅ TASKS/G2.md | wc -l` = 25（含合并区间行与叙事列），不能作对账口径；唯一出口 = selftest（`TASKS/README.md:23` 自述）。
- **异常一处：`INDEX.md:15` 同行还写「`docs-health` 0/0/0（170 文档）」——现查 = 1 FAIL / 177 文档（第 1 节命令），该现值快照已过时**（属历史块，但数字与现值同句并存，易误引）。

## 5. 超长行 / 重复段现值（lean-audit 记录核对）

- lean-audit（`.pi/plans/lean-audit-20261203.md:11`）记「INDEX 第 82 行单行 5166 B」。现算：`awk 'NR==82{print length($0)}' INDEX.md` = **215 B**；**5166 B 的日期块现在位于 `INDEX.md:208`**（`awk` 逐行长度排序第一）。⇒ **行号漂移（82→208），字节数仍成立**。根因 = 第 3 节偏差③：旧 §0 未随下沉归档而整段残留为第二个 `## 0.` 标题（INDEX.md:208）。整体现值：INDEX.md 574 行 / 143367 B，>300 B 行 97 条共 48651 B（lean-audit 记 448 行 / 98.7 KB / 60 条 31.5 KB —— **均已恶化**）。
- lean-audit（同文件 :12、§C）记「PITFALLS/README.md 索引行正文 vs sessions/ 重复 61.4 KB」。现算：`awk 'length($0)>300{n++;s+=length($0)}END{print n,s}' PITFALLS/README.md` = **167 行 / 65687 B**；文件 509 行 / 186831 B（lean-audit 记 500 行 / 176 KB）。重复仍可复现：`PITFALLS/README.md:490`（#819 台账行抄整段正文）与 `PITFALLS/sessions/819-*.md:1` 同段并存。⇒ **结论仍成立（数字小幅增长）**；台账行数 468（`grep -c '^| [0-9]'`），lean-audit 记 459。

## 6. 事实抽样一致性：T107 / T57 / G2 C9

- **T107（ATL 真墙①）— 不一致一处。** `TASKS/next/T107.md:11-13`「下一步」仍写「最小：用真正的 OpenSLES 实现…先验证 tunnel 能否真正跑起（stage 前进到 5-window）」——此事**已完成**：`reports/atl-opensles-20261205.md:251`（判据已达成）+ `INDEX.md:86`（thin shim ⇒ tunnel `5-window ran_ok`，矩阵 4/4）。**以 reports/atl-opensles-20261205.md + INDEX.md:86 为准**（2026-12-05 第十七轮晚于 T107 立件第十六轮，时间序裁决 `INDEX.md` §2）；T107.md 的「下一步」节需父代理刷新。
- **T57（limbus 定因）— 一致。** `TASKS/next/T57.md:5`（真判据 = `Root_Detection=1` + ErrCode 20059，模拟器检测已证伪）与 `:10`（R1 阴性、mounts 文本被排除、剩余三候选）自洽；INDEX 侧现行 §0（INDEX.md:92 起的第十七轮块）无矛盾表述。注：`INDEX.md:315` 的历史块仍写「AppSealing 模拟器检测 kill」——是 2026-11-29 定因更正**之前**的旧叙事残留，按时间序以 T57.md 为准（该历史块未被 §9 更正回写）。
- **G2 C9 — 不一致一处。** `TASKS/G2.md:16` C9 行仍写「判定面 = **模拟器检测**，待一次改 prop 对照实验定案」——与 `TASKS/next/T57.md:5`「**已证伪模拟器检测**…真判据 = Root_Detection」直接矛盾；与 `archive/20261219-reports-old/limbus-appsealing-20261129.md` §9（已更正定因）矛盾。**以 TASKS/next/T57.md + 该报告为准**（11-29 §9 更正晚于 C9 行初写；C9 的「🟡 首条样本入表」事实本身无争议，仅定因字段陈旧）。

## 最该先修三条（供父代理裁定）

1. `INDEX.md:208` 重复 §0（5166 B 陈旧状态块）——按 lean-audit 拆分点下沉 `archive/topics/`，同时消掉双 §0。
2. `docs/architecture.md` 死链 10+ 处（INDEX.md:332、PITFALLS/README.md:427 等）——补件或改指向。
3. `TASKS/G2.md:16` C9 定因字段 + `TASKS/next/T107.md` 下一步节 + `TASKS/NEXT.md:23` D14「未发」——三处台账刷新为 reports/SENT.md 现值。

## 门

`bash .pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/gate.sh --lane b` rc 见下（收工自跑）。

## 门实跑（收工自跑，2026-12-05）

`timeout -k 10 300 bash .pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/gate.sh --lane b` → **rc=0**，6 项全 ok：
A1 报告契约 / A2 file:line 证据 47 处（≥8）/ A3 无可疑措辞 / S1 selftest rc=0 / S2 docs-health 现查 1 FAIL·177 文档（与报告一致）/ X 阴性对照判红。
