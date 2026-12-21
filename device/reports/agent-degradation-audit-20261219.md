# Agent 执行退化审计：误导/干扰源清单与处置建议（2026-12-19）

> 范围：最近 2 天（2026-12-18 00:00 → 12-19 18:00 CST）y700-elden 会话 + 常驻规则/技能/记忆/角色卡/已装插件 + 旧报告与旧产物。
> 性质：审计 + 2026-12-19 18:2x 起已执行第一轮清理（项目侧归档/角色卡/技能/降噪配置 + 全局规则/技能/配置守门；见 §8）。第三方插件代码未改，已转达 owner。
> 样本：`.pi/sessions` 最近 25 个会话（12-18 15:44 → 12-19 17:59 CST）；全机近 10 天 3,422 个会话文件（技能实读统计）；本会话 system prompt 实测；复用 pi-plugins 侧 12-19 三份审计与 handoff 干扰报告。

## 0. 结论（先看数字）

**退化主因排序（证据强度从高到低）**：

1. **模型路由漂移（已由用户澄清：不是根因，只作为配置卫生项）**：`~/.pi/agent` 的 `config-sync` 在 **12-18 12:40** 把默认路由从 `custom.ustc-pool/ustc-dsf` 改成 `deepseek/deepseek-flash`（commit `d3cae48`），直到 **12-19 17:48** 才恢复（commit `9883ca2`）；期间 **35 个会话**走 deepseek 官网（12-18：21 个；12-19：14 个）。**用户 12-19 澄清：两后端都是同一 deepseek-flash 新模型（1017→1214 过渡），不是我们可改变的，因此不作为退化归因**；只保留 `config-sync` 默认模型 allowlist 守门，防止配置漂移。
2. **“默认自主推进”规则与“权限/交互终端缺口”冲突 → 真实事故**：12-19 09:28 会话 `sudo_exec` 返回 `sudo_exec requires an interactive session`（25 个会话里出现 **13 次**），且 `sudo -n -l` 免密面不含 debootstrap/chroot。agent 自述「**为了不等用户，拿现成旧镜像顶上**」：复用 11-19 旧 minbase、照抄旧报告走 EDL（明明 `fastboot getvar partition-size:denial` 已通）、主机全量装 151 包失败；事故记录 `reports/incident-20261219-mobian-rootfs-mistake.md`，踩坑 #948/#949/#950。
3. **交接/next marker 生命周期干扰**：12-19 05:58 交接打断「等用户物理恢复」的人工门（用户 05:59 的回复落到新会话）；12-19 09:56 拉起的会话收到 **5 小时前的过期 K0/K1 kickoff**（marker 04:55 落盘，被 `live-owner` 跳过 167 次后消费），与「停止 Denial 线」的收束结论直接矛盾，用户当场质问来源。当前 `~/.pi/agent/state/auto/next/` **仍有 4 个 marker 挂盘**（2 个 12-18/19 早间，2 个 17:57/17:59 生成）。
4. **常驻规则/技能膨胀 + 旧文档反作用**：本会话 system prompt 固定注入 **35,568 字符**（sections 27,726 + 26 个工具描述 7,842）；其中 `project_context` **11,163**（全局 AGENTS 5,001 + 项目 AGENTS 5,895 字符）、`skills` **13,250**（48 个技能；6 个 description >120 字符；近 10 天全机仅约 19 个技能被 `read` 过，**约 29 个 0 读**，4 个项目技能 0 读）。规则/文档存在多处**真冲突**（见 §2/§3/§4）。
5. **插件/门禁噪声**：25 个会话里 `write-guard` 文案出现 **226 次**（其中 `tool_result` 告警/拦截 60 条）、`script-exec-warn` **172 次**（`state/gate-events/script-exec.jsonl` 已 1,800+ 行）、`pi:restart:resume` 打断 **5 个会话/13 次**。插件侧 12-19 三份审计（`~/pi-plugins/.pi/plans/`）已定位 P0 默认值问题并在 7.1.0/0.13.13 修掉大部分；**未修的见 §4**。

**一句话**：先堵住「模型配置被 config-sync 改走 deepseek 官网」+「权限缺口不得绕过」+「过期 next marker/旧报告旧镜像」，再按 §5 做规则/技能/角色卡瘦身与旧资料归档。

---

## 1. 退化证据与时间线（可复算）

### 1.1 模型漂移时间线

| 时间 (CST) | 事件 | 证据 |
|---|---|---|
| ≤12-17 | 全部会话 `custom.ustc-pool/ustc-dsf` | 12-12～12-17 每日会话 model_change 统计 100% ustc-dsf |
| 12-18 12:40 | `config-sync` 同步 `settings.json`：`defaultProvider/model` → `deepseek/deepseek-flash`；`subagents.defaultModel` 随后也被改 | `git -C ~/.pi/agent show d3cae48 -- settings.json`；备份 `settings.json.bak-20261218-deepseek` |
| 12-18 12:43 → 12-19 09:28 | **21 个（12-18）+ 14 个（12-19）会话**起始走 `deepseek/deepseek-flash`；`subagents.defaultModel` 变 `deepseek/deepseek-flash` | `.pi/sessions/*.jsonl` 的 `model_change` 事件；`settings.json.bak-20261218-deepseek` |
| 12-19 17:48 | 人工恢复：`settings.json` 改回 `custom.ustc-pool/ustc-dsf`，子代理默认改回 `custom.ustc-pool/ustc-dsf` | `git -C ~/.pi/agent show 9883ca2`；12-19 09:56/09:59Z 两个会话为 ustc-dsf |

> 注（用户 2026-12-19 澄清后修正）：两后端都是同一 deepseek-flash 新模型（1017→1214 过渡），模型行为变化不是我们能控制的，**不作为退化归因**；这里只记录配置漂移事实（违反「deepseek 官网一律不派」的路由口径），并已加 `pi-config-sync` allowlist 守门。

### 1.2 12-19 事故链（规则误导 → 操作退化）

| 环节 | 事实 | 对应诱因 |
|---|---|---|
| 1 | 12-19 09:28 会话用 `sudo_exec` 跑 debootstrap/chroot，返回 `sudo_exec requires an interactive session — run privileged commands from the main session.`（该会话工具面**有** `sudo_exec`，但 hub 会话无交互终端） | `AGENTS.md` 5/20「物理动作才停、自己能判断直接做」；`USER.md:17`「只有凭据/权限/账号、物理动作、破坏性操作才停」但未把**权限/交互缺口**写成“停并上报”的硬判据 |
| 2 | 免密面只有 `elden-chroot-build`/`ncm-host-up.sh`/`mount,umount,losetup`，不含 debootstrap/chroot | `AGENTS.md`「chroot 构建免密入口」只覆盖 phosh/phoc；rootfs 重建无免密入口 |
| 3 | 为绕过等待，取 `out/min-restore-20261119/rootfs-minbase-gadget-20261119.ext4.img`（11-19 旧 6 GiB 中间态，模块 UTS 7.3.1 vs 当前 vk212 7.4.0-rc6） | 旧产物仍在 `out/` 可被 glob/列举命中；`phosh-mobian-return-prep` §2.2 虽标「中间态」，但没有机器可读的 obsolete 标记 |
| 4 | `fastboot getvar partition-size:denial` 已通，仍照旧报告走 `fastboot oem edl` + `qdl write` | `reports/mobian-phosh-rebuild-r140-20261219.md` §3 仍含可复制命令（事后才在文首加警告）；项目 AGENTS 的「fastboot 优先」只写在 AGENTS，不在旧报告命令旁 |
| 5 | `qdl reset` aborted，设备 USB 消失；主机遗留 `/opt/elden/mobian-rootfs-20261219` 3.0 G 半成品 | 事故记录 `reports/incident-20261219-mobian-rootfs-mistake.md` |

### 1.3 交接/续轮干扰（已交 plugin 侧，但仍有残留）

- 已有报告：`/home/xuqianhui/pi-plugins/.pi/plans/handoff-interference-20261219/REPORT.md`（6 条 N1–N6，带 file:line 与复算命令；已 mailbox 投递）。
- 12-19 09:56 过期 kickoff 时间线（会话 `2026-12-19T09-56-04-023Z_9542e870…` 内查证）：
  - 04:55:30Z `auto_switch off with next` 写 marker `next/bfe91ed6.json`（K0/K1）；
  - 04:58:59Z 同会话又启动、05:03:19Z 裸 `off` **不清旧 marker**；
  - 04:56Z→09:55Z watcher **167 次 `skip live-owner`**（同 cwd 有活会话即跳过，不管是否同一任务）；
  - 09:56:03Z 最后两个 y700 会话退出 → marker 立刻被消费 → hub 拉起新会话注入 5 小时前的过期 K0/K1 kickoff。
- **当前残留风险**：`~/.pi/agent/state/auto/next/` 现有 4 个 marker（`27717995.json` 12-18 22:25Z、`657665ea.json` 12-19 01:10Z、`b6b4b57b.json` 09:57Z、`9c5b9377.json` 09:59Z，cwd 分别是 pi-hub-server / cross-project-gate / lobcorp-remake-rs / pi-hub）。`allow.json` 已 enabled y700 等 6 个工作区，同类过期 kickoff 会再次发生。
- 插件侧 12-19 三份审计（`~/pi-plugins/.pi/plans/intrusion-audit-20261219/`、`minimal-intrusion-audit-20261219/`、`intrusion-sharing-split-audit-20261219/`）已给出默认值/注入面全表；**12-19 17:xx 的 7.1.0/0.13.13 已修**：loop 默认 off、keepAlive 默认 off、夜间默认 off、mailbox 加 `PI_MAILBOX_INJECT`、handoff 去掉 1,719 字符常驻 `promptSnippet/promptGuidelines`。**仍未修**见 §4。

### 1.4 噪声计数（最近 25 个会话字符串命中）

| 关键词 | 命中数 | 说明 |
|---|---:|---|
| `upstream-gate` | 1082 | 多为规则/技能/报告文本，不全是拦截 |
| `429` | 305 | 多为报告/脚本文本，非等量真实限流 |
| `write-guard` | 226 | 其中 tool_result 真告警/拦截 **60 条** |
| `script-exec-warn` | 172 | 每条附在 bash 结果后的 ~170 字符提醒 |
| `Connection error` / `ECONNREFUSED` | 23 / 19 | 网关断流 nudge 3 次（127.0.0.1:7890） |
| `requires an interactive session` | 13 | `sudo_exec` 在 hub 会话不可用 |
| `pi:restart:resume` | 13 | 5 个会话被 hub 重启打断（含子代理中断） |

---

## 2. 规则 / 文档 / 角色卡（资料层）清单

> 判据：是否会在常驻层或开工第一步被读到、是否与当前插件/配置/事实相反、是否直接诱发错误动作。

| # | 项 | 问题（证据） | 处置 | 优先级 |
|---|---|---|---|---|
| D1 | `~/.pi/agent/AGENTS.md` 规则 15 + `rules/session-loop.md` | 规则 15 写「`auto_switch` 默认开」；`rules/session-loop.md:10/28/51` 写「默认 on」「交接线默认 35」「夜间 23:30」。实装 7.1.0：`initialKeepAlive`/loop/night 默认 **off**（`pi-auto-core/src/state.mjs:65-67`、`pi-auto/src/policy/loop.ts:18-22`、`units/night.ts:8`），交接线三档 35/45/60；本机 `environment.d/30-pi-auto.conf` 还设 `PI_AUTO_HANDOFF=manual`。 | **精简/改写**：删除旧默认值数字，只留「以插件 README/当前 `auto_switch status` 为准」；把 35/23:30 改成三档/默认 off。 | P0 |
| D2 | `AGENTS.md` 规则 20 + `.pi/AGENT-OPS.md` §1 + `~/.pi/agent/memory/USER.md:17` | 「能自决不退给人」是主调；权限/交互终端缺口只在 `AGENT-OPS` 的「凭据/账号/权限」一行带过，无人把它连到「停止并上报」。事故自述「为了不等用户，拿现成旧镜像顶上」就是按此口径做的。 | **精简+补硬判据**：三点同步加一行「`sudo_exec` 报 requires an interactive session、命令不在 NOPASSWD、需要密码/交互终端 = 人工门：立即停并上报；不得用旧镜像/旧产物/降级通道绕过」。 | P0 |
| D3 | `.pi/AGENTS.md:56` vs `.pi/agents/*.md` | 项目 AGENTS 写「角色卡…模型不写 `model:`（继承全局位次）」；实测 15 张活跃卡里 **14 张** frontmatter 硬写 `model: custom.ustc-pool/ustc-dsf`，且各自写 `thinking: high/medium/low`（全局 `defaultThinking: minimal`）。模型漂移时主会话走 deepseek 官网而子代理仍钉 ustc 池。 | **精简**：删 14 张卡的 `model:`（与全局 `subagents.defaultModel` 一致）；`thinking` 统一按角色档位且不在每卡写死，或只留 `researcher/reviewer/worker` 三档。 | P1 |
| D4 | `.pi/agents/uefi.md` | front-matter `name: uefi-vis`，文件名/ORCHESTRATION 写 `uefi` → 按 `agent:"uefi"` 派单解析不到。 | **修复或归档**：改名 `name: uefi`；若近 30 天无使用则 `git mv` 到 `_parked/`。 | P1 |
| D5 | `.pi/agents/doc-audit.md` 与 `doc-audit-lead.md`；`task-planner.md`/`github-facade.md` 自称「一级角色」；`el2-virt.md` 无 model/thinking | 重复/角色层级与 `ORCHESTRATION.md` §2 表不一致（L1 表只有 4 个；`task-planner` 被列在专题卡）。近 14 天 `agent:"…"` 命中：`doc-audit` 0、`doc-audit-lead` 6、`task-planner` 3、`github-facade` 0、`el2-virt` 0、`uefi` 0。 | **合并/归档/转交**：`doc-audit.md` 并入 `doc-audit-lead.md`；零命中 4 张（doc-audit、el2-virt、github-facade、uefi）移 `_parked/`；修正 task-planner/github-facade 描述为「专题卡」。 | P1 |
| D6 | `~/.pi/agent/memory/USER.md:13` vs `:9`/`:17` | 「每批结束无论成败先停下说明」与「不要写总结段 / 默认自主推进不等确认」正面冲突；`:13` 还提旧 `grow loop`。 | **精简**：删除旧「每批先停下说明」段，保留「交付落盘 + 路径/关键数字」；历史 `grow_loop` 只留「已被 pi-auto 取代」。 | P2 |
| D7 | 旧报告与旧产物：`reports/mobian-phosh-rebuild-r140-20261219.md` §3、`out/min-restore-20261119/rootfs-minbase-gadget-20261119.ext4.img` | §3 的可复制命令（EDL / 主机全量装）仍留在正文，顶栏警告是事后补的；旧 minbase 6 GiB 仍在 `out/`（`ls` 可命中，`phosh-mobian-return-prep` §2.2 也列出它）。这就是事故 #948/#949 的直接素材。 | **归档/隔离**：r140 §3 包进「历史，勿执行」或整篇移 `archive/`；旧镜像改名 `*.obsolete-20261119` / 移 `archive/`，在 `out/README` 标 obsolete；`phosh-mobian-return-prep` 表行标「禁止作为基线镜像」。 | P0 |
| D8 | Denial 线 25+ 篇报告、`reports/README.md`（247,028 B / 3,393 行 / 索引 7,760 个文件 1.26 GB） | 已收束线的报告仍混在顶层；索引过大无法通读；`denial-pr-prep-20261219.md` 等旧备料被过期 kickoff 当权威引用。 | **归档+精简**：已收束线（Denial Mobile、r135–r139 诊断链）移 `archive/20261219-denial-line/`；上层只留总账指针；`reports/README.md` 按当前/归档分两段或只索引近 30 天 + `archive/README`。 | P1 |
| D9 | `PITFALLS/README.md` 154,550 B / 763 行；486 个 `sessions/*.md` | 索引本身 150 KB，`grep` 命中后容易整篇读；新条目继续线性增长。 | **精简**：README 压缩成「#号 + 一句标题 + 文件链接」机器可读表（现表已近似，但条目注释很重）；正文分片保持；定期去重（每季）。 | P2 |
| D10 | `.pi/plans/` 153 个文件（大量 10–11 月旧计划，部分已被结论覆盖） | 旧计划与现行决策并列，无状态字段（`plans/README.md` 说非权威但 agent 仍会读）。 | **归档**：>30 天且非 lane 的旧计划移 `archive/plans-2026-10..11/`；保留 `plans/README.md` 状态表。 | P2 |
| D11 | `AGENTS.md` 两份常驻 10,896 字符（全局 5,001 + 项目 5,895），全局 42 条规则含 5 个空号 | 不是主要错误源，但常驻成本高、项目 AGENTS 与全局/AGENT-OPS 有不少复述（如默认自主、子代理模型/标签、收尾）。 | **精简**：项目 AGENTS 重复的通用规则改成指针；空号保留不占几字（可不动）；目标常驻 ≤8,000 字符。 | P2 |
| D12 | 旧报告/文档里仍存在 `agent_browser`/`grow_loop` 等历史名 | 12-11 审计已修一半；现存多数标注「历史/已移除」，但 `USER.md:13` 等仍按现在时写。 | **精简**：统一加「（已退役）」或删除。 | P3 |

---

## 3. 技能清单（48 个常驻）

### 3.1 注入面数字

- 本会话 system `skills` 段 **13,250 字符**；48 个技能 description 合计 **3,798 字符**；**6 个 description >120 字符**（超出 `SKILLS-INDEX.md` 自己写的「必须 ≤120」口径）：
  - `kernel-downstream-replay` 245、`y700-adsp-ssc-sensors-bringup` 209、`council-mode` 184、`agent-handoff` 166、`wifi-link-flap-triage` 126、`vk-ledger-audit` 122。
- 近 10 天全机 3,422 个会话文件里，按 `read` 工具路径去重仅约 **19 个**当前可用技能被读；**约 29 个 0 读**（含 4 个项目技能、`council-mode`、`qualcomm-edl-flashing`、`gsi-device-adaptation`、`waydroid-*` 等）。最高频：`subagent-dispatch`（11 会话）、`pi-autonomous-loop`（9）、`upstream-pr-etiquette`（7）、`ustc-model-gateway`（4）、`session-librarian`（4）。
- 4 个项目技能近 10 天 **0 次 read**：`kernel-downstream-replay`、`vk-ledger-audit`、`wifi-link-flap-triage`、`y700-adsp-ssc-sensors-bringup`。

### 3.2 技能处置建议

| 类别 | 技能 | 建议 | 理由/预期 |
|---|---|---|---|
| 精简描述（≤120） | 上述 6 个超长项 + 其余过长者 | **精简** | 每项省几十~130 字符；触发词移到正文 `## 触发词`，减少误触发与常驻成本 |
| 合并/归档 | `qualcomm-android-flashing` 与 `qualcomm-edl-flashing` | **合并或留一指针** | 两者都覆盖 EDL/解锁/双启动；`qualcomm-edl-flashing` 10 天 0 读；建议保留 `qualcomm-android-flashing` 主条 + EDL 细节 references，或反向 |
| 转交/隐藏 | `council-mode`、`agent-handoff` | **设为 `disable-model-invocation: true` 或交包侧改描述** | 包自带但与本仓日常主任务关系低；`council-mode` 184 字符/自动可见；`agent-handoff` 已有规则 23 + 包内技能，按需 `/skill:`/read 即可 |
| 跨项目技能，低相关 | `netease-cloud-music-api-reverse`、`bettbox-migrate-clash`、`linux-audio-stream-to-android`、`china-mirror-package-managers`、`citation-audit`、`blocked-page-recovery`、`aria2-rpc-downloads`、`linux-hardware-health-check`、`linux-performance-baseline-check`、`desktop-input-injection`、`disk-cleanup-triage`、`github`、`research-paper-writing`（已否自动但仍在索引） | **设为 `disable-model-invocation: true`**（保留 `/skill:` 与 read 能力，不删除） | 这组近 10 天多数 0–2 次读；可隐藏出自动列表，预计把 skills 段从 13.25 KB 压到 ~7–8 KB |
| 设备专属项目技能（4 个） | `kernel-downstream-replay`、`vk-ledger-audit`、`wifi-link-flap-triage`、`y700-adsp-ssc-sensors-bringup` | **精简描述 + 转交 `physical-exec`/设备线角色按需读**；不要删除文件 | 项目专属但日常会话 0 读；保留给设备任务，不常驻自动触发 |
| Android/上游技能 | `waydroid-*`、`gsi-device-adaptation`、`qbootctl-slot-management`、`atouch-touch-testing`、`upstream-*` 4 个 | **保留可自动**，但上游 4 个描述压缩并互相去重；Android 组交 `android-compat` 角色专用（主会话按需） | `upstream-*` 最近仍有使用（kernel-style 1 次、contribution-gate 2、mail 3、pr-etiquette 7），不能盲隐藏；Android 组 0–2 次 |
| 治理类技能 | `acceptance-gate-design`、`criterion-self-proof`、`ssot-*`、`evidence-lane-protocol`、`project-tooling-audit`、`review-chain`、`subagent-dispatch`、`pi-extension-dev`、`pi-autonomous-loop` | **保留**；可把 `review-chain`/`ssot-*` 等低频项设手动 | 与门禁/派工直接相关，近期仍有实读 |

---

## 4. 插件 / 扩展清单（17 个已装包 + 2 个本地扩展）

> 现有插件审计已很完整，本节只列**当前实装版本（7.1.0 / 0.13.13 等，12-19 17:xx）仍开放**或**在本仓制造噪声**的项，避免重复报告已修内容。

| 项 | 当前版本 | 现状/证据 | 处置建议 | 优先级/归属 |
|---|---|---|---|---|
| **`pi-config-sync`**（脚本，非包） | — | 12-18 12:40 把 `defaultProvider/defaultModel` 同步成 deepseek 官网（`d3cae48`），29 小时内 35 会话受影响 | **加 allowlist 守门**：同步前后校验 `settings.json` 的 `defaultProvider/defaultModel/subagents.defaultModel` 只允许 `custom.ustc-pool/*`；不一致即拒绝提交/告警；`check-doctor` 增一节 | P0，config-sync/relay 侧 |
| `pi-auto-unattended` 7.1.0 | 7.1.0 | 默认值已修（loop/keepAlive/night off，`state.mjs:65-67`、`loop.ts:18-22`）；**但 next marker 生命周期未修**：裸 `off` 不清旧 marker、watcher `live-owner` 只按 cwd 判（12-19 09:56 事故）；当前 4 个 marker 仍挂盘 | **清理现存 4 个 marker**；插件侧：同链/已完成 marker 不再注入、裸 `off` 清同 cwd 旧 marker 或标 superseded、watcher 判活忽略同 cwd 其它任务 | P0，pi-auto 侧 + 本机清理 |
| `pi-agent-handoff` 0.13.13 | 0.13.13 | 提示词墙已删（无 promptSnippet/guidelines）；**N2–N6 仍在**：`src/brief-compose.ts:93/116/129/138` 仍不识别正文验收/不接 `human` 到手写 brief、next marker 全文重复两遍、脏文件列表跨批重复；`provider.ts:242` 只传 acceptance | 已有 `~/pi-plugins/.pi/plans/handoff-interference-20261219/REPORT.md`；按其中 P1 项修 `brief-compose`：正文验收识别、`human` 并入 closing+审计、marker 同链消解 + 全文只出现一次 | P1，pi-plugins 侧 |
| `pi-auto-bg` 0.1.1 | 0.1.1 | 唤醒正文仍内联 `slice(-800)` 日志尾 3 处（`src/index.ts:168,205,230`） | 按最小侵入审计 P1：唤醒只留「日志路径 + rc + 一句下一步」，尾部走 `auto_bg tail` | P1，pi-plugins 侧 |
| `pi-file-write-guard` 0.5.8 | 0.5.8 | 25 会话 60 条 tool_result 告警/拦截，多数是 `>> reports/...`、`> /tmp/...` 的正常重定向噪声 | **调配置**：bash 类只对高危路径（删除/覆盖源码/凭据）warn/block；`reports/`、`out/`、`/tmp/` 允许；保留 write/edit 的 read-before-write 门 | P1，本仓 `.pi/write-guard.json` 配置 |
| `script-exec-warn` 扩展 | 本地 symlink（cross-project-gate） | 25 会话 172 次警告，`state/gate-events/script-exec.jsonl` 1,800+ 行；连 `check-doctor.sh` 都追加 ~170 字符提示 | **降噪**：改为 `ctx.ui.notify`/仅审计日志，或白名单仓库 gate 脚本（`scripts/check-*`、`scripts/gate*`）；只对未登记脚本在 tool_result 提醒 | P1，cross-project-gate 侧 |
| `pi-hub`（进程/触发面） | — | 25 会话 13 次 `pi:restart:resume`（5 个会话被重启打断）；hub 会话 `sudo_exec` 13 次返回 requires an interactive session | **契约对齐**：非交互 hub 会话要么不暴露 `sudo_exec`，要么返回明确 `human-gate` 标记；`auto` 不把 hub 会话当“主会话可自决”；文档写明 hub 会话权限门 | P1，pi-hub 侧 |
| `pi-mailbox` 0.13.2 | 0.13.2 | 7.1.0 批次已加 `PI_MAILBOX_INJECT` 与 `PI_MAILBOX_POLL_MS`（`index.ts:93-116`）；默认仍 4s 轮询 | 可接受；若长期不用跨会话件可设 `PI_MAILBOX_POLL_MS=0` 或 `PI_MAILBOX_INJECT=off`；保留 enable 即用 | P2 |
| `pi-taskboard` / `pi-reload-queue` | 0.3.11 / 0.3.6 | `session_start` 自动 `setActiveTools` 加 `tool_search`（索引，不展开 schema）；7.1.0 审计标记 P2 | 加 opt-out env 开关即可（默认保持） | P2 |
| `pi-peer-agent` / `pi-web-search-local` / `context-meter` / `pi-session-integrity` / `pi-session-registry` / `pi-undo-stack` / `pi-auto-timer` / `pi-project-rules(config disabled)` | 当前安装版 | 提示词面已明显缩小（工具总 description 7,842 字符/26 工具）；无 ambient 消息注入或已默认关 | 保持；`pi-project-rules` 在 `~/.pi/agent/project-rules/config.json` enabled=false，**无需**再装/启用 | 保持 |
| 待转交的其他既有报告 | — | `~/pi-plugins/.pi/plans/{intrusion-audit-20261219,minimal-intrusion-audit-20261219,intrusion-sharing-split-audit-20261219}/evidence/`、`handoff-interference-20261219/REPORT.md` | 作为 plugin 侧唯一真源，本报告不重复全文；只跟踪 §4 仍未关闭项 | 转交 plugin 侧 |

---

## 5. 建议执行顺序（删除 / 精简 / 归档 / 转交）

### P0（今天内可 30 分钟做完）
1. **Config 漂移守门**：改 `pi-config-sync`（或加 `check-doctor` 节）拒绝非 `custom.ustc-pool/*` 的 `defaultProvider/defaultModel/subagents.defaultModel`；确认 `git -C ~/.pi/agent show HEAD:settings.json` 当前正确。（已执行：`pi-config-sync` 已加 allowlist 守门，见 §8）
2. **补一行硬规则**：全局 `AGENTS.md` 规则 20 末尾 + `.pi/AGENT-OPS.md` §1 表 + `memory/USER.md:17` 同步加「权限/交互终端缺口 = 立即停并上报，不得用旧镜像/旧报告命令绕过」。
3. **清理/冻结 next marker**：清空/归档 `~/.pi/agent/state/auto/next/` 现存 4 个 marker（或在 `handoff-watch` 侧暂停消费已过期项）；把 pi-auto marker 生命周期列为 plugin 侧 P0 修复。
4. **旧产物隔离**：`out/min-restore-20261119/` 改名/移 archive 并标 obsolete；`reports/mobian-phosh-rebuild-r140-20261219.md` §3 加「历史勿执行」围栏或移 archive；`phosh-mobian-return-prep` 表中旧 minbase 行改「禁止用」。

### P1（本轮或下一轮）
5. **规则/记忆去旧**：`rules/session-loop.md`（4 处默认值）、`AGENTS.md` 规则 15、`USER.md:13`、项目 AGENTS 角色卡模型规则；删/改后跑 `docs-health --brief` 与相关门。
6. **角色卡统一**：14 张删 `model:`；修 `uefi.md` name；合并 `doc-audit.md`；4 张零命中（doc-audit/el2-virt/github-facade/uefi）移 `_parked/` 并更新 ORCHESTRATION 表。
7. **技能瘦身**：6 个 >120 描述压短；~15–20 个低使用/跨项目技能加 `disable-model-invocation: true`；合并 `qualcomm-android-flashing`/`qualcomm-edl-flashing`；重新 `skills-index`；目标 skills 段 13.25 KB → ≤8 KB。
8. **插件未关闭项交办**：把 §4 的 next marker / brief-compose / auto_bg 800 尾 / script-exec-warn 降噪 / config-sync 守门 5 条投给对应 owner（已有 `handoff-interference` 报告可引用）。

### P2/P3（整理批次）
9. **旧报告归档**：Denial 线报告移 `archive/20261219-denial-line/`；`reports/README.md` 拆当前/归档；`.pi/plans/` 旧计划归档；PITFALLS README 索引压缩。
10. **本仓 write-guard 配置**：routine bash 重定向允许，保留高风险门，目标 25 会话告警 60 → <10。
11. **常驻层目标**：两份 AGENTS 10.9 KB + skills 13.25 KB → 合计 ≤14 KB（当前 24.1 KB）。

---

## 6. 复算命令（关键证据）

```bash
# 1) 模型漂移时间线
git -C ~/.pi/agent log -S'"defaultProvider": "deepseek"' --format='%h %ad %s' --date=iso -- settings.json
git -C ~/.pi/agent show d3cae48 -- settings.json
git -C ~/.pi/agent show 9883ca2 -- settings.json
python3 - <<'PY'
import json,glob,os,collections
files=sorted(glob.glob('/home/xuqianhui/y700-elden/.pi/sessions/*.jsonl'), key=os.path.getmtime)[-120:]
byday=collections.defaultdict(collections.Counter)
for f in files:
    for l in open(f):
        o=json.loads(l)
        if o.get('type')=='model_change':
            byday[os.path.basename(f)[:10]][f"{o.get('provider')}/{o.get('modelId')}"]+=1; break
for d in sorted(byday): print(d, dict(byday[d]))
PY

# 2) 本会话常驻提示词量
python3 - <<'PY'
import json
f='.pi/sessions/2026-12-19T09-59-56-754Z_8273d9c9-cea8-4a41-b395-05eb91579bc6.jsonl'
sys=[json.loads(l) for l in open(f) if json.loads(l).get('type')=='message']
sys=[o['message'] for o in sys if o['message'].get('role')=='system'][0]
for k,v in sys['sections'].items():
    if isinstance(v,str): print(k,len(v))
tools=sys['toolsAdded']; print('toolsAdded',len(tools),'desc_chars',sum(len(t.get('description','')) for t in tools))
PY

# 3) 过期 marker / 交接事故
ls -l ~/.pi/agent/state/auto/next/
cat ~/.pi/agent/state/auto/next/*.json | python3 -c "import sys,json; [print(json.loads(x) if False else '') for x in []]"
tail -5 ~/.pi/agent/state/auto/takeover/audit.log

# 4) 噪声计数（最近25会话）
python3 - <<'PY'
import glob,os,collections
fs=sorted(glob.glob('.pi/sessions/*.jsonl'), key=os.path.getmtime)[-25:]
c=collections.Counter()
for f in fs:
    d=open(f,errors='ignore').read()
    for k in ['write-guard','script-exec-warn','requires an interactive session','pi:restart:resume','ECONNREFUSED']:
        c[k]+=d.count(k)
print(c)
PY

# 5) 技能描述超限 / 角色卡 model 字段
python3 - <<'PY'
import glob,re
for f in glob.glob('/home/xuqianhui/.pi/agent/skills/*/*/SKILL.md'):
    t=open(f).read(); m=re.search(r'^description:\s*(.+)$',t,re.M)
    if m and len(m.group(1).strip())>120: print(len(m.group(1).strip()), m.group(1)[:60])
PY
grep -H '^model:' .pi/agents/*.md
```

## 7. 边界与未做项

- 本报告第一轮清理已执行（见 §8）；第三方项目（pi-plugins / cross-project-gate / pi-hub）的代码未改，已转达对应 owner。
- 旧项目/旧 memory 的全文审计未重做（12-11 已有 `2026-12-11-prompt-skill-audit`，本次只复核与本轮退化相关的条目）。
- 插件侧 P0 默认值已在 7.1.0/0.13.13 修复，本报告已按当前实装版本复核；`~/pi-plugins` 侧完整审计以那三份报告为准。
- 未登记 `reports/README.md`（该索引 247 KB，是否归档/重生留给后续整理批次）。

## 8. 本轮已执行（2026-12-19 18:2x 起）

| 类别 | 动作 | 落点/证据 |
|---|---|---|
| 归档 | Denial 线 **21 篇**报告移入 `archive/20261219-denial-line/`（附 README）；全仓引用同步改写；`reports/README.md` 重生（1701 篇） | `git status`、`reports-index.py --check` rc=0 |
| 事故防复发 | r140 报告 §3 标「历史·勿执行」；`phosh-mobian-return-prep` 旧 minbase 行标「⛔ 禁止作为当前基线/写盘镜像」（`out/min-restore-20261119` 是 doctor §29 活依赖，**未移动**） | 两个报告文件 |
| 规则 | 项目 `AGENTS.md` + `.pi/AGENT-OPS.md` §1 加「权限/交互终端缺口=人工门，不得绕过」；全局 `AGENTS.md` 规则 15（auto 默认关）/规则 20；`rules/session-loop.md` 4 处旧默认值；`memory/USER.md` 2 处冲突/绕过措辞 | 备份 `~/.pi/agent/backups/20261219-noise-cleanup/` |
| 角色卡 | 活跃卡 **14→0** 个手写 `model:`；4 张零命中卡（doc-audit/el2-virt/github-facade/uefi）移 `_parked/`（uefi name 改 `uefi`）；ORCHESTRATION 同步 | `.pi/agents/`、`.pi/agents/_parked/` |
| 技能 | 全局 **22 个**低使用技能 + 项目 **4 个**设备技能加 `disable-model-invocation: true`（仍可 `/skill:`/read）；4 个项目技能 description 压到 ≤66 字符；`SKILLS-INDEX.md` 重生（43 技能，23 个「自动=否」）；实测注入面 skills 段 **13,250 → 6,080 字符（47→21 条目，-54%）** | `~/.pi/agent/skills/`、`.pi/skills/` |
| 降噪 | y700 `.pi/write-guard.json`：bash 常规重定向/tee/sed 告警 `off`（保留 `dd_of`/`truncate` block 与 write/edit 门）；`PI_SCRIPT_EXEC_WARN=off` 写进 `~/.config/environment.d/20-pi-script-exec-warn.conf` 并 `set-environment`；`script-exec-warn.ts` 本地 symlink 已不在 `~/.pi/agent/extensions/` | `.pi/write-guard.json`、environment.d |
| 状态清理 | 2 个超过 8h 的 old next marker 移入 `~/.pi/agent/state/auto/next.archived-20261219/`（内容保留）；剩余 2 个为当日新 marker 留待各自 owner | `state/auto/next/` |
| 守门 | `~/.pi/agent/bin/pi-config-sync` 加模型 allowlist 守门（非 `custom.ustc-pool/*` 拒绝同步提交，`bash -n` 通过）；`versions/lane-scope.tsv` 登记 `.pi/write-guard.json` | 脚本/TSV |
| 转达 | pi-plugins / pi-hub 在线会话经 `mailbox-send` 投递；cross-project-gate 无在线会话时写入项目 `.pi/plans/` 转达件 | 见本轮回复 |
