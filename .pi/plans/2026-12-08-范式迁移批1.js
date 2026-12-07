const plan = ".pi/plans/2026-12-08-上游化范式迁移.md";
const outs = await runs.all([
  {
    key: "laneA-upstream",
    label: "重构 UPSTREAM 台账",
    agent: "worker",
    cwd: "/home/xuqianhui/y700-elden",
    model: "custom.ustc-pool/ustc-dsf2",
    output: "TASKS/sessions/2026-12-08-UPSTREAM行内叙事下沉.md",
    task: `Lane A：重构 TASKS/UPSTREAM.md 为上游化流水线台账。规格见 ${plan} §1（先读它）。硬要求：
① 章节标题行 "## 7. 上游化任务…" 逐字保留（机器门按前缀匹配）。
② 文件头部加「范式说明 + 阶段词表（7 态：缺口/备料/门禁/在飞/等回复(ping 到期日)/合入✅/撤回❌）+ 合入判定三条限定」；三条限定从文件现头部 ★「是否已合并」的三条限定 原文搬运，不重写。
③ 表头改为 | 对象 | 阶段 | 最新代次/日期 | 静默天数 | 下一动作+到期日 | 证据目录 |，逐行从现有内容推导阶段/代次/静默天数（今天=2026-12-08，按行内最新日期算），不改任何事实、不删任何证据指针。
④ 每行行内正文 ≤2 行（约 ≤500 字符）：长叙事改为「⟪已下沉⟫」指针；新截断的原文逐字存入 TASKS/sessions/2026-12-08-UPSTREAM行内叙事下沉.md，零删改。
⑤ M3-6、M9-收口 等已结项行保留，阶段填 合入✅/撤回❌/已裁。
验收：wc -c TASKS/UPSTREAM.md 相对现值（约 33 KB）不超 +10%；python3 scripts/doctor/s30-tasks-routing.py rc=0；grep -c '^## 7\\. 上游化任务' TASKS/UPSTREAM.md = 1。
只动 TASKS/UPSTREAM.md 和 TASKS/sessions/2026-12-08-UPSTREAM行内叙事下沉.md 两个文件。完成后报 ≤15 行：改动统计 + 验收命令输出。`
  },
  {
    key: "laneB-seal",
    label: "G1G2 封账与计数闸",
    agent: "worker",
    cwd: "/home/xuqianhui/y700-elden",
    model: "custom.ustc-pool/ustc-dsf2",
    task: `Lane B：旧范式封账（需求期）。规格见 ${plan} §2（先读它）。动作：
① TASKS/G1.md 与 TASKS/G2.md 标题下各加一行横幅：> 🔒 需求期封账（2026-12-08）：本文件为用户需求期立项的历史台账，只读不再新增行；未完成项已按范式迁移清点（见 reports/paradigm-migration-inventory-20261208.md）。
② TASKS/README.md §0 的 G1/G2 两行改为封账口径：G1 行改「🔒 需求期封账 36/38（历史快照，2026-12-08 定格）」、G2 同理 10/13，进行中/未开始列改「—」；表格下方口径注释块压缩为一行，指向 reports/paradigm-migration-inventory-20261208.md 与 §7，并注明「改数字只改行内标记」纪律封账后不再适用。
③ scripts/check-progress-counts.sh：--selftest 断言语义从「活动分母」改为「封账快照」——仍断言 36/38 与 10/13，输出加前缀 [封账快照]，代码尽量少改；带参与不带参都要 rc=0。
④ python3 scripts/doctor/s16-tasks-counts.py 也要 rc=0（若它断言 §0 手写数字，同步改后仍须一致）。
只动 TASKS/G1.md、TASKS/G2.md、TASKS/README.md、scripts/check-progress-counts.sh 这 4 个文件。完成后报 ≤15 行：每处改动 + 三条验收命令 rc。`
  },
  {
    key: "laneC-gate",
    label: "新建上游台账结构门",
    agent: "worker",
    cwd: "/home/xuqianhui/y700-elden",
    model: "custom.ustc-pool/ustc-dsf2",
    task: `Lane C：新建 doctor 门 scripts/doctor/s38-upstream-ledger.py，机检 TASKS/UPSTREAM.md 新范式结构。规格见 ${plan} §1/§3（先读它）。校验项：
① 章节标题 "## 7. 上游化任务" 存在且唯一；② 台账表头含固定 6 列（对象|阶段|最新代次/日期|静默天数|下一动作+到期日|证据目录）；③ 每行阶段字段 ∈ {缺口,备料,门禁,在飞,等回复,合入✅,撤回❌,已裁}；④ 「等回复」行必须有到期日（YYYY-MM-DD）；⑤ 数据行行内长度 ≤600 字符；⑥ 文件头含「合入判定」三条限定关键字（内容级/维护者树/linux-next）。
参照同目录 s16-tasks-counts.py 或 s30-tasks-routing.py 的风格（先读一个学结构；三态退出码 0/1/2=OK/FAIL/SKIP）。必须有 --self-test：内置 ≥3 个负例（阶段枚举外、缺到期日、超长行）断言判红，再对真文件出读数。
注意：Lane A 正在并行重写 UPSTREAM.md——你只读快照真文件，自测用内嵌样例；最后跑一次真文件，若因 Lane A 未完成而 FAIL 属预期，输出注明即可，不要等待不要重试。
只新建 scripts/doctor/s38-upstream-ledger.py 一个文件。完成后报 ≤10 行：self-test 结果 + 真文件现读数。`
  },
  {
    key: "laneD-inventory",
    label: "旧件迁移清单盘点",
    agent: "researcher",
    cwd: "/home/xuqianhui/y700-elden",
    model: "custom.ustc-pool/ustc-dsf",
    output: "reports/paradigm-migration-inventory-20261208.md",
    task: `Lane D（只读盘点，不改任何任务文件）：产出 TASKS/dim/*.md 与 TASKS/next/T*.md 全量清单的迁移判定报告，写 reports/paradigm-migration-inventory-20261208.md。判据见 ${plan} §2（先读它）：每个 dim/D## 与 next/T## 逐条读现状，判入四类——A=上游面（有在飞/候选上游对象 → 迁 TASKS/UPSTREAM.md 台账，给出对应对象名或「新建行」）；B=工程面（纯设备/本机工作 → 迁 .pi/plans/ lane）；C=需人（放行/真手指验收/等外部回复 → TASKS/HUMAN.md）；D=已收口/封账（标注归档即可，不迁）。G1.md/G2.md 未完成行（G1-38、G1-39、G2 的 C5/C8/C9 等）也一并判定。
报告格式：主表 | 源 | 现状一句话 | 判类 | 迁移目标 | 依据/指针 |，尾部给四类计数与「可直接批量迁 vs 需用户裁决」分组。每条判定必须引用文件内证据（指针路径），不得凭空推断。
完成后报 ≤10 行：总数 + 四类计数 + 报告路径。`
  }
]);
return {
  laneA: (outs[0]||{}).output,
  laneB: (outs[1]||{}).output,
  laneC: (outs[2]||{}).output,
  laneD: (outs[3]||{}).output
};
