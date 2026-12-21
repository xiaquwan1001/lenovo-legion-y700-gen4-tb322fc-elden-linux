# 插件能力缺口证据：执行与验收/workflow 失控（pi-agent-handoff + pi-taskboard）

> 用户 2026-12-18 指示：a 槽会话退化**与模型无关**（两后端同一模型）；要查的是**执行和验收这两步的考核标准与工作流**，
> 并指出 **handoff 插件与 taskboard 插件能力不足** —— 本文件收集可回查证据，供插件 owner（`~/pi-plugins` 会话）评估。
> 关联事故复盘 = `reports/android-aslot-process-regression-20261218.md`。

## 0. 现象基线（12-18 安卓 a 槽专线三个会话）

| 指标 | 12-17 r128（对照） | 12-18 三会话 `92bee1be`/`dc9b123e`/`9a8602ec` |
|---|---|---|
| `check-doctor` | 7 | **0 / 0 / 0** |
| `close-txn` / `git commit` | 0 / 10 | **0 / 0 / 0** |
| 读 `.pi/AGENT-OPS.md` | 2 | 0 / 0 / 0 |
| `scripts/trial.sh` 验收记录 | 有 | **0 / 0 / 0**（无 record 仍写 verdict） |
| 一次性手写脚本 | 复用既有入口 | `out/android-aslot-invest-20261218/` 新写 **7 sh + 1 py** |
| 收尾状态 | 提交 `05b145253f` | 报告 untracked 至 16:xx；`check-doctor` FAIL=7（out 账本 2、sha 2、孤儿 9 篇）；另有 2 个归档 `.img` 被 `fsck.f2fs -l` 原地改坏 |
| taskboard 入板 | — | y700-elden 板：只有 1 条 done（`t-20261217-d3bcfe`）+ 0 archived；a 槽 r127/r128/12-18 任务 **0 条入板** |

## 1. 证据 A：session_handoff 的 brief 是自由文本，缺"执行/验收标准"的结构约束

- 工具参数只有 `brief / goal / done / todo / human`（`~/pi-plugins/pi-agent-handoff/extensions/pi-agent-handoff.ts:172,185,186,200`）；
  校验只看长度：`minBriefChars`（默认 40）与 32 KiB 上限（`src/brief.ts:23-25`）。**无字段级必填**：是否写验收命令、是否写未收尾项、是否跑门禁，全靠模型自觉。
- `renewBrief`（`done/todo/human` 自动合成）只采集 `git log --oneline -5`、`git status --short`、固定候选指针（`AGENTS.md/TODO.md/PLAN.md/BACKLOG.md/ROADMAP.md/.pi/plans`，`src/brief-compose.ts:13,36-60`）；
  **不采集** taskboard pointer、`check-doctor` 读数、trial/证据记录；只把脏工作区当文本贴进去，**不阻断**交接。
- 实例（12-18 brief `~/.pi/agent/state/agent-handoff/briefs/079b8e7a3736-92bee1be.md` §1 末行）：
  `收尾总闸：scripts/check-doctor.sh（还没跑，等设备回 Linux 后跑，FAIL=0；WARN 归类）` —— 收尾被写进 brief 明确推迟；
  下一棒 `7f4206abe793-dc9b123e.md` 也未跑，链尾 `9a8602ec` 只写"文档现状已如实记为收尾待物理复位" —— **收尾在交接链上无人负责**。
- `kickoffMode:"pointer"`（`agent-handoff.json`；README "Kickoff: pointer vs full"）明确要求新会话"这是材料不是待办、先规划"，
  但 brief 无验收骨架时，新会话拿到的只是一段叙述性"下一步"，执行与验收没有判据。

## 2. 证据 B：pi-taskboard 无验收字段与完成校验（done 随手可过）

- create/update 参数（`~/pi-plugins/pi-taskboard/extensions/pi-taskboard.ts:95-135`）：`title/spec/level/priority/deps/locks/dueAt/expiresAt/role/...` ——
  **无 `acceptance` / 验收判据 / verify 命令字段**；`spec` 是自由文本。
- `done` 的 `gate` 默认 **pass**：`src/core.mjs:971` `const gate = input.gate === "fail" ? "fail" : "pass";`；
  `summary` 缺省 `"(no summary)"`（`:973`）；`evidence`/`artifacts` 可选、不校验（`:978-979`）；`finishInner`（`:956-1010`）无任何外部命令/hook/复核。
  ⇒ 完成判据 = worker 自己填的字符串，没有"验收标准非空且被核实"的机械门。
- `taskboard brief`（`src/core.mjs` brief 函数）只输出计数/ready/blocked 标题，**不含任务验收标准或证据**；`pointer.mjs:142` 的指针行也只有 `id/level/done/时间/标题+summary(100字)`。
- 与 handoff 零集成：`grep -rn taskboard ~/pi-plugins/pi-agent-handoff/src ~/pi-plugins/pi-agent-handoff/extensions` = **0 命中**；
  `grep -rn handoff ~/pi-plugins/pi-taskboard/src ~/pi-plugins/pi-taskboard/extensions` = **0 命中**。
- pump 派单文案（`src/pump.mjs:202`）只给三步：`claim` / `progress` / `done --gate pass --summary ... --evidence ...` —— 没要求验收命令或复核。

## 3. 证据 C：待办/收尾源多头并存，没有一个"收尾闸"

- y700-elden 同一批工作在 4 个源里各写一份：`TASKS/next/T57.md`、`.pi/pending/ledger.jsonl`、`taskboard`、`pi-auto` 的 `next` marker（`~/.pi/agent/state/auto/next/`）；a 槽专线三会话一次都没入板。
- **收尾门禁没人强制**：handoff 不禁脏工作区/未跑 doctor；taskboard `done` 不校验；`auto_switch off` 不校验；
  本轮（第 4 个会话）才靠人一句"检查一下"才发现 doctor FAIL=7 并补 commit。
- 验收记录缺位：`scripts/trial.sh` 产出的 `reports/trials/*.json` 在 12-18 三会话 0 条，但报告里写了多段 verdict —— 判据（"无 record 不得写 verdict"）只活在项目 AGENTS.md 文本里，插件层无任何最小钩子。

## 4. 给插件 owner 的候选改动（待评估，非结论）

1. **taskboard 验收面**：create 增加 `acceptance`（可执行判据/命令/期望，或指针）；`done` 时缺 `acceptance` 或 `evidence` 为空 → 拒绝或强制 `gate=unverified`；`gate` 默认改 `unverified`；可选 `done --verify` 跑 acceptance 记录 rc。
2. **board ↔ brief 联动**：给 handoff 暴露只读 `taskboard snapshot`（本 cwd board 的 active/ready/blocked + acceptance + 证据路径），`session_handoff` 自动带进 brief；pointer kickoff 提示先 `taskboard brief/list`。
3. **收尾闸（可选/可配）**：handoff 前（或 taskboard done 前）机械检查：git dirty、最近一次门禁 rc、未入板/未建 record 的 open 任务 → 写进 brief 的"未收尾项"章节（至少可见，不静默丢）。
4. **统一退出出口**：`auto_switch off+next` 的 next marker 与 taskboard 互通（自动建一条 ready 任务或带 taskboard id），避免四套待办各自为政。

## 5. 复现/证据索引

- 会话：`.pi/sessions/2026-12-18T05-31-53-469Z_92bee1be…jsonl`、`…07-15-38-480Z_dc9b123e…jsonl`、`…07-48-51-252Z_9a8602ec…jsonl`；对照 `2026-12-17T12-19-19-738Z_d56c5ea4…jsonl`
- brief：`~/.pi/agent/state/agent-handoff/briefs/079b8e7a3736-92bee1be.md`、`7f4206abe793-dc9b123e.md`
- 插件源码：`~/pi-plugins/pi-agent-handoff/{extensions/pi-agent-handoff.ts,src/brief.ts,src/brief-compose.ts}`、`~/pi-plugins/pi-taskboard/{extensions/pi-taskboard.ts,src/core.mjs,src/pointer.mjs,src/pump.mjs}`
- 事故与产物：`reports/android-aslot-process-regression-20261218.md`、`out/android-aslot-invest-20261218/*.sh`、`reports/artifacts/android-aslot-invest-20261218/scripts/`
- 板现状：`.pi/taskboard-pointer.md`（active=1 done，ready=0）；`taskboard list --all` 可复核

## 6. 投递结果与独立复核（2026-12-18 17:0x）

- peer 会话：`~/pi-plugins` `f1b10e40-fe12-4257-b957-ff41d508b4c3` 已实现并本地提交 **`6b6a635`**（19 files, +491/−40；未 push/未发版，未动 y700-elden）。
- 改动摘要（peer 报）：taskboard 增 `acceptance`（create/update `--acceptance`，schema v3）；`done` gate 改 `pass|fail|unverified`（默认 `unverified`），`--gate pass` 强制 acceptance+evidence+summary 否则 exit3 `verification-required`；list/show/brief/pointer/pump 暴露验收与 UNVERIFIED；`brief --json` 增 active/unaccepted/nextMarker 快照；handoff 增 `acceptance` 参数 + brief 自动追加验收标准/board 快照/未收尾项；`agent-handoff.json` 增 `closingGate`（`warn` 默认 / `block`）；next marker 只读互通（未自动建板任务）。
- **本会话复核（4 个廉价锚点 + 同 gate 重跑）**：① `git log` HEAD=`6b6a635`、19 files +491/−40；② `core.mjs` gate 默认 `unverified`（:1026）且 `verification-required`（:1035-1046）、`brief-compose.ts` acceptance/closingGate（:91-137）、`config.ts:55` 默认 warn；③ 重跑 `npm test -w pi-taskboard` = **93 pass / 0 fail**；④ 重跑 `npm test -w pi-agent-handoff` = **133 pass / 6 skip / 0 fail**、`bash tools/verify.sh` = **pass=11 skip=0 fail=0**（与 peer 报数一致）。
- 待办/提醒：新工具 schema 需 `/reload` 或新会话才对本机其它会话生效；y700-elden 的 `~/.pi/agent/agent-handoff.json` 仍无 `closingGate`（默认 warn），要阻断交接须显式设 `"closingGate":"block"`；pi-plugins 未 push/发版（归其仓流程）。
