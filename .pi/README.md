# .pi/ — 项目的 AI 大脑（技能 / 记忆 / 子代理 / 会话）

> 分层与 SSOT 见根目录 `INDEX.md` §2。本文件只说明 `.pi/` 内部各目录的分工与纳管状态。
> **本表 = `.pi/` 的登记处（2026-11-26 审计 A4）**：新增/删除子项先改本表再落盘；
> 已退场：`tmp-tasks/`（2026-11-05 三张 lane 任务卡，正文已归档 `../archive/plans-tmp-tasks-20261105.md`）、
> `fabric/` + `fabric.json`（pi-fabric 2026-11-21 卸载后残留，2026-11-26 删除）、`agents/*.bak-alias-1112`（同日删 24 件）。
> 全局（`~/.pi/agent/`）与项目（本目录）**叠加加载**，由工作目录决定，无需切换 profile。

## 目录分工

> 2026-11-02：项目资产/记忆/技能/会话全部收归仓库内（`memory/` `skills/` `sessions/`），
> lane 工作树改在 `../wt/`、外部工作区在 `../external/`（均 ignore）。仓库外只留机器级资产（`~/.pi/agent/`）。

| 路径 | 内容 | 版本控制 | 说明 |
|---|---|---|---|
| `settings.json` | 本项目模型/会话/重试配置（`sessionDir`、provider、`retry`） | ✅ track | 项目级覆盖全局 |
| `AGENT-OPS.md` | **agent 行为/授权规范（唯一入口）**：自主优先 / 风险先备份 / 异常才上报 / 物理干预边界 / 写入权限 / 汇报时间盒 | ✅ track | 所有会话与子代理必读 |
| `CONCURRENCY.md` | **并发细则**（基线+fork / 提交 trailer / vk 分配 / lane 归属 / 父合并；入口 `scripts/lane.sh`） | ✅ track | `AGENT-OPS` 的下级；派子代理前必读 |
| `ORCHESTRATION.md` | **三层编排协议**（总管 / 一级角色 / 二级叶级）：职责、递归硬条件、深派判据、回执与复核、树内并发配额 | ✅ track | 2026-10-31 立；与 `CONCURRENCY.md` 同级，均受 `AGENT-OPS` 约束 |
| `lanes/` | lane 运行时元数据（旧 `lane.sh new` 时代产物；`worktree:true` 走 pi-subagents 自己的目录） | ❌ ignore | 现无写入者（2026-12-08 实测 0 个 `.tsv`）；保留仅为历史 |
| `memory/` | **项目记忆本体（唯一可写面）**：`MEMORY.md` + 记忆类技能 `skills/*/SKILL.md` | ✅ track | 2026-11-02 从仓库外收回；`~/.pi/agent/projects-memory/y700-elden` 是指向本目录的**软链**（`mem -t project` 仍可用）。自检 = `scripts/check-project-memory.sh`；`.recovery-*`/`.retired-*` 派生历史不入库 |
| `skills/` | **项目技能**（`SKILL.md` + `references/`）。与全局 `~/.pi/agent/skills/` 叠加 | ✅ track | `qualcomm-android-flashing` / `qualcomm-edl-flashing` / `gsi-device-adaptation` / `upstream-mail-ustc` / `vk-ledger-audit` / `waydroid-*` / `wifi-link-flap-triage` / `y700-adsp-ssc-sensors-bringup`。references 正文不入上下文，**用时 grep** |
| `plans/` | `plan` 技能产出的方案草稿（非权威，落地后结论进领域层）。**2026-12-12 起扁平**：新轮次 = 单层 `.pi/plans/YYYY-MM-DD-<slug>.md`，不造目录、不带 per-plan `gate.sh`；`lane-*/` 常设工作面仍是目录。口径见 `plans/README.md`，§56 A4 机检 | ✅ track | 临时规划产物 |
| ~~`missions/`~~ | ✅ **已退役（2026-12-08，仓库重整 B3）**：7 篇任务卡 → `archive/2026-12-08-retired-missions/`。派工背景走 `task` 正文 + `.pi/plans/<slug>/PLAN.md`；durable 记录走 pi-subagents 原生 `mission.*`（`~/.pi/agent/missions/`） | — | 旧目录名与原生 missions 混淆，且 54 天零更新 |
| `agents/` | **子代理角色卡（提示词源）**：一级 Lead（`physical-exec`/`doc-audit-lead`/`mail-io`/`code-boundary`）+ 二级叶级（`impl-worker`/`verify-worker`）+ 专题卡（现役 15 张；`subagents.agentExcludeDirs` 排除的 9 张在 `_parked/`） | ✅ track | 原生发现面 = `.pi/agents/**/*.md`（pi-subagents 文档 agents.md）；`tools` 一律不写（继承），模型由网关走别名 |
| ~~`workflows/`~~ | ✅ **已清空移除（2026-10-12）**：pi-subagents workflow 脚本（5 个）+ `plans/*-workflow.js`（5 个）已移入 `archive/2026-10-12-retired-pi-subagents-workflows/` | — | 旧方言已废弃、仅供追溯；复用须按 fabric 重写（`agents.run`/`Promise.allSettled`），**不要原地改语法** |
| `sessions/` | 会话轨迹 `*.jsonl`（运行时产物） | ❌ ignore | **逐会话快照档案见 `../SESSIONS/`**（检索用 `sessfind <关键词>` / `pi --resume` picker；`sessidx`、`session_search` 均已不存在）；归档策略见 `../RESOURCES/README.md` §3。2026-11-02 已把 `~/.pi/agent/sessions/` 下残余的本项目会话（含旧 home 路径 `/home/xuqianhui1001/y700-elden` 起步的）并回本目录，全局不再留副本 |
| `reports/` | `.pi/` 自己的审计/清理产物（非领域层报告；领域层报告在 `../reports/`） | ✅ track | 2026-11-26 审计 A4 登记进表 |
| `rambuild/` | 内存盘构建区的清单快照（`manifest.tsv`） | ✅ track | 同上 |
| `mcp.json` | MCP 服务器配置（37 B，当前为空壳） | ✅ track | 同上 |

## 派工背景 vs 角色卡（易混）

- 派工背景 = `subagent({ agent, task })` 的 **`task` 正文** + `.pi/plans/<slug>/PLAN.md`（任务边界/验收/gate）；
  durable 运行记录 = pi-subagents 原生 missions（`~/.pi/agent/missions/`，`mission.create/show/close`）。
- `agents/<x>.md` = **谁来做**：front-matter（`name`/`description`/`model`/`thinking`）+ 角色提示（短文）。
  原生发现面 = `.pi/agents/**/*.md`（不递归 `_parked/`：见 `settings.json` 的 `subagents.agentExcludeDirs`）；
  派工时用 `subagent({ agent: "<name>", task })` 直接引用；**不写 `tools:`**（一律继承全局工具面）。

## 约定

- 技能保持**可移植**：不写主机名 / IP / 用户名 / 凭据（见全局 `AGENTS.md`）。
- **行为标准只写在 `.pi/AGENT-OPS.md`**；子代理角色卡（`agents/`）只写角色专属补充，不另行定义自主/授权边界。
- ~~不写 summary/总结/摘要~~ **该禁令已作废（2026-10-19，用户裁定）**：它只造成 pi agent 文本流解析异常，是错误归因。现在允许收尾短报，但仍要求**交付落盘文件**，回复以「产物路径 + 关键数字」为主（见 `.pi/AGENT-OPS.md` §5/§6）。
- **编排接口（2026-10-31 起）**：总管 / 一级角色 / 二级叶级三层，协议见 **`ORCHESTRATION.md`**；子代理走 `subagent` 工具（pi-subagents；pi-fabric 已于 2026-11-21 卸载），
  pi-fabric 口径作废。并发上限、递归深度、树内配额、模型路由与工具白名单的唯一正文 = **`ORCHESTRATION.md` §3/§4**
  （模型/thinking 真源 = `~/.pi/agent/settings.json` 的 `subagents` 段）；派发排障见全局技能 `subagent-dispatch`。
- `sessions/` 不入 git；`sn.img`、`bootslot-b/avb.key` 等敏感物禁止入库。已退场的插件入口（`pi-messenger.json`、`messenger/`、`swarm*.sh`）不再放回本目录 → `archive/2026-10-04-retired-entrypoints/`。
- 记忆只存**跨会话有用**的偏好/教训/决策，不存可随时重推的临时细节。**项目记忆 = `.pi/memory/`（本仓库内，入库）**：
  `~/.pi/agent/projects-memory/y700-elden` 只是指向它的软链（2026-11-02 变更，此前是仓库外活文件 + `.pi/hermes-memory-mirror/` 镜像，镜像已废弃）。
  全局跨项目事实在 `~/.pi/agent/memory/`（`MEMORY.md` + `topics-*`/`failures-*`，旧目录 `pi-hermes-memory/` 已随插件卸载迁走）；项目机制/契约/测试坑写在 `.pi/memory/` 或角度层 `README.md`。
