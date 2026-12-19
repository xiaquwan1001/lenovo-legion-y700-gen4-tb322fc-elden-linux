const inv = "reports/paradigm-migration-inventory-20261208.md";
const outs = await runs.all([
  {
    key: "laneI-newrows",
    label: "A类新建台账行",
    agent: "worker",
    cwd: "/home/xuqianhui/y700-elden",
    model: "custom.ustc-pool/ustc-dsf2",
    task: `Lane I：按用户 2026-12-08 裁决在 TASKS/UPSTREAM.md 台账新建 A 类行。先读 ${inv} §4.1（14 个新建行拟名名单）与 §1/§2 对应源行。
用户裁决补充：
- D18 的两片「需上游」（stevia 词库引擎可切换集合 / 自定义功能键运行期入口）= 立 A 类新行（名单外追加，拟名见 §4.1 若有，无则自拟短名）。
- T88 的 P4/P5 残余片（桌面栈基线对齐发行版）：**备料即算立项**，新建行（阶段填 备料，若报告只有裁决指针无备料件则填 缺口）。
动作：每个新行按现 6 列表格式追加到台账末尾：对象名（用 §4.1 拟名）| 阶段（按源文件现状：已投=在飞、有备料件=备料、纯缺口=缺口；注明来源行内最新日期）| 最新代次/日期 | 静默天数（非在飞写 —）| 下一动作+到期日（无排期写（未排期））| 证据目录（源 dim/T 文件 + 报告指针）。
禁止：不改既有 15 行；行内 ≤600 字符；事实只取自 ${inv} 与其指针文件，不现查上游。
验收：python3 scripts/doctor/s38-upstream-ledger.py --self-test rc=0 且真文件 rc=0。
只动 TASKS/UPSTREAM.md。完成后报 ≤12 行：新建行名单（对象名+阶段）+ s38 rc。`
  },
  {
    key: "laneJ-g138",
    label: "G1-38断点归属调查",
    agent: "researcher",
    cwd: "/home/xuqianhui/y700-elden",
    model: "custom.ustc-pool/ustc-dsf",
    output: "reports/g138-breakpoint-attribution-20261208.md",
    task: `Lane J（只读调查 + 报告）：G1-38 断点归属判定。背景 = 用户 2026-12-08 裁决派子代理调查；${inv} §5-B 第 2 条给了三条候选与判据但无归属结论。
先读：${inv} 相关行、TASKS/dim/D13.md 与 TASKS/next/ 中 G1-38 相关正文（activate() 断在 compositor 的原始证据指针）、相关 patches（本仓 phoc rebase 件）与上游 phoc input-method-relay 源码（本机若有树则读树，没有则只做静态证据推理并明说）。
判定问题：activate() 未发断点究竟归①我们 phoc rebase 件的缺陷（B 类，lane-phoc 修）②上游 phoc input-method-relay 缺陷（A 类，UPSTREAM 新行）③其他。产出 = reports/g138-breakpoint-attribution-20261208.md：证据链（每条论断附文件+行号或命令）、结论（单一归属或「证据不足，需上机复现 X」）、建议迁移目标。
禁止：不改任何任务文件、不发邮件、不 build。
完成后报 ≤10 行：结论一句话 + 证据条数 + 报告路径。`
  },
  {
    key: "laneK-misc",
    label: "杂项裁决落地",
    agent: "worker",
    cwd: "/home/xuqianhui/y700-elden",
    model: "custom.ustc-pool/ustc-dsf2",
    task: `Lane K：落地用户 2026-12-08 五项杂项裁决。先读 ${inv} 相关行。
① D15 降级：TASKS/dim/D15.md 改判 D 类——横幅改为「🔒 已封账（2026-12-08 用户裁决降级，不作缺陷跟踪）」，TASKS/dim/README.md 该行标记同步。
② D22 挂起：TASKS/dim/D22.md 标题下加「> ⛔ 挂起（2026-12-08 用户裁决；前置取证通道已关、deploy 脚本就绪但不执行；重开 = 用户放行）」，TASKS/dim/README.md 同步；TASKS/HUMAN.md 不加行（挂起 ≠ 需人）。
③ T103 幽灵行重新生成：按 TASKS/next/T##.md 现有文件的格式（先读一个近邻如 T102.md 学结构）新建 TASKS/next/T103.md，内容 = 状态一行（结项/指针）+ 正文指针 archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md + 判据指针（取自 TASKS/next/README.md T103 行现文）；TASKS/next/README.md 该行的「幽灵行」措辞改回正常行标记。
④ D1 plymouth mask 归入脚本：在 .pi/plans/lane-device-daily/PLAN.md 的开放项清单追加一条「plymouth mask 修法（归因已完成，2026-12-08 用户裁决归入本 lane 脚本执行；源指针 = TASKS/dim/D1.md 开放项①）」；TASKS/dim/D1.md 该开放项行尾加「→ 已归入 .pi/plans/lane-device-daily/PLAN.md（2026-12-08）」。
⑤ G1/G2 的 9 项 D 判行内标记：TASKS/G1.md（G1-8/10/22/30/33）与 TASKS/G2.md（C0/C1/C3/C8）对应行状态列追加「→ 已封账 2026-12-08（盘点判 D）」；C8 行额外加「⚠ 与 D21 裁决冲突标记见 ${inv} §6-3」，不改行内既有文字。
验收：bash scripts/doctor/13-assets.sh rc=0；python3 scripts/doctor/30-tasks-routing.py rc=0；python3 scripts/doctor/s07-08-docs.py rc=0。
只动上述列名文件。完成后报 ≤10 行：五项各自落点 + 三门 rc。`
  }
]);
return outs.map(o => (o || {}).output || "no-output");
