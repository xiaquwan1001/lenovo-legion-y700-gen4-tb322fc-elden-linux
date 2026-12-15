## 7. 上游化任务（M 系列，用户 2026-10-04 定：日后可合并为主线）

> **范式（2026-12-08 迁；规格 = `.pi/plans/2026-12-08-上游化范式迁移.md` §1）**：本节 = **上游对象台账**，
> **一行 = 一个在飞/候选上游对象**（series 或单 patch）。旧的「用户需求 + 完成度分母」口径停用：行内叙事 ≤2 行（≈≤500 字符），
> 过程细节在 `patches/upstream/<dir>/README.md` + `reports/`，被截掉的正文逐字在 `TASKS/sessions/2026-12-08-UPSTREAM行内叙事下沉.md`（行内标 `⟪已下沉 §N⟫`）。
> **阶段词表（7 态）**：`缺口`（上游无对应能力）／`备料`（件或证据未齐）／`门禁`（件齐、过 `scripts/send-gate.sh check`）／`在飞`（已投、等评审或取件）／`等回复(ping 到期日)`（最后发言是我方、已定 ping 日）／`合入✅`（维护者树内容级可证）／`撤回❌`（我方撤回）。终态 `已裁` 只给「有用户/维护者裁决、不再推进」的结项行（含从未投递即关闭的件）；表内阶段格**只写状态词**，限定语写进同行其它格。
> **列口径**：`最新代次/日期` = 该行最新一次实投或裁决的代次与 UTC 日期；`静默天数` = 该日期 → `2026-12-08` 的天数，非在飞行写 `—`；`下一动作+到期日` 只写一个可执行动作与日界（`等回复` 行必须带 YYYY-MM-DD），无排期写「（未排期）」，不写过程叙事。
> **合入判定 = 本文件下方 ★「是否已合并」的三条限定（2026-11-18 定，逐字保留、不逐行重复）**：patchwork 不可信 ⇒ 只认**内容级**（mainline + **linux-next**）与**维护者树**取件这两路证据；三条限定原文见下方 ★ 行。

> **★★ 2026-12-01 起「内核补丁投递暂停」（父代理自裁，非用户指令；状态更新 2026-12-01；★2026-12-02 已撤销 —— 条件③ 已闭，见下）**：
> 12-02 三枚 binding 里 **0002 被 Luca Weiss 判 "all of these three claims are completely bogus… you run this on a completely different source tree"**、
> **0001 被 Konrad Dybcio 判 "this is slop"**、0004 是撞 Venkat v9 天前 v2 的**重复投递**（三封已分别 withdraw/认收/撤回，MID 3644649/3644770/3954490）。
> 根因 = 证据链自证（本地 payload 的 binding + 本地驱动当作上游）⇒ `PITFALLS #813`；「有没有人回」不能只看 patchwork comments ⇒ `PITFALLS #814`。
> **恢复条件（三条同时满足）**：
> - ✅ ① `scripts/patch-claim-check.sh` 落地（--patch/--grep/--self-test，实测对 0002 rc=1、对 0003 rc=0）；对 board-dts-conformance-20261201 系列全量实跑 rc=1（0002/0005 判红），单 0003 rc=0 —— 脚本本身就绪，该系列按判据仍**不得发**。
> - ✅ ② 校验已接进发送预检：`scripts/send-gate.sh check`（= 旧 `scripts/send-preflight.sh`，**旧入口，已由 send-gate.sh 取代**：apply/claim/checkpatch 三门 + 可选 rcpt 门，receipt 落 `reports/artifacts/send-gate/<dir>-<ts>.txt`，三态 rc 0/1/2；旧 receipt 目录 `reports/artifacts/send-preflight/` 只作历史）；receipt 强制被发信消费（缺件/超 24 h/含 FAIL ⇒ exit 1 拒发；模板 = `patches/upstream/SEND-TEMPLATE.sh`，**旧入口**，现为指针）。
> - ✅ ③ 机判已就位：`patch-claim-check.sh --consumer-property <prop> --consumer-compatible <compat>`（scoped=0 ⇒ FAIL；`--allow-no-consumer=<理由>` 降 warn 留痕；`--self-test` **12/12**）。**缺口 = `&label {}` 跨文件 override 未解析** ⇒ 通用属性（`*-supply`/`widgets`）scoped=0 时必须人工复核（`reports/patch-claim-consumers-20261201.md` §3）。0001 `vdda-supply` + `qcom,pcie-sm8550` 实测 **rc=1**，机器复现了 Konrad 的判决。
>   **★2026-12-02 缺口已闭**：真因是 include 闭包只走一跳（include 边按全路径记、队列第一跳后按 basename 走 ⇒ 第 2 跳断），两行修掉；另收紧「注释行不许当消费者」（否则 `widgets` 只在注释里出现也会判绿，附专用负例 case 12）。实测 `--self-test` **12/12 rc=0**、0001 仍 **rc=1**、0003 `--consumer-property widgets` 由 rc=1 → **rc=0**（5 个真消费者 idol347/wt86518/wt86528/l8910/wt88047）。残余（未闭、不影响已测案例）：`&{/path}` 形态（上游 5 处在用，均不带 `*-supply`/`widgets`）、`&label` 块内子节点里的属性、`.dts.S` 不做 scoped 扫描 —— 逐条在 `reports/patch-claim-override-20261202.md`。
> - ✅ ④（用户 2026-12-03 新增）发送前必须走 `scripts/send-gate.sh request` 并拿到 `scripts/send-gate.sh approve`（内容指纹一致；指纹含 `SEND.conf`，改收件面即 stale），否则 `send` 拒发（旧入口 `scripts/send-approval.sh --request/--approve` 已由 send-gate.sh 取代）；批准/校准落 `versions/send-approvals.tsv` / `versions/send-calibration.tsv`。
> - ➕ 风格门：`send-preflight`（旧入口名，现 = `scripts/send-gate.sh check`）已有 **G5 msg-style**（RED 判红、WARN 只记、`--allow-verbose=<理由>` 留痕降级），判据 = `.pi/skills/upstream-kernel-style/SKILL.md`。
> **现态（2026-12-02 更新）：①②③④ + 风格门**全部就绪 ⇒ **暂停令撤销**（它只挂在 ③ 上）。恢复后的投递口径回到用户令：**备料 + 门禁全绿（含 `send-gate.sh check` 的 G1–G6/G8）⇒ `scripts/send-gate.sh request` 呈摘要给用户 ⇒ 拿到 `approve`（内容指纹一致）才 `send`**；回信/issue 评论不受限。**未做的**：撤销后尚无任何一件按新链实际投过 ⇒ 首件必须由父代理逐条盯（含 `--only 42` FORCE 自检）。

> **★投递批次沿革（2026-10-31 / 11-02 / 11-04 三批）已下沉**：原文逐字在 `TASKS/sessions/2026-11-05-§7投递批次沿革-20261031至20261104.md`；逐封实发件在 `patches/upstream/*/sent/`，投递报告在 `reports/mail-send-*`。
> **★S2 证据链（抬 7.4 全套）**：`reports/lts-74-s2-20261210.md`（重放/冲突裁决/门读数）、`reports/iris-static-s274-20261211.md`（iris 0003 在 7.4 上的符号级等价判定）、`reports/iris-framemd5-s274-20261211.md`（硬解 vs 软解 90/90 实证）、`reports/camera-s274-20261211.md`（camss/传感器 probe 级抽检，出图未验）。
> **★S2（7.4-rc6）上机终读数 = `reports/s2-74-device-20261211.md`**：vk205（`06781135f` = `v7.4-base` + 16 枚 + 0017/0018）冷启进 boot_b，四判据 + GPU（`renderD128`/`Adreno (TM) 830`）+ iris framemd5 90/90 全绿；相机只到 probe。**抬基线的两类「上游形状变更跟随」已进永久本地台账**（`versions/kernel-local-ledger.tsv` §1b：a830 chip id 降级、板级 `&gpu` compatible 与 `&gpu_zap_shader` firmware-name）。
> **★分叉度量与基线对齐方案 = `reports/upstream-divergence-plan-20261210.md`**（7 提交 / 161 文件 / +15860−713；对 7.4-rc6 分档 D78 接触面 / C57 纯本地 / A26 上游无；阶段 S0 拆桶 → S1 吃 7.3.8 → S2 攻 7.4 → S3 7.5 清件 → S4 永久本地台账），逐件替代判定另见 `reports/upstream-replacement-inventory-20261211.md`。
> **★当前一页 = `reports/upstream-status-20261205.md`（2026-12-05，取代 `-20261125`/`-20261113`/`-20261105`/`-20261029`）**：真进 torvalds **0** / 进 linux-next **1 系列 3 枚（wl2868c）** / qcom `for-next` 已取 **3 件（M3-DTS 1/2+2/2、M10）** / 在飞 **8 系列** / patches **135 目录 198 枚**；口径教训三条见该页 §9。旧页（`-20261125`）降为沿革。
> **★「是否已合并」的三条限定（2026-11-18 定；数据 = `reports/主机侧-B17-20261117.md` §3/§4、`reports/mail-inbox-20261118.md`）**：① 可证的只有 `patchwork: 0 accepted / 0 commit_ref` 这一种形式（305/305 `commit_ref` 空），**不能**外推成「mainline/next 未合并」——维护者直接取件合入而不回信是盲区（本期已用 mainline+next 内容级判定补上，结论仍 0）；② `state`/`tags` 字段不可靠（`state` 会把在审件标 `handled-elsewhere`、`tags` 恒空，R-b 只在 patch 正文里）；③ 判 next 必须取 `next-20261117` 及其后（今日 6 系列 05:20Z 发送晚于 `next-20261116` 快照）。
> 📦 已下沉（2026-12-01）：原文 1 行（2,713 B）= `TASKS/sessions/2026-12-01-文档精简三段下沉.md` §3。
> **★⚠ 2026-11-21 实发反例（推翻上面的默认读法）**：`wl2868c v12` 的 arm-msm 副本 `14991614/14991615` **今天仍是 `state=new` / `commit_ref=None`**，而它**已被 Mark Brown 合入 `regulator.git for-7.5`**（`84e67d2ee13f` binding + `602f57223457` driver，均 `Author: Qianhui Xu`；合入提交 `0216753490ff`，已在 linux-next `master`）⇒ **「只查一个 project（arm-msm）就把结论定死」会漏真相**；判合并必须查「维护者自己的树」或 linux-next 内容级，且 `commit_ref` 空不构成任何证据。
> **★历次日期增量（2026-11-20 → 11-21，7 块：patchwork 现查 / dwc3 v10→v11 / wl2868c 进树里程碑 / 发行版评估与首件 MR / 6.18 LTS 可落性）已下沉**：逐字原文在 `TASKS/sessions/2026-11-26-§7增量块下沉.md`；当前状态一律读 `reports/upstream-status-20261125.md` + `TASKS/dim/D2.md`（不被旧块覆盖）。
> **★历次 §7 增量叙事（11-21 → 11-26，2 块）已下沉**：逐字原文在 `TASKS/sessions/2026-11-27-§7§5增量叙事下沉.md`；当前状态只读 `reports/upstream-status-20261125.md` + `TASKS/dim/D2.md`（不被旧块覆盖）。
> **2026-11-29 第五窗口增量 = `reports/comms-track-20261129-e.md`**（12 条 lore 线程现查 + GNOME/GitHub 8 对象；两条基线勘误 = guidog 三封已回、camss v2 有 Loic 11-02 回帖）。
> **D10 通信每轮快照 = `reports/comms-track-20261128-d.md`**（2026-11-28 第二窗口：新信 6 封/人类 1 封 = Pengyu Luo 回 v8「可用其工作、不要 Co-developed-by」；phoc **!829** 0 note 0 reviewer、CI 绿；11 条在飞系列 1 条人类回复）。首扫（outlook 通道接入 + 11-24 Akinola 定性）= `reports/comms-track-20261128-c.md`（2026-11-28：outlook 三箱 39 封全量分类 + 11-24 Akinola 营销信精读 + USTC 在飞 9 系列零回复 + 用户态 5 对象状态）。
> **外部动向快照 = `reports/upstream-watch-20261113.md`**（2026-11-13：patchwork 线程 12 条 + 待观察 8 条 + 外部仓库 9 条，每条带 URL；lore 全站被 Anubis 反爬拦截，故改用 patchwork REST 取同源数据）。
> **★历次邮件增量（2026-11-07 → 11-14，5 块：11-08 sashiko 10 条 / mdss v5 回信 / 11-12 reviewer tag 3 个 / 11-11 wl2868c v10 已投 / 11-07 未答项现查）已下沉**：逐字原文在 `TASKS/sessions/2026-11-19-§7头增量块下沉.md`；当时结论均由 `reports/mail-triage-*.md`、`reports/upstream-status-20261113.md`、`patches/upstream/*/SENT.md` 覆盖。
> **归档复核口径（2026-11-04 起）**：lore `/<list>/<mid>/raw` 返 Anubis 挑战页（HTTP 200 但非原文）⇒ **不得**用 `/raw 200` 当作档证据；一律 **patchwork API** + 按 MID 取 lore `/T/` 线程页，且「N/N 命中」口径 = 「非 cover N/N」。

> ⟪已下沉：TASKS/sessions/2026-12-06-§7增量叙事下沉.md⟫

> ⟪已下沉：TASKS/sessions/2026-12-06-§7增量叙事下沉.md⟫

> ⟪已下沉：TASKS/sessions/2026-12-06-§7增量叙事下沉.md⟫

> ⟪已下沉：TASKS/sessions/2026-12-06-§7增量叙事下沉.md⟫

> ⟪已下沉：TASKS/sessions/2026-12-06-§7增量叙事下沉.md⟫

> ⟪已下沉：`TASKS/sessions/2026-12-07-§7历史指针行下沉-d.md` §1（D10 窗口留档（2026-11-27 两窗））⟫
> ⟪已下沉：`TASKS/sessions/2026-12-07-§7历史指针行下沉-d.md` §2（kaanapali TNOC 停手留档（2026-11-27））⟫
> ⟪已下沉：`TASKS/sessions/2026-12-07-§7历史指针行下沉-d.md` §3（T82 binding 三件处置（2026-12-01/02））⟫
> **★2026-12-03 Mark Brown 对 `widgets` 措辞的硬要求（重做时的约束，不是新待办）**：他 `2026-12-02T17:52:28Z`（INBOX UID `1723412689`，`Re: [PATCH] dt-bindings: sound: qcom,sm8250: document widgets`，`In-Reply-To: <20261202003154.1321334-1>`）指「If you do end up redoing this note that there's a description of this property in **audio-graph.yaml** that should be used.」
> ⇒ **硬要求 = 重做 `widgets` binding 时沿用 `audio-graph.yaml` 已有的那份 description 措辞，不自撰**（适用面 = 板系列 `sm8750-sndcard` 携带的 binding 枚，与已投的单枚重做均适用）；措辞现文与逐字引法见 `patches/upstream/sm8250-widgets-20261202/README.md` §6。**不需回信**（该补丁已按 Srini NAK 撤回，`15:18:39Z` 回信在 Sent Items `1723786607`）。来源 = `reports/d10-monitor-20261203-b.md` §②/§④。
>
> ⟪已下沉：`TASKS/sessions/2026-12-07-§7历史指针行下沉-d.md` §4（M 系列对 mainline 现查（2026-11-29））⟫
> ⟪已下沉：`TASKS/sessions/2026-12-07-§7历史指针行下沉-d.md` §5（v4l2-compliance 3 贴残项核定（2026-11-28））⟫
> **★2026-10-04 上游 payload 初审（只审不改，125 改 + 11 新文件 ≈12.4k 行）** ⟪已下沉：`TASKS/sessions/2026-11-28-TASKS-5-7-叙事下沉.md` §1⟫
> **上游化规则/违例清单/下游隔离清单 = `reports/upstream-policy-20261013.md`**；M3 分片与验收口径 = `reports/m3-series-plan-20261013.md`（三问门 + 强制框架表 + Q3 违例 + 薄下游层预算）；本节维护 M1–M9 状态（**各 M 行内文即权威**；逐系列状态 / 我方欠的动作 / 工具事实 = `reports/upstream-status-20261205.md`（★指针见本文件 §7 前那行）。`archive/topics/upstream/upstream-status-20261027.md` 是 10-27 快照、**已过期**，其 M4「未投」与 M8「等回包」均已被 10-28/10-29 动作推翻）。**M6/M7 = 把 Q28/Q24 按上游标准重新定义后的立项（分层、判据、动作）见 `reports/upstream-q24-q28-standard-20261015.md`（2026-10-15）。**
> **投递口径（★2026-11-27 再放宽：默认一律允许 + 发完报备；★2026-12-12 入口统一）**：**新件投递的唯一入口 = `scripts/send-gate.sh`** —— `--series patches/upstream/<dir>` 定位系列（规格 `<dir>/SEND.conf`），命令序 = `check`（跑全门、写 receipt `reports/artifacts/send-gate/<dir>-<ts>.txt`、不联网）→ `request` → `approve`（用户批）→ `status`（须 `approved` 且指纹一致）→ `send`（`send` 硬序死链，无 force 开关；`send --dry-run` 只跑三闸 + `git send-email --dry-run`，不写台账不发信）。**旧入口 `scripts/send-preflight.sh` / `scripts/send-approval.sh` / `patches/upstream/SEND-TEMPLATE.sh` 已由 send-gate.sh 取代**，仅留 wrapper 兼容老命令。**用户 2026-11-27 裁决「外发默认一律允许，完成后报备」**——内核邮件系列 / GitHub issue / GitLab MR 一律按「备料 + 门禁全绿 ⇒ 直接发 ⇒ 同轮把 MID/链接 + 原始日志 + lore/patchwork 复核写进 SENT.md/报告」执行；三件前提（AI 披露 / 每论断可复现证据 / 逐条回应 review）不变。前史：2026-11-26「去重待办全部放行」→ 2026-10-19 逐案放开 → 2026-10-13 冻结。前史：2026-10-13「全面投递冻结」→ 2026-10-19 起逐案放开（M6 L1 → M8 RFC → M9 → M3-1 v4 → M4-1）。历史页 = `archive/topics/upstream/upstream-status-20261026.md`、`-20261027.md`（`reports/upstream-status-20261113.md` 及更早均降为历史快照）。投递口径的历史页 = `archive/topics/upstream/upstream-status-20261026.md`、`-20261027.md`（`-20261105`/`-20261029`/`-20261026`/`-20261027` 均降为历史快照；旧冻结文与「唯一例外 = M3-1」已作废）。


| 对象 | 阶段 | 最新代次/日期 | 静默天数 | 下一动作+到期日 | 证据目录 |
|---|---|---|---|---|---|
| **M1** 干净上游资产树（upstream tip + payload 重放）—— MIGRATION-LOST(2026-10-17)，不再恢复；方法学已转技能 `kernel-downstream-replay` | 已裁 | 树 2026-10-11（干净构建通过） | — | 无（树路径已失效，不回填）。⟪已下沉 §1⟫ | `reports/m1-clean-tree-20261011.md`、`.pi/plans/2026-10-10-M1-资产树清单.md`、审查档案 §4 |
| **M2** 首发小系列：A2 battmgr v3 ＋ P3 DPU gamma LUT ＋ M1-U6 pas DTB-fw；**P3 已于 2026-12-06 取件（`msm-next` `85ed774d`）⇒ ping-02 撤销** | 等回复 | A2 v3 2026-11-29T09:19Z；P3 Applied 2026-12-06；U6 2026-10-27T13:29Z（12-04 已撤回） | A2 8.2 d（基线 12-07T15:00Z） | A2 到期 **2026-12-19**（`out/mail-20261209/CALENDAR.tsv`）：只发第二封 ping、不重投/rebase；U6 不补 | `reports/m-series-pickup-sweep-20261212.md`、`patches/upstream/battmgr-sdp-20261129-v17/`、`patches/upstream/m1-pas-dtbfw-20261027/`、`reports/battmgr-v17-send-20261129.md`、`TASKS/dim/D2.md` |
| **M3** 板支持系列 dwc3 v17（DTS+binding 随行） | 在飞 | v17 2026-11-30T01:26Z（4 封 250，cover `<20261130012603.189458-1>`） | 7.56（12-07 现查） | 末封 = **sashiko 机器人**（2026-11-30T01:35Z）⇒ 原「最后发言我方」的定性**作废**；按 12-06 口径仍可议一封 ping（先过三道核对，已进 H16 日历），不重投 —— ping 已排 2026-12-16（`out/mail-20261209/CALENDAR.tsv`，ping-04）。⟪已下沉 §3⟫ | `patches/upstream/dwc3-v17-20261130/SENT.md`、`reports/m3-series-plan-20261013.md`、`TASKS/dim/D2.md` |
| **M3-DTS** elden 板 DTS；**2026-12-11 内容级复核**：板 DTS + binding 已在 Bjorn `qcom-arm64-for-7.5-2`；**v13（`&iris status=okay`）照投 12-21**：上游无 `&iris`、pre-image 逐字节同（零 rebase，#908） | 合入✅ | 2026-12-11（取件回执 2026-12-04T23:36Z） | — | 12-21 当日 `send-gate.sh check --series patches/upstream/elden-dts-v13-20261209 --base ca0eb21c2777` → `request` → `approve` → `send` 实发 v13；判据 = `reports/m3-dts-merged-check-r79-20261211.md` | `reports/m3-dts-merged-check-r79-20261211.md`、`archive/topics/patches-upstream/elden-dts-v10-20261126/`、`reports/dts-v9-prep-20261126.md`、`TASKS/dim/D2.md`、`TASKS/next/T7.md` |
| **M3-6** WCN7861（Bluetooth）板支持分片 6；**2026-11-29 用户裁决：关闭、不投递**，重开三条件见下沉档 | 已裁 | —（从未投递，无 SENT） | — | 无（两枚备料 rebase 成本 ≈0 留作素材）。⟪已下沉 §5⟫ | `reports/m3-series-plan-20261013.md`、`reports/upstream-m-series-advance-20261129.md` §5、`TASKS/GAPS.md` Q34 |
| **WCN7861 BT binding v5**（source v4 follow-up / H19；`qcom,wcn7850-bt.yaml` fallback pair + `firmware-name` minItems 2） | 在飞 | v5 2026-12-15T00:43:21Z（1 封 `Result: 250`，MID `<20261215004321.1557673-1-xiaqinghuan@mail.ustc.edu.cn>`，lore 在档） | 0 | reply-luiz 线程回信排 2026-12-16（B26，narrow Cc）；等 Luiz/Marcel 评审 | `patches/upstream/wcn7861-bt-v5-20261208/{SENT.md,reply-luiz.txt}`、`reports/wcn7861-bt-v5-prep-20261208.md`、`TASKS/HUMAN.md` H19 |
| **M4** 大件立项：M4-a aw86927 触觉 / M4-b ath12k PEACH / M4-c camss CSID（两件分别计静默） | 等回复 | aw86927 v4 2026-11-24；camss series 1197609 v2 2026-10-31T04:11:54 | aw86927 v5 已投 12-08T00:39Z（7/7 `Result: 250`）；camss 4.02 d | **aw86927**：v5 已发 ⇒ 等 Dmitry；线程已有测试者实质回复（Joonhoe/Zeknes，台账 `B12` 同口径）⇒ 回帖走 `B15`（最早 2026-12-09T00:00Z）。**camss**：触发按「Loic 是否回」定（不按天数，2026-12-08 r59 口径）⇒ **ping-03 已发 12-14T00:44Z**（7 收件人/250；`out/mail-20261209/sent/`）⟪已下沉 §6⟫ | `patches/upstream/m4-camss-v2-20261031/`、`patches/upstream/aw86927-v4-prep-20261124/`、`reports/m4-camss-project-20261013.md`、`reports/dup-check-20261125.md` |
| **M4-a′** aw88461 followup：11 枚 12-11 实发；**12-12 H45 已裁「并入」**：回信已发（00:37:30Z，账 `out/mail-r82/SENT.md`），12-13 单枚撤销、折进 **v2（≥12-20）** | 备料 | **v2 已出件**（2026-12-12：cover+11 枚，12 门复跑绿、上机回归 PASS；`README.md` §2/§4.1） | **2026-12-20 当日**：`scripts/send-gate.sh check --series patches/upstream/aw88461-v2-20261220`（频门内建，族名由 `SEND.conf` 的 `SERIES_NAME` 定）→ `request` → `approve` → `send` | 当日三闸 → 批 → 实发 | `patches/upstream/aw88461-v2-20261220/{PLAN.md,parts/}`、`reports/aw88461-marco-review-r82-20261212.md`、`out/mail-r82/SENT.md`、`reports/aw88461-h45-exec-r84-20261212.md` |
| **M5** C2 dm-default-key 剥离 → 持久根 out-of-tree patchset（立项完成 2026-10-13：**能力用上游 `dm-inlinecrypt`**、patchset 封存） | 已裁 | 2026-10-13 | — | 无（上游包内无 Android vendor ABI；树内死代码、剥离零运行时风险）。⟪已下沉 §7⟫ | 同上 §1-C、`TASKS/sessions/2026-11-06-TASKS行654-M5.md` |
| **M6** Q28：B5 DSI per-SoC cfg 重构（含 E1b 1 行）；维护者已给 R-b（`2026-11-27T20:26:47Z`，Dmitry）—— **已取件**：`msm-next` `ad98aa1f1119e3`（Dmitry committed 2026-12-06T11:50Z，diff 与 v3 逐字同） | 合入✅ | v3 2026-11-26；Applied 2026-12-06 | — | 无（**ping-06 2026-12-12 已撤销**，不再追）；复核命令 = `reports/m6-merged-check-20261212.md` §2。⟪已下沉 §8⟫ | `reports/m6-merged-check-20261212.md`、`patches/upstream/m6-dsi-phy-v3-20261126/`、`reports/b5-dsi-resoc-20261013.md`、`TASKS/dim/D2.md` |
| **M7** Q24 上游协作 + 外部测量（2026-10-23 结论：**不需要我方补丁**，根因 = 上游 `rpmhpd: Skip retention by default`） | 已裁 | 2026-10-23 | — | 无（可选非阻塞：把 `debugfs/cmd-db` retention dump + `vk149` 对照作数据回 Konrad/Taniya）。⟪已下沉 §9⟫ | `archive/topics/UPSTREAM-REPORT-cambist-q24-v3-2026-10-12.md`、`reports/upstream-q24-q28-standard-20261015.md`、`reports/q24-{mech,r9,noc}-20261012.md` |
| **M8** Q28 显示初始化：mdss reset 形状（dispcc probe 复位 MDSS 块） | **在飞** | v7 **2026-12-12T04:58:29Z 误实发**（4 封；内容 = 仓内 v7；事故见 `reports/incident-accidental-m8-send-20261212.md`） | — | 原 12-23 发送取消；H47 已裁不发更正；**v8 内容已定（r92）**：sashiko 两条 [Low] 成立 ⇒ `resets` 放宽下移到 `qcom,sm8750-mdss.yaml`（`minItems/maxItems: 2`）、`mdss-common.yaml` 回上游零 diff，diff 与门 = `reports/m8-v8-decision-r92-20261213.md`；本轮不出件 | `patches/upstream/m8-mdss-v6-20261220/`、`reports/m8-v8-decision-r92-20261213.md`、`reports/incident-accidental-m8-send-20261212.md` |
| **M9** kexec：irqchip/gic-v3-its 认领继承的 LPI 表（DT）；2026-10-26 Marc Zyngier 否方案 | 撤回❌ | v1 2026-10-24T07:58Z | — | 无（不发 v2、不重做内核代领路径；长期归位见 M9-收口）。⟪已下沉 §11⟫ | `patches/upstream/m-gic-its-claim-20261024/README.md`、`reports/kexec-target-boots-20261024.md`、`TASKS/sessions/2026-10-24-kexec-its-lpi-claim.md` |
| **M10** SM8750 ADSP fastrpc `qcom,non-secure-domain`（Applied `6b032524be16`，Bjorn Andersson，linux-arm-msm for-next） | 合入✅ | v3 2026-11-11；Applied 2026-12-05 | — | 无（结项，无需再 ping）。⟪已下沉 §12⟫ | `patches/upstream/sm8750-adsp-nonsecure-20261107/`、`out/mail-20261107/send-adsp-nonsecure.log`、`DEVICE/README.md` §1.1 |
| **M11** pstore/ram：跳过与 initrd 重叠的 zone | 等回复 | v1 2026-11-16T04:00:49Z；ping 2026-11-25T09:07Z | 13 | 12-14 复审 v1（满 4 周）；12-17 按 CALENDAR 发 ping（`linux-fsdevel` 已 confirmed）—— 到期 2026-12-17。⟪已下沉 §13⟫ | `patches/upstream/pstore-ram-initrd-overlap-20261116/`、`reports/uefi-grub-initrd-rootcause-20261115.md`、`reports/m11-pstore-state-probe-20261201.md` |
| **M12** USB 充电控制链（SDP ≥500 mA / ICL 可写）；2026-11-25 结项：**已被上游 `be5e7367bceb` 覆盖，不投** | 已裁 | 2026-11-25 | — | 无（只留本地 backport 参考；日常线本就带可写 ICL，先上机验一次写）。⟪已下沉 §14⟫ | `patches/upstream/charger-icl-20261125/README.md`、`reports/usb-charging-sdp-limit-20261125.md`、`reports/m12-upstream-test-20261125.md`、`reports/m12-daily-already-writable-20261125.md` |
| **M9-收口** M9 撤回收口（Marc 三点原文 + 长期归位）；已撤回 2026-10-26，回信已投并 Sent Items 回读 | 撤回❌ | 2026-10-26T11:41Z | — | 无（kexec 后 LPI 若真需要修在 loader 侧，内核侧不再动）。⟪已下沉 §15⟫ | `out/mail-20261026/re-m9-withdraw.txt`、`archive/topics/upstream/upstream-status-20261026.md` §4 |
| **ASoC: qcom: qdsp6: q6apm 检查命令返回值**（源 r80 lane A） | 备料 | 2026-12-11（L0 补做，1 patch 15+/4−，基线 `v7.4-base`）；**投递面齐**：`BASELINE.tsv` + `SEND.sh`（三道硬门内建），preflight **G1–G6 绿 / G8 红（12-11 键满）** | — | **排 2026-12-22（UTC）独占日**（12-12..12-21 每天被既有件撞 `linux-kernel@`/`kernel.org`；12-20 留给 aw88461 0011/0012）；当日六步 = `reports/q6apm-send-prep-r81-20261211.md` §5 + `TASKS/HUMAN.md` H44（一句「可以发」）；退役条件 = 上游收下并抬基线 | `patches/upstream/r80-q6apm-check-20261211/{README.md,GATES.md,BASELINE.tsv,SEND.sh}`、`reports/q6apm-send-prep-r81-20261211.md` |
| **arm64: dts: qcom: sm8750 APSS watchdog（+binding）**（源 D19） | 备料 | 备料 2026-11-26（B5 静态复核，基址 0x16410000 中等偏强） | — | 备料待上机只读 devmem 守门，随后按 §7 投 ——（未排期） | `patches/local/apss-wdt-20261125/`、`reports/b5-apss-wdt-static-review-20261126.md`、`TASKS/dim/D19.md` |
| **droidloom: 上游缺陷/分叉对照 + 下游补丁对账（v0.1.0-61/-64）**（源 D24、T110） | 在飞 | 22 行分流台账（-61/-63）；#106 回帖 2026-12-06T12:15Z；**上游已发 v0.1.0-64（2026-12-10T01:23Z）**，#79 closed 12-04 | 5 | **触发已成立 ⇒ 评 64**：T110 #8/#9 判据重跑 + #112 base 复核 ——（未排期） | `TASKS/dim/D24.md`、`TASKS/next/T110.md`、`reports/project-track-r80-20261211.md` |
| **phosh: app-grid 长按菜单暴露 force-adaptive（MR !2013）**（源 D25） | 撤回❌ | !2013 **closed 2026-11-30**（guidog 判转 p-m-s） | — | p-m-s 新提案（未排期）；原 MR 不再跟 | `patches-userland/phosh-appmenu-20261130/`、`out/gl-20261130/SENT.md`、`TASKS/dim/D25.md` |
| **phoc: zwp_input_popup_surface 实现（P2）**（源 T28） | 备料 | P2 件 2026-11-29（2 补丁 +469/+79，未投）；trixie 预检 2026-12-10 | — | 上机试（必须私有 bundle + wrapper 形态；补丁无需再改），上机后按 §7 投 ——（未排期） | `reports/phoc-p2-trixie-precheck-r72-20261210.md`、`reports/phoc-ime-popup-mr-20261129.md`、`TASKS/next/T28.md` |
| **phoc #436 / !830（input-method activate-on-tap）**（源 T114） | 撤回❌ | #436 我方 2026-12-11 认账 closed；!830 guidog 2026-12-10 closed | — | 无外发；**新前门禁 = 投 phosh 系前必须在 stock Phosh 复现**（guidog 判词） | `out/gitlab-r79/SENT.md`、`reports/mail-triage-20261211-d.md` |
| **gmobile !131 评审跟进**（源 T29） | 合入✅ | **!131 merged 2026-11-30**（= 上游 HEAD `1ef79d06`） | — | 等 0.7.6 发版 + Debian 跟进后撤本机面板件；U2 已撤回、U6b DO NOT SEND | `reports/phosh-u1-u6-drafts-20261129.md`、`reports/t29-u3u4-pending-accept-20261130.md`、`TASKS/next/T29.md` |
| **phoc: edge-swipe-back 手势（PhocGestureSwipe，phoc #125）**（源 T35、D13） | 在飞 | MR Draft 2026-11-28（note 2948914；维护者否「先交手势 MR」顺序） | 10 | 等协议层结论后再交（#125 维护者回复）——（未排期） | `patches/phoc-edge-swipe-20261128/`、`reports/d13-gesture-leniency-20261128.md`、`TASKS/dim/D13.md`、`TASKS/next/T35.md` |
| **Mobian qcom-linux sm8750 支持（issue #61 + MR；LTS 7.2 重放件）**（源 T41、T67） | 在飞 | issue #61 2026-11-29；fork 分支 2026-11-30 已推（MR 未投）；我方 12-03 改描述、12-07 追问基座版本 | 4 | 等维护者答分支名/payload 形态后开 MR ——（未排期） | `reports/mobian-issue-20261129.md`、`patches/distro/mobian-20261129-lts/`、`TASKS/next/T41.md`、`TASKS/next/T67.md` |
| **droidloom #79 旋转后合成空间不跟随**（源 T73） | 合入✅ | #79 **closed 2026-12-04**（我方回帖后关闭；主因判给 phoc 侧） | — | 无（留档；release 61 已不复现） | `reports/droidloom-7479-device-20261204.md`、`TASKS/next/T73.md` |
| **wayland-protocols #343 / wp_navigation_intent_v1（xdg-nav）**（源 T74、T85） | 在飞 | note 3818229 2026-11-30；interface XML RFC 草案 2026-12-01 | 7 | 等对方 ack；我方下一步 = 提交 interface XML RFC ——（未排期） | `reports/wayland-protocols-issue-20261129.md`、`reports/t85-xdg-nav-rfc-20261201.md`、`TASKS/next/T74.md`、`TASKS/next/T85.md` |
| **phosh!2005 / stevia!344 / p-m-s#143 评审回应**（源 T79） | 在飞 | !2005 回帖 note 2952911 2026-12-01T10:09Z | 7 | 等维护者回应；stevia!344 已 closed 搬 #127 ——（未排期） | `reports/phosh2005-review-reply-20261201.md`、`out/mail-20261201/`、`TASKS/next/T79.md` |
| **board-dts-conformance 系列（含 6 枚 examples）**（源 T82） | 在飞 | 3 枚 binding 2026-12-02 实发（2 被拒）；examples 备料 2026-12-05 | 6 | 余件（fix-dts + examples）按 §7 逐次批准 ——（未排期） | `reports/driver-dt-upstream-conformance-20261201.md`、`reports/t82-binding-batch-r24-20261205.md`、`TASKS/next/T82.md` |
| **phosh: 旋转意图建议按钮（MR !2018）**（源 T84） | 在飞 | MR !2018 + #1165 note 2959024 2026-12-07 | 1 | 等 guidog 评审 + pipeline 1160454 跟读 ——（未排期） | `reports/t84-phosh-mr-2018-20261207.md`、`out/gitlab-20261207/SENT.md`、`TASKS/next/T84.md` |
| **nt36536 触屏驱动 v6**（源 T86） | 在飞 | v5 2026-12-02T09:10Z（7/7 250）；v6 备件 2026-12-03 未发 | 6 | v6 属措辞噪声先不发；余 = 真手指 evtest（H5）——（未排期） | `patches/upstream/nt36536-ts-20261201/`、`reports/t86-nt36536-v3-20261203.md`、`TASKS/next/T86.md` |
| **mesa: turnip device table 补 0x44050001**（源 T89） | 备料 | 1 行本地补丁 2026-12-02（未投，受发信政策限制） | — | 发信政策解除后按 §7 投 ——（未排期） | `TASKS/next/T89.md` |
| **stevia!348 / phosh#1329 等回复**（源 T95） | 在飞 | **!348 merged 2026-12-04T07:46Z**（marge）；#1329 末条我方 2026-12-02T10:54Z | 9 | 无待投内容（#1329 更正已裁不发），等维护者 ——（未排期） | `out/gitlab-20261203/1329-NOT-TO-SEND.md`、`TASKS/next/T95.md` |
| **ATL 上游 issue/MR（native runtime 决策余项）**（源 T105） | 缺口 | —（未投；T105 2026-12-07 结项） | — | 8 条先决决策余 6 条 + 上游 issue/MR（需批准）——（未排期） | `TASKS/next/T105.md`、`reports/atl-p0-e2e-r47-20261207.md` |
| **ATL: libopensles-standalone 打包/分发 upstream**（源 T107） | 备料 | 2026-12-06（上游已有现成库，立项前提要重估） | — | 重估立项前提；issue/MR 需 §7 批准 ——（未排期） | `reports/atl-opensles-standalone-20261205.md`、`reports/atl-opensles-real-r27-20261206.md`、`TASKS/next/T107.md` |
| **ATL patches-userland/atl-* 回流台账**（源 T109） | 在飞 | 台账 11 行；**!368/!369 2026-12-06 实发**，!368 评审往返（Mis012 12-07 / 我方 12-08 回），!369 零人类评论 | 3 | 等 !368 维护者结论；要改按 review-chain 出改版 ——（未排期） | `TASKS/next/T109.md`、`patches-userland/atl-*/README.md` |
| **stevia: completer 注册表 / pipe 协议（#28/#57）**（源 D18 词库引擎片） | 备料 | 现状账 + 草案 U3 2026-11-30 | — | 给 #57 提 MR 或评论（草案 U3 已出）——（未排期） | `reports/d18-upstream-eval-20261130.md` §1.3/§2.3、`TASKS/dim/D18.md` |
| **stevia: 功能键进 layout（#96/#62；原 layout/0006 修 #127）**（源 D18 自定义功能键片） | 备料 | 两枚补丁 + 草案 2026-11-30；**#127 已 closed（12-02）⇒「修 #127」落点消失** | — | 先问 #96 再定 layout/0006 是否仍有独立价值 ——（未排期） | `patches-userland/stevia-059-20261129/layout/`、`reports/d18-upstream-eval-20261130.md` §1.4、`TASKS/dim/D18.md` |
| **桌面栈基线对齐发行版：P4 补丁分流 / P5 上游动作**（源 T88） | 备料 | 54 行分流台账 2026-12-02；P5 全部顺延 | — | P5 13 件 resend 等「发信冻结」解除；本地 11 件重打成 deb/divert ——（未排期） | `reports/desktop-patch-repartition-20261202.md`、`out/patch-repartition/desktop-stack.tsv`、`TASKS/next/T88.md` |

> **⛔ 2026-11-25 重复性核查：`camss csiphy 2.4.0 v2` 不再作独立系列** —— 上游 `[PATCH v7 06/23] phy: qcom-mipi-csi2: Add SM8750 support`（Wenmeng Liu / From Hangxiang Ma，2026-11-14）把 `qcom,sm8750-csi2-phy` 映射到 **`mipi_csi2_dphy_3nm_kaanapali`（2.3.0 表）**，并已拿 **`Reviewed-by: Bryan O'Donoghue`（2026-11-20）**；Bryan 对我方 2026-11-15 RFC 的原话就是「align your work with the on-list stuff」⇒ 我方 binding 枚作废，只剩**13 条值差 / 净行为 4 条 0x0000 写**可作 1 枚 delta（等 v7 进树后投给 Bryan）。（`reports/dup-check-20261125.md`；`patches/upstream/camss-csiphy-24-v2-20261117/` 降级为 delta 素材）🟢 **M4-1（bindings）已投递并归档（2026-10-27，用户解冻投递）** —— 两线程：① **media 2 枚**（`gt9764` VCM + `s5kjns` 传感器，`[PATCH 0/2]`， ⟪全文见 `TASKS/sessions/2026-11-03-TASKS行694-M4.md`⟫ |csid` 0 条、BUG/WARN 0），但 sashiko #4「多 RDI 累积位」**未被判别**；② 对照上游 **v6**（8/8 取到）与 **v23 Kaanapali**（10-28）： ⟪全文见 `TASKS/sessions/2026-11-03-TASKS行694-M4.md`⟫ | M1 | 各成多轮 review 工程 | `reports/m4-camss-project-20261013.md`、`reports/m3-6-wireless-slice-20261013.md` | ⟪全文见 `TASKS/sessions/2026-11-25-§7M4增量叙事下沉.md`⟫


> ⟪已下沉：TASKS/sessions/2026-12-06-§7增量叙事下沉.md⟫

> ⟪已下沉：TASKS/sessions/2026-12-06-§7增量叙事下沉.md⟫

> ⟪已下沉：TASKS/sessions/2026-12-06-§7增量叙事下沉.md⟫

### 缺口台账与口径更正（2026-11-29 lane E 审计新增）
| 对象 | 阶段 | 最新代次/日期 | 静默天数 | 下一动作+到期日 | 证据目录 |
|---|---|---|---|---|---|
| **G-E1** `awinic,aw88461` 智能功放（本板扬声器 PA） | **✅ 已合入（2026-12-08 现查）** | v3 两枚 patchwork **`accepted`**（`15040458`=1/2 binding、`15040459`=2/2 codec，series 1227661）；Mark Brown 已取件进 **`broonie/sound for-7.5`**（`2f1e8c7f7cd3` + `e316e097ee60`） | 7 | **12-09 复查撤销、不再 ping**；后续只在 7.5 合入 mainline 后登记「已到上游」。⟪已下沉 §16⟫ | `reports/aw88461-sashiko-review-20261201.md`、`reports/aw88461-upstream-prep-20261201.md`、`reports/comm-lane-r53-20261208.md` |

> **2026-12-10 第七十二轮**：Marco Giunta 三封评审的 11 组判词完成（两条真 bug 成立、binding 四条成立、可读性整批成立；地址白名单无出处直接删；DAPM-vs-trigger work item 需上机证据）⇒ **10 枚增量补丁 + 3 封回信**备料在 `patches/upstream/aw88461-followup-20261210/`（checkpatch 10/10 0E/0W、`W=1` 编译 0 告警、`dt_binding_check` rc=0、`dt-validate` 4→0、msg-style 提交与回信全 GREEN），**零外发**。发前待：真机播放回归（超时改 20 ms/5 ms）+ DAPM 起机结论 + L0 复核。读数 `reports/aw88461-marco-triage-r72-20261210.md`。
> **2026-12-11 第七十五轮（DAPM 起机结论已关）**：八项对表 + 本板播放回归 ⇒ **等价、无需增量拆分**：上游 8b9cb258abf6 在 PLL lock 轮询处切；我们整段 start 在 work item、`running` 只由 trigger 置位，lock 轮询同样不早于 trigger。实测存在 `PREPARED`（DAPM 已上电、trigger 未到）窗口，窗口内放大器仍全断电（PWDN 保持）；冷/热路径播放 rc=0、整 boot dmesg 0 条 `start failure/PLL lock failed`。结果已回给 Marco（`2026-12-11T02:53:44Z`，MID `<179695762304.3297925.17879816920864771428@mail.ustc.edu.cn>`）。读数 `reports/aw88461-trigger-r75-20261211.md`。
> **2026-12-10 发信节奏闸**：Marco 的「两天三系列」反馈已入 `scripts/send/rate.py`（旧名 `scripts/send-rate.py` 已降为 deprecated wrapper）第二段（目标子系统列表 7 天 ≤2 次、同系列族间隔 ≥2 天；广播列表不计；答复不占额度），preflight G8 直接生效，自检 42/0 ⇒ `reports/send-pace-gate-20261210.md`、口径 `.pi/AGENT-OPS.md` §7。本集 12-10 判定 rc=1（`kernel.org` 当日已有 1 次）⇒ 顺延到下一个 UTC 日。

| **G-E2** `awinic,aw86937` 触觉（双马达） | 等回复 | 7 枚 2026-11-24 已投（门禁 2026-11-29 复跑绿）；v5 2026-12-08T00:39Z 已投（7/7 250） | 14 | v4 ping **CANCELLED**（台账 `B12`）⇒ 改走 **v5 测试者回信 = 台账 `B15`**（按 CALENDAR 尾注排 **2026-12-20**）—— 到期 2026-12-20；另 v5 的 8 条 sashiko 结论已判读登记（6 true-open = v6 必改，2 design-note），清单见 r72 triage 报告。⟪已下沉 §17⟫ | `patches/upstream/aw86927-v4-prep-20261124/`、`reports/aw86927-v5-bot-triage-r72-20261210.md` |
| **G-E3** GTK3 `text-input-v3` v2 客户端不发 `show_input_panel()`（G1-38 OSK 自动弹出首激活断点的归属结论，2026-12-08 判定） | 缺口 | 判定 2026-12-08 | — | 先查上游 GTK GitLab 是否已有 issue/已修（未查，不投）；备选 = phoc 兼容分支（本地 B，不替代立项） | `reports/g138-breakpoint-attribution-20261208.md`、`reports/g1-38-osk-autoshow-relay-20261206.md` |
| **N2** nt36536 panel 4 枚增强（24/40 Hz 模式 + setup/enable 时序 3 枚）；dri-devel 网页复核待做 | 在飞 | v3 2026-12-02T09:09Z（5 封 250，cover `<20261202090911.3987891-1-…>`） | 6 | 等 dri-devel 评论（patchwork.freedesktop.org 全 404 ⇒ 网页复核待做）；无排期外发 ——（未排期）。⟪已下沉 §18⟫ | `patches/upstream/novatek-nt36536-panel-v2-20261201/SENT.md`、`patches/upstream/novatek-nt36536-panel-v3-20261202/`、`reports/upstream-readiness-audit-20261201.md` 行 114、`out/mail-20261202/SENT.md` §11 |
| **N3** iris 板级 DTS 节点（`&iris{okay}` + 上游 `vpu35_p4.mbn`）；上游 `sm8750.dtsi` 有 `iris`、板级 `okay` 无 | **备料（r67 成件）** | v13 `0001` 2026-12-09 | — | 已进 `patches/local/elden-dts-v13-20261209/`（4 行，照 `sm8750-mtp.dts` 的写法；驱动默认固件名即 `vpu35_p4.mbn`，无需 override）⇒ 随 M3-DTS v13 投（排 2026-12-21，频门实测 rc=0）。⟪已下沉 §19⟫ | `DEVICE/CAPABILITIES.md` 桶④ |
| **N4** tplg 二进制投 linux-firmware（`qcom/sm8750/LENOVO/TB322FC/audioreach-tplg.bin` + 平铺 `Link`）；`WHENCE` 触屏/音频板级资产 0 条先例 | **已改投并提交：`linux-msm/audioreach-topology` PR #99（2026-12-11，OPEN）**；linux-firmware 件 12-11T02:11:50Z 已撤回 | 2026-12-09T01:55Z 投出 → 12-10T12:17Z Dmitry 要求改投 → 12-11 撤回并声明改投 | 2026-12-11 | **等维护者评审 #99**（正文与 `PR-BODY.md` 逐字相等；重建 18236 B / `c6fffdbc…73eb42`）；带评论再改同分支，不新开 PR；linux-firmware 由该仓维护者下次 release 带入，**不再 ping** | `patches/upstream/linux-firmware-sm8750-tplg-20261208/SENT.md`、`out/mail-r74/SENT.md`、`out/audioreach-topology-pr-20261211/` |
| **N5** `gmu@3d37000` 节点形态（本板 0x68000 vs 上游 0x6c000）；2026-12-05 已裁 = **驱动 quirk、无需求证、板 DTS 直接用上游形态** | 已裁（r67 核对：板级零 diff 即得） | 2026-12-09 | — | **无需任何改动**：上游 `sm8750.dtsi` 就是 `gmu@3d6c000`（reg 0x3d6c000/0x32000），v13 板级不加 reg 覆盖（a6xx gmu 驱动按 GPU base 推 mmio 偏移，两种映射都可用）。⟪已下沉 §21⟫ | `reports/n5-gmu-dt-20261205.md`、`reports/elden-dts-v13-prep-r67-20261209.md` |
| **N6** 仓库无 `dtbs_check` 自动门（工具债）；2026-12-01 立项并**交付自证**（正样本 rc=0 / 反样本 rc=1） | 已裁 | 2026-12-01（`scripts/gate-upstream-dtbs.sh`） | — | 无（首个消费者 = N2 与下一版板 DTS）；报告 `reports/n6-gate-dtbs-20261201.md`。⟪已下沉 §22⟫ | `scripts/gate-upstream-dtbs.sh`、`reports/n6-gate-dtbs-20261201.md` |
| **G-E3** Novatek NT36536 SPI 触屏（本板主触屏，no-flash 芯片）；7 枚出 6 枚，**第 7 枚等 `linux-input` 回信** | 备料 | 备料 2026-12-03（6 枚 apply 6/6 rc=0、`checkpatch --strict` 全 0E；第 7 枚固件下载 ≈417 行未出） | 7 | 等 `linux-input` 回信后再出第 7 枚；回信前不动第 5/7 枚 ——（未排期）。⟪已下沉 §23⟫ | `patches/upstream/nt36536-ts-20261201/`、`reports/novatek-touch-upstream-prep-20261201.md`、`reports/droid-juicer-g-e3-decisions-20261203.md`、`out/mail-20261201/SENT.md` §10 |


> ⟪已下沉：TASKS/sessions/2026-12-06-§7增量叙事下沉.md⟫
**口径更正（防下轮误判）**：`reports/upstream-readiness-audit-20261201.md` 的 **N1（novatek NT36536 SPI 触屏）= G-E3**，同一件事只按 G-E3 跟踪，不另立行；N2–N6 已在上面立行。任何「SM8750 无 upstream 音频件 / 无 GPU 支持」的说法都**不成立** —— 音频 machine driver 已有（`sound/soc/qcom/sc8280xp.c` 22366 B，`qcom,sm8750-sndcard` @752 + `sm8750_priv_data` @726）；GPU 已有（`a8xx_catalog.c` 72578 B，chip id `0x44050001`，5 档 speedbin；`sm8750.dtsi` gpu/gmu/opp 全表）。真实缺口只剩「板级 `sound{}` dai-link + tplg/UCM 资产」与 `aw88461` 功放。全账 `reports/upstream-backlog-audit-20261129.md` §4/§5。

### ★ 2026-10-11 → 2026-10-14 的历史叙事已下沉（本节只留 M 系列台账）

- M1-7.3 首次上机 bringup（`73`–`73j` 单变量表 + 设备侧修复三条 + 深夜更正）、本轮其它交付（M3-6/M3-3/B5 预研、邮件列表订阅台账）、上游显示栈对照 P1–P2c、M1 7.3-rc7 树显示回归与 E1/E1b/E1g 定案、用户态上游（phoc/phosh）——**原文逐字**在 `sessions/2026-11-02-M系列历史叙事归档.md`。
- **口径**：M 系列的当前状态只读上面的 M1–M9 表（含各行的投递/评审状态）与 `reports/upstream-status-20261113.md`；上面那份归档只作沿革，不回写。

## 指针（2026-12-02，在飞系列的人与回信）
- 六系列 lore 扫描（真人 2 封：Srini NAK + Mark Brown subject 风格）：`reports/upstream-human-replies-20261202.md`；三系列投递备料与门禁：`reports/send-prep-three-series-20261202.md`。
- 处置裁决（撤件信待批 / mdss 1/3 补 Rob 的 `Acked-by` / `#1165` 不回）见 `reports/gitlab-guidog-replies-20261202.md` §4。

## 发信频率政策（2026-12-02 用户裁决，**当前生效**）

**Linux 上游暂时不发邮件**：有至少两位维护者对我们「一天内多次改稿/重投」带来的评审负担表达过不适
（Srini NAK 后的连续版本、Mark Brown 的 subject 规范提醒、Konrad 的 slop 判定都属同一类信号）。
用户口径：**在我们能建立「本地测试方案」（发前自证：能编译、能跑、判据可复现）之前，降低发送频率**。

- 生效范围：`linux-*` 邮件列表、kernel.org 维护者直邮、`patches/upstream/**` 的新系列与 vN 重投。
- 仍可做：本地备料、门禁、`send-approval.sh --request` 的**申请单**（不发送）、给上游 issue 的**只读**跟踪。
- 当前被这条政策挡住的件：`sm8250-widgets` 撤件信（草稿 `out/mail-20261202/re-sm8250-widgets-withdraw.draft.txt`，**不发**）、
  `m8-mdss-v6` 1/3 补 `Acked-by` 后的重投（**不发**）、`nt36536`/`novatek`/`aw88461` 后续版本（**不发**）。
- 解除条件（需用户明确点头）：本地测试方案落地且至少在 1 个系列上跑通「编译 + 上机 + 判据」全链，再按系列逐个恢复。
- 非内核面（GNOME GitLab 的 issue/评论/MR）不受本条约束，但仍走「先呈用户全文」。

**★2026-12-05 机械化成硬门（事故驱动；取代本条里的「人肉自律」成分）**
：WCN7861 同一天相隔 3 h 投 v1→v2，Marcel Holtmann 回「you were told multiple times you send too many
versions the same day」。⇒ 频率不再靠自律，写成**默认硬门**（PITFALLS **#847**，全账 `reports/send-rate-limit-20261205.md`）：
- 判据脚本 `scripts/send/rate.py`（实件；`scripts/send-rate.py` = 兼容 wrapper）：键 = **个人地址域** / **邮件列表地址** / **`family:<系列名>`**（剥 `-vN`/`-日期`），
  **1 次/天**（UTC 日界，`--cap` 可调）；另 `--warn-hours 24` 给跨日冷却 WARN（不拦截）。
- 台账 `versions/send-log.tsv` **从 `logs/sent-*.txt` 回填**（`--backfill`，幂等）⇒ 不靠人记，漏记也不会让门变绿。
- 接线三处，任一未过即拒发：`send-preflight.sh` **G8**（默认硬门）/ `send-approval.sh --request` 与 `--approve` 前置
  `rate_gate()` / `SEND-TEMPLATE.sh` 门 2（发完自动 `--record`）。
- 现态：WCN7861 **v3 冻结不发**（解冻三条件在其 README）；同日第二版在 12-05 已被三处同时拦住（实测 rc=1）。

**★2026-12-06 用户裁决（ping 口径）**：**静默 >7 天、最后发言是我方**的线程**允许 ping 一次**；发 ping 前必须先过三道核对（由子代理做、父代理复核）：① **投递地址正确**（用完整树 `get_maintainer.pl` 对当前投出件现算，与当初 To/Cc 比对，回复型必须沿用原线程并补全列表）；② **列表已订阅**（`scripts/mail-sub-check.py`，未 confirmed 的 nonmember hold 会静默扣审）；③ **机器人反馈已读**（sashiko / lkp / patchwork 通知里若有真问题 ⇒ 先改或先答，不许用 ping 掩盖）。已被 applied / 被他人做掉 / 撤回件 / 未投备料 / 已被新版本取代 ⇒ 一律 **NO-PING**。频率硬门不变：同一 UTC 日只发一封（键 = 人域/列表/家族）。候选审计与建议发送日 = `reports/ping-candidates-r37-20261206.md`。
**已排期（2026-12-06 落）**：12-08 aw86927 v4 ping（补 Cc `griffin.kroah@fairphone.com`）、12-10 m6-dsi-phy v3 ping（To 改 Dmitry 现址 `lumag@kernel.org`）、12-13 coresight v2 ping（**条件件**：`coresight@lists.linaro.org` 订阅仍 pending ⇒ 届时未 confirmed 就不 Cc 该列表）—— ⚠**已作废**：该系列已合入 `char-misc-next`(+`char-misc-testing`)（committer 2026-12-11 17:37:56 +0000，`27ac8d26ec3d` ctcu / `c6ce787f576b` tpda；Greg 四封 applied 通知 2026-12-12）⇒ **ping 撤销（NO-PING）**，证据 = `reports/gregkh-coresight-applied-r87-20261212.md`。10 条 NO-PING 的逐条理由（已合入 3 / 被自家新版取代 3 / 已自撤回 1 / 已在排期 3 / 非内核渠道 1）见该报告 §判定计数。
**★2026-12-07 04:1xZ 日历快照**：`out/mail-20261209/CALENDAR.tsv` 第 1 行 = **WCN7861 BT v4 @ 12-07**，其前置 **H1 未放行** ⇒ 当日名额尚未消耗（不是撞键，是差一句批准）；~~本日零外发、12-07 名额未消耗~~ **作废（同日 `2026-12-07T05:22:22Z` H1 已放行并投出：MID `<20261207052222.211349-1-xiaqinghuan@mail.ustc.edu.cn>`、patchwork `15060414` `new` ⇒ 12-07 名额已消耗，见下一条）**。第 2 行起 8 封 ping（12-08→12-15）同因缺放行 ⇒ 已合并成 **`TASKS/HUMAN.md` H16 一次性常设放行单**（8 份稿 + 每封三条硬门 + 条件件两处）。本日可做的部分已做完并留证：12-08 `aw86927` ping 的频率预读 `send-rate.py --check --date 2026-12-08` ⇒ **rc=0（7 键全 clear）**；`bash out/mail-20261209/gate.sh` ⇒ **rc=0（D1–D8 全绿，D4 只报 info）**，其中 D1–D8 的修复与自证见 `reports/d10-monitor-r46-20261207.md` §6。 **★条件件已解一件**：`linux-fsdevel@vger.kernel.org` 已于 `04:20Z` 收到 Welcome（TSV 转 confirmed）⇒ 12-15 的 pstore ping 不再被订阅阻塞；剩 `coresight@lists.linaro.org` 仍 unknown（只有人能解 = 登录 Postorius 点 Subscribe，`TASKS/HUMAN.md` **H17**）⇒ 12-13 那封按原口径**不 Cc 该列表**即可发。
**★2026-12-07 05:2xZ 更新（H1 已放行并投出）**：WCN7861 BT v4 单补丁 `2026-12-07T05:22:22Z` **已发**（`Result: 250`，MID `<20261207052222.211349-1-xiaqinghuan@mail.ustc.edu.cn>`，lore `t.mbox.gz` **200**/3 597 B，patchwork **`15060414` `new`**（`2026-12-07T05:22:22`））⇒ **12-07 名额已消耗**（九键用满，见 `versions/send-log.tsv`）。全账 = `patches/upstream/wcn7861-bt-v4-20261206/SENT.md`、`out/mail-20261207/SENT.md`；H1 已结。配套口径：**不另发答 Krzysztof 的回信**（v4 的 commit message 即答案，且同日四键已满 ⇒ 再发即「same day multi-version」形态）。**12-13 coresight ping 改 Cc 列表**（⚠**已作废**：系列已合入 char-misc-next/testing，`27ac8d26ec3d`/`c6ce787f576b`，2026-12-11 17:37:56 +0000 ⇒ ping 撤销，见上条）：所有者答复「不需要 official acceptance」⇒ 台账该行 `not-needed`，稿子恢复 Cc、删掉「订阅 pending」那句（`out/mail-20261209/ping-07-coresight.txt`）。12-08 起仍按 H16 的 8 封 ping 日历走。

**★2026-12-09 17:4x CST 更新（H19 已裁 A + 披露落地 + 回信定 12-10）**：
① **H19 = A（现案）**，用户 2026-12-09 会话内裁定：v5 保持 fallback pair（`compatible = "qcom,wcn7861-bt", "qcom,wcn7850-bt"` + `firmware-name` 必填且 `minItems: 2`），
不改独立 compatible。依据 = 上游 `hci_qca.c` **无** WCN7861 专属代码（下游那些 `case QCA_WCN7861:` / `qca_wcn7861_uses_current_baudrate()` 来自本仓补丁 0004 等），
故 sashiko 引的「software cannot use such to match」不成立；量化 = 纯上游 schema 诊断 44→43（`reports/t82-d07-dt-fallback-20261208.md`）。
独立 compatible 留作「7861 特化将来上游化时」的纯增量路径（改回点 `patches/upstream/wcn7861-bt-v5-20261208/README.md`）。
② **AI 披露**（同日同批裁定）已写进 v5 补丁 `---` 撕线之下 4 行（**不动 commit message**）：补丁 sha256 `cd8f43f1…890d` → `389cb8f9…1080`，
`BASELINE.tsv:7` 已同步；复跑 `msg-style` GREEN / `mailinfo` rc=0 / `dt_binding_check` GATE PASS（`/tmp/pf-v4`@`t86-7.4-rc5`）。
③ **回 Krzysztof 的信定 12-10 发**（他 2026-12-09T08:04:03Z 对 v4 的「Same comments」；我方 12-05 两封只答了频率、技术线程零回复）：
投出件 `out/mail-20261210/reply-krzysztof/reply.txt`（8 行正文 + AI 披露；`In-Reply-To` = 他那封），审批 **approved**（by user，指纹 `234879aa…d155`），
频门 12-10 八键 clear（rc=0），RUNBOOK = `out/mail-20261210/RUNBOOK.md`。**仓内旧口径「不另发答 Krzysztof 的回信」自本条起作废**（其前提「v4 的 message 即答案」已被 12-09 那封否证）。
全账 = `reports/wcn7861-krzysztof-thread-r70-20261209.md`。

**★状态（2026-12-05 用户口头裁决）**：本节的「暂不发邮件」**自 2026-12-06 早上起解除**（恢复正常频率发信）；
但上面的频率硬门（G8 / rate_gate / 门 2）**继续生效**，且 `send-approval.sh --request` 这道用户核对闸不变。
单件是否可发仍按 §7 各行的「可发性」判，不由本条放行。

**★2026-12-06 第三十一轮 lane B：m8-mdss v6 预检复跑（零外发、未开 SMTP）** —— 裸跑唯一红门 = G5（0003 的 `段落 4 > 3`），带 2026-12-02 同一 `--allow-verbose` 豁免后 `PREFLIGHT_OK`；基线解析到 v7.3.6 而 BASELINE.tsv 写 v7.3-rc7，**四个 pre-image blob 在两 tag 上逐字相同**（G1/G2 rc=0 不受影响）。读数、receipt 路径与复跑命令见 `reports/send-preflight-m8-r31-20261206.md`。
