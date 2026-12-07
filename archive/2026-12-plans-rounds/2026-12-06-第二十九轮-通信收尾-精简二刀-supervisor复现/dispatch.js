// 第二十九轮（第二轮派发）：3 条主机侧 lane 并行；第二十八轮 f/g 设备链继续在旧 workflow 跑
const PLAN = "/home/xuqianhui/y700-elden/.pi/plans/2026-12-06-第二十九轮-通信收尾-精简二刀-supervisor复现/PLAN.md";
const GATE = "/home/xuqianhui/y700-elden/.pi/plans/2026-12-06-第二十九轮-通信收尾-精简二刀-supervisor复现/gate.sh";
const LANES = "/home/xuqianhui/y700-elden/.pi/plans/2026-12-06-第二十九轮-通信收尾-精简二刀-supervisor复现/lanes";
const MODEL = "custom.ustc-pool/ustc-dsf";

const COMMON = [
  "仓 = /home/xuqianhui/y700-elden（唯一工作目录，不要换 cwd）。",
  "开工先读：" + PLAN + " 与 " + GATE + "；收工必须 `bash " + GATE + " --lane <你的 lane>` rc=0（红了修到绿，不许改 gate 迁就）。",
  "硬禁区：① 不得发任何邮件（不跑 SEND.sh --send / send-approval / mailctl / SMTP 探针、不产生 SENT.md）；② 不写 TASKS/README.md、INDEX.md、PITFALLS/*、DEVICE/*、RESOURCES/*、TASKS/NEXT.md（父代理收口同步）；③ 不 git commit / git gc / git prune；④ 不碰第二十八轮的设备 lane（droidloom/自动化验收正在用设备）；⑤ 不在 :0 建窗。",
  "纪律：外部命令套 `timeout -k`；构建先 `build-slot take y700-elden:<任务> --jobs N` 收工 `drop`；大内存先 `mem-slot take`。",
  "交付：报告与原始读数按 gate 路径落盘；另写 " + LANES + "/<lane>.md（≤40 行：命令、原始读数、判据、回滚）。",
  "汇报只给：gate rc + 3–8 个数字 + 产物路径。需要人做物理动作 / 外发 / 改 SSOT / 超边界写入 ⇒ 停下写清。"
].join("\n");

const a = COMMON + "\n\n" + [
  "你是 lane a = 通信收尾（零外发）。目标 = 把 28 轮 b/c 的发现落成可执行修正，不是再出一份复核报告。",
  "先读：reports/mail-target-review-20261206.md 与 out/mail-audit-20261206/targets/{targets.tsv,mismatch.tsv}、reports/mail-rate-rcpt-audit-20261206.md §7、scripts/mail-target-review 相关口径、scripts/mail-draft-check.py 全文、patches/upstream/*/SEND.sh 与 BASELINE.tsv 现状。",
  "要做四件（按 c 轮报告的结论逐条落地）：",
  "① 在飞 SEND.sh 收件人修正：elden-dts 缺 Abel Vesa；m8-mdss 缺 Rob Clark + freedreno 列表；aw88461 多发 alsa-devel；5 处 non-canonical 地址（`konrad.dybcio@oss…`/`dmitry.baryshkov@oss…`/`abel.vesa@oss…` 等）按 MAINTAINERS canonical 改。**只改 To/Cc 行，不改正文/补丁/Subject**；每处改动在 out/mail-close-r29/send-targets.tsv 记 `series<TAB>fixed<TAB>证据(file:line/MAINTAINERS 行)`。",
  "② BASELINE.tsv 结构问题：7/8 在飞系列没有 BASELINE.tsv ⇒ `send-preflight.sh` 对 `--series` 直接 rc=2。给**本批 4 封 ping + 3 个在飞系列**补 `BASELINE.tsv`（列口径照现有件；至少 `tree_ref` 一行，指向真实基线 tag/树），并在 out/mail-close-r29/baseline.tsv 记 `series<TAB>path<TAB>tree_ref<TAB>证据`。",
  "③ `mail-draft-check.py` 空绿缺陷：现在缺 To 的草稿会 SKIP 而不是 FAIL。加 `--self-test`（≥6 断言，含「缺 To 必须 rc=1」「折行 Cc 必须被看见」两条 NEG），并保证对 4 封 ping 草稿仍 rc=0。",
  "④ 10 组 archive 期历史事件：**裁定 = 暂不补记**（28 轮父代理已裁）；只在报告写清「为什么补会重复计数」+ 指向 rate/reconcile.tsv，不要动 versions/send-log.tsv。",
  "验收：`bash " + GATE + " --lane a` rc=0；另外自己 `git diff --stat patches/upstream` 确认只改了 To/Cc 与新增 BASELINE.tsv。"
].join("\n");

const b = COMMON + "\n\n" + [
  "你是 lane b = 精简第二刀 + 文档收口（主机，写面受限）。",
  "先读：reports/repo-slim-r28-20261206.md（第一刀 = out/ 硬链接去重）、.pi/plans/lean-audit-20261203.md、scripts/out-archive.py 头、scripts/reports-index.py 的用法。",
  "目标：**再实测回收 ≥300 MiB**（df 前后差值），且不制造断链、不删被 SSOT/门禁引用的篇。",
  "可做：① `reports/artifacts/`（现 1.6 G）里同 sha256 重复件硬链接去重、老件 `zstd --rm`（每件留 `.sha256` 与还原命令）；② `reports/` 同题日更序列（mail-triage/comm-track/comms-track/doc-audit/d10-monitor 等组）只留最新一篇 + 在 `archive/topics/` 留一行「前序 N 篇见 git <commit>」，**删前逐篇确认未被 INDEX/TASKS/PITFALLS 引用**，且给 `git show HEAD:<path>` 还原证明；③ `.pi/plans/` 无入站引用的一次性清单归档到 `archive/topics/plans-<日期>/`（不删 git 跟踪件）。",
  "禁止：删 `reports/` 里被 SSOT 引用的篇；动 `backup/`、`.pi/sessions/`、`bootslot-b/`；`git gc/prune`；`rm -rf` 目录。",
  "产物：out/repo-slim2-r29/reclaim2.tsv（path<TAB>bytes<TAB>action<TAB>restore）、报告 reports/repo-slim2-r29-20261206.md（df 前后原文 + 分类回收 + 每类还原口径 + 未做项）、lanes/b.md。",
  "收工前自己跑：`python3 scripts/reports-index.py`、`python3 scripts/reports-index.py --check`、`python3 scripts/reports-orphan-check.py --check`、`~/.pi/agent/bin/docs-health --brief`。",
  "验收：`bash " + GATE + " --lane b` rc=0。"
].join("\n");

const c = COMMON + "\n\n" + [
  "你是 lane c = droidloom supervisor 可复现构建（limbus 单键实验的前置；主机侧，不碰设备）。",
  "问题（28 轮 lane e 实测）：在役 `/usr/bin/droidloom-supervisor` = `0f175d5c15cdaa06…`，3 164 608 B；用当前树 + 既有交叉编配方重建 = `a5eaf0ad…` / 还原残留后 `7674b461…`，2 422 600 B（`.text` 差 0.09%，symtab 10 053 vs 4 784）⇒ 无法做「只差一键」的对照实验。",
  "先读：reports/limbus-singlekey-r28-20261206.md §5、reports/limbus-single-key-20261205.md、patches-userland/droidloom-single-key-product-name-20261205/、scripts/build-droidloom-userland-crates.sh、scripts/droidloom-*-upgrade.sh 的构建段、`~/src/droidloom` 的分支/提交、r22 残留改动（e 轮已还原 `app_properties.rs`）。",
  "目标：定位在役件的**真实构建配方**（源提交 + 全部 patch + 编译器/目标三元组/优化与 strip 参数 + 依赖版本），做成 `scripts/droidloom-supervisor-repro.sh`（`--build` 出件、`--check` 比对、`--self-test` 离线校验前置），并把产物 sha 落 out/droidloom-supervisor-repro/build/sha256.txt。",
  "判据：逐字节复现 `0f175d5c` 为最优；若做不到，给 `out/droidloom-supervisor-repro/build/diff.tsv`（逐类差异：段/符号/大小/来源）+ 报告 `ROOTCAUSE:` 说明是哪一步在役件与现树不同（例如 strip 策略、工具链版本、遗留 patch），并给出下一步可执行的定位命令。**不许**为了凑 sha 去改在役件或伪造产物。",
  "边界：不 ssh 设备、不改 `/usr/bin/droidloom-*`；构建进 out/ 前缀；`build-slot take y700-elden:supervisor-repro` 收工 drop。",
  "验收：`bash " + GATE + " --lane c` rc=0。"
].join("\n");

const board = await runs.lanes([
  { key: "comm-close", stages: [{ key: "a", label: "通信收尾零外发", agent: "worker", model: MODEL, task: a }] },
  { key: "slim2", stages: [{ key: "b", label: "精简二刀与文档收口", agent: "worker", model: MODEL, task: b }] },
  { key: "supervisor-repro", stages: [{ key: "c", label: "supervisor 可复现构建", agent: "worker", model: MODEL, task: c }] }
]);

return board.map((lane) => ({
  key: lane.key,
  state: lane.state,
  failedStage: lane.failedStage,
  stages: lane.stages.map((stage) => ({
    key: stage.key,
    state: stage.state,
    ok: stage.ok,
    runId: stage.runId,
    verdict: stage.verdict
  }))
}));
