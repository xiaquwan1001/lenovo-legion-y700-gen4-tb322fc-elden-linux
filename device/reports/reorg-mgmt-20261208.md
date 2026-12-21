# 管理面去重盘点（2026-12-08，批次 1 · lane A）

> 只读盘点：本轮未改任何既有文件（只新建本文件与 `reports/reorg-mgmt-20261208.tsv`）。
> 判据 = 用户三条硬要求第①条「能复用 pi 原生功能接口或插件的部分不要再造轮子」。
> 逐行证据见同名 `.tsv`（7 列，11 数据行）；本文件只写 TSV 放不下的裁决理由与批次 2 顺序。

## 0. 一页结论

| 裁决 | 行数 | 涉及机制 |
|---|---|---|
| **retire**（原生已完全覆盖，可删/停） | **2** | `.pi/missions/`（7 件任务卡）、`.pi/plans/tablet-*` 夜间 runner（4 件，从未真跑） |
| **merge**（保留用途，收敛到原生接口，删自建外壳） | **4** | `scripts/lane.sh` + `.pi/lanes/`、`.pi/agents/`（24 张）、`.pi/ORCHESTRATION.md`、`.pi/CONCURRENCY.md` |
| **keep**（原生不覆盖 / 项目特有） | **5** | `scripts/host-queue.sh` + timer、`scripts/pending-queue.py` + ledger、`scripts/device-job.sh`、`scripts/close-txn.sh`、`.pi/settings.json` |

**最大风险一条**：批次 2 清理 `wt/` 与 `.pi/lanes/` 时会碰到 **5 个带 `.git` 但未被 git 注册的游离工作树目录**（`git worktree list` 只有 main 一项）；
这些目录里可能有未提交改动，`rm -rf` 不可逆 —— 必须先逐目录 `git -C <d> status --porcelain | head` 取证再决定，禁止一把 `git worktree prune` 了事。

**与 PLAN §0 的实测偏差（供 L0 改 PLAN，我不改）**：

1. PLAN 记「`.pi/missions/` 10 件」⇒ 实测 **7 件**（audio/bench/camera/el2-virt/gplay/proxy-waydroid/thermal），最后提交 2026-10-14。
2. PLAN 记「角色卡白名单 `tools:`」⇒ 实测 24 张卡里 **0 张**写 `tools:`；有 `model:` 14 张、`thinking:` 14 张、`allowNestedSubagents` 1 张。ORCHESTRATION §4-3「`tools` 是完整白名单」这条对现状已不成立（但仍是错误口径，见 §1-7）。
3. PLAN 记「`.pi/lanes/` 10 件」⇒ 10 件里 **0 个 lane 元数据 `.tsv`**（9 份旧 brief + `scripts-tidy.tsv`），且 `.gitignore:108` 整目录忽略 ⇒ lane 元数据机制实际已停用，只剩 `alloc` 还在跑。

## 1. 逐行裁决理由（TSV 里放不下的）

### 1-1 lane.sh → merge（不是 retire）
原生覆盖的是**工作树分配与合并证据**（`worktree:true`、`lane.status/recordMerge`、`worktree.cleanup`），
但**不覆盖 vk 号分配**：`versions/vk-registry.tsv` 的 `flock` 递增 + 提交 trailer 校验是项目特有物，30d 里还在用（新增 15 行）。
所以 retire 会把 vk 撞车风险放回来；正解是把 163 行切成 `vk-alloc.sh`（~30 行）+ 原生 worktree 生命周期。
判据：`git worktree list` = 1、live lane 分支 1 条、`base/*` 最新 2026-10-27 ⇒ `new/done/merge/remove` 四个子命令 41 天零真实使用；`merge/*` 标签 7 条是历史。

### 1-2 host-queue → keep（不是 merge）
最容易误判成「pi schedule 已覆盖」。实测**不覆盖**：`schedule.create` 的载荷是 workflow/`runs.run`（agent 或 external-cli runner），
没有「纯 argv 作业 + `every_minutes` 节流 + `ok_rc`/`attention_rc` 三态 + digest 落盘 + flock 防重入」这套；
`automation`（`~/.pi/agent/bin/automation`）只是 systemd 单元清单体检，不跑作业。
它的价值恰恰是**不调 LLM**：换成 schedule 会让每 15 min 的只读巡检变成 token 消耗。
keep 但必须去重 job（`pending-due`、`reports-orphan` 各与别处同源）。

### 1-3 pending 台账 → keep（不是 merge）
native mission 的 decisions 有「needs_decision + resolve」语义，但**没有 due/trigger/gate/kind/TTL**；
33 行里 `kind` 有 8 类（gate-debt 10 / send 6 / ping 4 / mr 3 / issue 3 / device 3 / external-wait 2 / human 2），
`trigger.condition` 是自然语言条件（如「用户想要触摸点亮时再做」）—— 塞进 mission 会丢结构。
keep 数据模型，只收敛**调用面**（去掉第三处调用：close-txn 3b）。

### 1-4 device-job → keep
native `gate`/`acceptance.verify` 是「一条命令 + rc」，缺多步事务、journal、`--resume` 跳过已成功步、全程持 `lib-device-lock.sh` fd 9。
设备是唯一串行资源，这套是项目特有的；但**文档没接门**（ORCHESTRATION §6 只写 device-lock，没写 device-job）⇒ 批次 2 补一句硬约束。

### 1-5 .pi/missions/ → retire
7 件任务卡是 2026-10-04 世代的派工背景（正文自己写「唯一权威 = TASKS/README §1 行」），54 天未改，
30d 只有 5 个 session 文件提到具体文件名。派工真正用的是 `task` 正文与 `mission.objective`。
退役动作必须带 `mv` 到 `archive/2026-12-08-retired-missions/`（不是 `git rm`），因为 `.pi/plans`、`INDEX.md` 还有活引用。

### 1-6 .pi/agents/ → merge（不是 retire）
这个目录**就是**原生接口（`.pi/agents/**/*.md` 自动发现），不是自造轮子；要收的是**冗余卡**与**自造角色分类**：
9 张 30d 零命中（win-x86-poc/thermal/proxy-waydroid/gplay/dt-ui/camera/bootchain/bench/audio-graphopen），
而 ORCHESTRATION §2 的 4 个 L1 名（physical-exec/doc-audit-lead/mail-io/code-boundary）与全局规则 24 的「只有三个标签」冲突。
搬卡用 `_parked/` + `agentExcludeDirs`，别直删 —— 递归发现会把 `_parked/` 也加载，等于没搬。

### 1-7 ORCHESTRATION → merge（冲突已实测，不是风格问题）
- `maxSubagentDepth: 2` 写死在文档里；全局规则 18 说「默认 3 层 + 可选 L3」，但 `~/.pi/agent/settings.json` **无此键** ⇒ 实际默认 2（configuration.md:595）⇒ **L3 只读复核按现配置派不出来**。要么改规则 18 措辞，要么 `settings.json` 显式写 3；文档不能两边都像真的。
- `maxConcurrent` 这个名字在当前 pi-subagents 文档里**不存在**；真名是 `globalConcurrencyLimit` / `maxActiveAsyncRunsPerSession` / `maxSubagentSpawnsPerSession` / `parallel.concurrency`。
- §4-3「`tools` 是完整白名单」与全局规则 24（一律 `tools: inherit`、写了 `tools:` 即严格白名单会导致中途失败）+ 实测 0/24 张卡写 tools: 三面对不上。

### 1-8 CONCURRENCY → merge
§3（提交 trailer：Lane/Agent/Baseline/Task/VK）与 §4（vk registry）是项目特产，native 无对应，留；
§1 模型图 + §6 合并仪式（父 `merge --no-ff` → doctor → `tag merge/<lane>`）已被 `lane.recordMerge`（要求 PR 号 + 双方 SHA + tree 等价 + merge 后检查 + attestor）与 `worktree.cleanup`（plan/apply 两段，30 min 过期）更严地覆盖。

### 1-9 tablet runner → retire
4 件（`tablet-night-runner.sh` 150 行、`tablet-queue.jsonl` 6 行、`tablet-sync.sh` 97 行、`tablet-offline-pkgs.sh` 141 行）mtime 停在 2026-10-30/31；
`STATE="${ROOT}/.pi/night-state/${DATE_TAG}"` 而 `.pi/night-state` **不存在** ⇒ 从未真跑（host-queue.sh 头注释亦自述「缺的是出口，不是设计」）。
无原生替代的是它的 `needs_device` + `allowed_write_paths` 白名单；但那部分能力现在归 device-job。退役要写进报告：夜间自动上机能力随之消失。

### 1-10 close-txn → keep（但删 3b）
1/2/3/4/6 步是项目门的编排，native 无对应，且 30d 真跑 60 次（`ls out/close-txn | grep -c '^2026'` = 60，全部 ≥ 11-08）。
要删的是 3b：`pending-queue.py --brief` 与 host-queue 的 `pending-due` job 是同一判据两份实现。

### 1-11 .pi/settings.json → keep
`sessionDir` 是**真原生项**（settings.md:69，且在 project trust 之前读取，用于定位会话），不是重复配置；
全局 `settings.json` 无同名键 ⇒ 无覆盖冲突。唯一要改的是文档里「本项目 settings 覆盖全局」的假陈述（项目文件只有 3 行）。

## 2. 批次 2 执行顺序（每条含验证命令）

> 原则：先「停」后「删」，先「取证」后「mv」；每步独立可回退；每步收尾 `scripts/check-doctor.sh --fast` FAIL=0。

**B1 · 接门（零删除，先把判据钉住）**
1. `.pi/ORCHESTRATION.md §6` 加一行硬约束：上机一律 `scripts/device-job.sh run <id>`。
   验证：`grep -n 'device-job.sh run' .pi/ORCHESTRATION.md`。
2. `scripts/close-txn.sh` preflight 加 timer 断言：`systemctl --user is-active --quiet elden-host-queue.timer`。
   验证：`scripts/close-txn.sh --dry-run | grep -n 'is-active'`；再跑 `scripts/close-txn.sh --selftest`。
3. `~/.pi/agent/settings.json` 或全局规则 18 二选一统一 depth（写 `"maxSubagentDepth": 3` 或改规则措辞为「L3 需显式配置」）。
   验证：`python3 -m json.tool ~/.pi/agent/settings.json >/dev/null && echo ok`；`grep -n maxSubagentDepth .pi/ORCHESTRATION.md`。

**B2 · 退役 tablet runner（纯 mv）**
4. `git mv .pi/plans/tablet-night-runner.sh .pi/plans/tablet-queue.jsonl .pi/plans/tablet-sync.sh .pi/plans/tablet-offline-pkgs.sh archive/2026-12-08-retired-tablet-runners/`
   （`tablet-queue.example.jsonl` 一并 mv），首行写退役理由 + 取代者（host-queue / device-job / `schedule.create`）。
   验证：`ls .pi/plans/tablet-* 2>&1 | head -2`（应 No such file）；`git ls-files archive/2026-12-08-retired-tablet-runners | wc -l` = 5；
   活引用清理：`grep -rn 'tablet-night-runner' --include=*.md . | grep -v archive | grep -v '^./reports/'`（应只剩 reports 历史件）。

**B3 · 退役 `.pi/missions/`（mv + 引用改指）**
5. `mv .pi/missions archive/2026-12-08-retired-missions/` → archive 索引补一行。
   验证：`ls .pi/missions 2>&1 | head -1`；`grep -rln '\.pi/missions/' --include=*.md . | grep -v archive | grep -v sessions`（逐条改指 TASKS/next 或 mission.objective）。
6. `.pi/README.md` 删 `missions/` 表行、`.pi/AGENT-OPS.md` 派工段同步。
   验证：`grep -n 'missions/' .pi/README.md`（应为空）；`scripts/check-doctor.sh --fast | tail -3`。

**B4 · 收 lane 外壳（先取证游离工作树，再动脚本）**
7. 取证：`for d in wt/*/; do echo "== $d"; git -C "$d" status --porcelain 2>&1 | head -3; done` —— 有输出的目录先 `mv` 到 `wt/_quarantine-20261208/`，不 `rm`。
   验证：`git worktree list` 仍只有 main；`du -sh wt/_quarantine-20261208`。
8. `scripts/lane.sh` 拆件：`git mv scripts/lane.sh scripts/vk-alloc.sh`，删 `cmd_new/cmd_done/cmd_merge/cmd_remove`、`meta()`、`_set_status`、`WK_*`/`wt` 相关变量；`cmd_install` 只留 hooks + registry。
   验证：`bash -n scripts/vk-alloc.sh`；`scripts/vk-alloc.sh alloc selftest 'reorg smoke'`（产出 `vk<N>` 且 `tail -1 versions/vk-registry.tsv` 新增一行，随后人工删该行）；`grep -c 'cmd_new\|cmd_merge' scripts/vk-alloc.sh` = 0。
   注意：`scripts/iterate.sh` 等 26 个 tracked 文件引用 `lane.sh`，先 `grep -rn 'scripts/lane.sh' --include=*.sh --include=*.md . | grep -v archive` 全量改指。

**B5 · 收并发/编排文档（去重到原生）**
9. `.pi/CONCURRENCY.md` 压到 ≤25 行：删 §1 图 + §6，保 §3/§4，首行加指针到 `pi-subagents/docs/{agents,configuration}.md`。
   验证：`wc -l .pi/CONCURRENCY.md`；`grep -n 'lane.recordMerge\|worktree.cleanup' .pi/CONCURRENCY.md`（应出现指针句）。
10. `.pi/ORCHESTRATION.md` 压到 ≤40 行：删 §1 表、§3 整节（换指针）、§4 前 3 条；`maxConcurrent` → 真键名。
   验证：`wc -l .pi/ORCHESTRATION.md`；`grep -c 'maxConcurrent' .pi/ORCHESTRATION.md` = 0；`grep -n 'globalConcurrencyLimit\|maxActiveAsyncRunsPerSession' .pi/ORCHESTRATION.md`。

**B6 · 收角色卡（搬不删）**
11. `mkdir -p .pi/agents/_parked && git mv .pi/agents/{win-x86-poc,thermal,proxy-waydroid,gplay,dt-ui,camera,bootchain,bench,audio-graphopen}.md .pi/agents/_parked/`
12. `.pi/settings.json` 加 `subagents.agentExcludeDirs: ["_parked"]`（路径相对 `.pi/`，见 configuration.md「Excluded agent directories」）。
    验证：`python3 -m json.tool .pi/settings.json`；派一个 `subagent({agent:"camera"})` 冒烟应报 agent 未找到（证明排除生效；若仍可派说明键名/相对路径写错）。
13. `.pi/README.md` 角色表与 `.pi/ORCHESTRATION.md §2 表同步行数（24 → 15 在用）。

**B7 · 去重 job（同一判据只留一处）**
14. 删 `scripts/close-txn.sh` 第 279–301 行 `step_pending` 与 `3b)` 分支（`ALL_STEPS` 里同步去掉 `pending`），改由 host-queue `pending-due` 推送。
    验证：`bash -n scripts/close-txn.sh`；`scripts/close-txn.sh --selftest`；`scripts/close-txn.sh --dry-run | grep -c pending` = 0；
    `scripts/host-queue.sh --only pending-due --json | head -3` rc∈{0,1}。

**收尾（B8）**：`scripts/check-doctor.sh --fast` FAIL=0 → `scripts/close-txn.sh`（默认只读）三态绿 → `git status --porcelain | wc -l` 只含本轮预期件。
保守估计净减：脚本/文档 ~1 100 行（lane.sh 133 + close-txn 23 + tablet 394 + ORCHESTRATION ~120 + CONCURRENCY ~45 + missions 7 件），
再加 9 张角色卡搬离检索面。

## 3. 未解 / 留给下一轮

- 未验证：`out/host-queue/latest.md` 显示 `ok=0 attention=0 error=0 skipped=3`（12-07 15:46 那一轮三 job 全 skipped）——是节流窗口所致还是 job 静默没跑，需看 `out/host-queue/<ts>/summary.json` 才定；本轮不深挖（只读 lane，不修）。
- 未验证：`.pi/pending/ledger.jsonl` 33 行中 25 行无 `draft` 字段，是否为设计（部分 kind 不需要草稿）未确认；删 3b 之前应先补 schema 或让 `--brief` 容忍缺字段。
- 未覆盖（不在本 lane 边界）：`scripts/doctor/` 49 门与 `gate-matrix` 的去重归 lane B；`archive/` 与 `.pi/plans/` 68 个历史目录归 lane C。
