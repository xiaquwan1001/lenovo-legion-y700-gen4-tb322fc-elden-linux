const inv = "reports/paradigm-migration-inventory-20261208.md";
const outs = await runs.all([
  {
    key: "laneE-seal48",
    label: "D类48项封账横幅",
    agent: "worker",
    cwd: "/home/xuqianhui/y700-elden",
    model: "custom.ustc-pool/ustc-dsf2",
    task: `Lane E：按 ${inv} §5-A 第 1 条与 §4 计数表执行「D 类 48 项封账」。先读 ${inv}（§1/§2/§3 的 D 类行 = 判类 D 的全部来源行）。
动作（不搬正文、不改事实）：
① 对每个判 D 的 dim/D##.md 与 next/T##.md：文件标题下加一行横幅 > 🔒 已封账/已收口（2026-12-08 范式迁移盘点判 D；判据指针 = ${inv}）。若文件已有同类横幅则不重复。
② TASKS/dim/README.md 与 TASKS/next/README.md 对应行加「→ 已封账 2026-12-08」标记（改状态列或行尾，不改行内事实）。
③ T103 是幽灵行（README 有行、T103.md 不存在）：按 ${inv} §6-2 处置 = README 该行改「→ 已封账（幽灵行，正文 = archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md）」，不新建文件。
验收：bash scripts/doctor/13-assets.sh rc=0；python3 scripts/doctor/30-tasks-routing.py rc=0；python3 scripts/doctor/s07-08-docs.py rc=0。
只动 TASKS/dim/、TASKS/next/ 下判 D 的文件与两个 README。完成后报 ≤10 行：封账文件数 + 三门 rc。`
  },
  {
    key: "laneF-aclass",
    label: "A类8项M行补列",
    agent: "worker",
    cwd: "/home/xuqianhui/y700-elden",
    model: "custom.ustc-pool/ustc-dsf2",
    task: `Lane F：按 ${inv} §5-A 第 2 条执行「A 类中复用现有 M 行的 8 项补列」。先读 ${inv} §1/§2 找出判 A 且「迁移目标 = 现有 M 行」的项（含 D2 及对应 T## 行），再读 TASKS/UPSTREAM.md 现台账（6 列新表）。
动作：对每个这类项，在其映射的 M 台账行「证据目录」列末尾追加源指针（如 dim/D2 已在行内则不加；补的是 dim/T 源指针），并把行内「下一动作」若因盘点发现新事实而需校正的，仅在 ${inv} 有明确证据指针时改；无新证据一律不动。
禁止：不改 6 列表结构、不改其他行、不新建行（新建行属待裁决组）。
验收：python3 scripts/doctor/s38-upstream-ledger.py --self-test rc=0 且真文件 rc=0；wc -c TASKS/UPSTREAM.md 增幅 < 2 KB。
只动 TASKS/UPSTREAM.md。完成后报 ≤8 行：动了哪些行 + s38 rc。`
  },
  {
    key: "laneG-bplans",
    label: "B类19个lane PLAN",
    agent: "worker",
    cwd: "/home/xuqianhui/y700-elden",
    model: "custom.ustc-pool/ustc-dsf2",
    task: `Lane G：按 ${inv} §5-A 第 3 条执行「B 类 19 项建 lane PLAN」。先读 ${inv} §1/§2/§3 收集全部判 B 项（D1、D3、D4、D6、D7、D8、D9、D10、D11、D18；T51、T57、T69、T80、T83；G1-38、G1-39、C5、C9），逐项读源文件现状。
动作：每项建 .pi/plans/lane-<slug>/PLAN.md（slug 从报告的迁移目标取，已指名的用指名，如 lane-device-daily / lane-ime-desktop / lane-android-coexist；未指名的按主题起短名）。PLAN 内容 = 报告 §0 模板四段：现状一句话（逐字或紧贴源文件）/ 开放项清单（带源指针）/ 判据（源文件内的判据命令或文件）/ 指针（源 dim/T 文件 + 报告）。
禁止：不动 TASKS/ 下任何文件（指针行由 Lane E 统一处理）；G1-38/C5 等混合项只写主判 B 的余项，「＋C 片」在 PLAN 末尾标一行「需人片 → TASKS/HUMAN.md（待裁决组）」。
验收：ls .pi/plans/lane-*/PLAN.md 数量 ≥19 且每份非空（>10 行）。
只新建 .pi/plans/lane-*/PLAN.md 文件。完成后报 ≤8 行：建了几个 + 清单一行一个 slug。`
  },
  {
    key: "laneH-chuman",
    label: "C类4项HUMAN反指针",
    agent: "worker",
    cwd: "/home/xuqianhui/y700-elden",
    model: "custom.ustc-pool/ustc-dsf2",
    task: `Lane H：按 ${inv} §5-A 第 4 条执行「C 类已有 HUMAN 锚点的 4 项反向指针」。先读 ${inv} 相关行与 TASKS/HUMAN.md。
动作：对 T80→H7、T84→H15、T86→H5、T88→H4：在 TASKS/HUMAN.md 对应 H 行末尾追加「（源 = TASKS/next/T##.md，2026-12-08 迁移盘点）」；TASKS/next/T80.md、T84.md、T86.md、T88.md 各在标题下加一行「> 需人项已并入 TASKS/HUMAN.md Hx（2026-12-08）」。
注意 ${inv} §6-5：H6 已过期（G1-38 不再需要真人四类样本）——本轮只在 H6 行尾加「⚠ 2026-12-08 盘点标记过期：G1-38 正文（2026-12-06）已否定该动作，处置待裁决」，不改其他文字。
验收：python3 scripts/doctor/13-assets.sh rc=0。
只动 TASKS/HUMAN.md 与 T80/T84/T86/T88 四个文件。完成后报 ≤8 行：四处指针 + 三门 rc。`
  }
]);
return outs.map(o => (o || {}).output || "no-output");
