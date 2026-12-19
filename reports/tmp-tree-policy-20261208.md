# /tmp 内核树生命周期策略（lane I：只评估与提议，不改代码）

日期：2026-12-08 · 范围：本项目 agent 会话产生的**一次性内核树**（worktree / 独立 clone）
性质：**只读评估**。本文档不写代码、不改任何脚本、不碰设备、不发信。所有数字均为本机实测，命令与时间戳随行标注。

> ★ 测量期并发警告：lane H 正在清 `/tmp`。本轮的两次快照之间 `/tmp` 从 **245.56 GB → 176.62 GB**（约 10 分钟内 −69 GB），
> 已被清掉的树包含 `/tmp/m8v6`、`/tmp/n2-v2`、`/tmp/p3`、`/tmp/w740`、`/tmp/t86-v6-final` 等。
> 因此下文每个数字都带「快照时刻」，**不要**把两个时刻的数字相减当成流量结论。

---

## 1. 现状数字（实测）

### 1.1 总量

| 指标 | 快照 A（本轮开始，T0） | 快照 B（约 10 min 后） |
|---|---|---|
| `du -sb /tmp` | **245 561 885 590 B ≈ 228.7 GiB** | **176 615 353 650 B ≈ 164.5 GiB** |
| `ls /tmp \| wc -l` 条目数 | 17 219 | 17 201 |
| `/tmp` 下 git 树（`-e .git`，一级目录） | **263 个 / 135.73 GiB** | **226 个 / 74.5 GiB** |
| 其中 `.git` 是**文件**（linked worktree，与他仓共享对象库） | 80 个 / 96.23 GiB（均 1.20 GiB） | — |
| 其中 `.git` 是**目录**（独立 clone，自带对象库） | 183 个 / 39.77 GiB（均 0.21 GiB） | — |

命令：`du -sb /tmp`；`for d in /tmp/*/; do [ -e "$d/.git" ] && ...`（判 linked vs own：`-f $d/.git` / `-d $d/.git`）。

**结论 1**：`/tmp` 里 55%（135.7/245.6 GiB）是 git 树；**其中 71%（96.2/135.7 GiB）是与他仓共享对象库的 worktree**
—— 也就是说这部分体积**不是** git 对象，而是**纯 checkout 出来的工作文件**（每棵 1.2 GiB），删掉不丢任何 git 历史。
这是最便宜的回收面，也是最该被 TTL 管的面。

### 1.2 单项构成（前 12 大，快照 A）

```
8.37 GB /tmp/p059                 7.40 GB /tmp/nvt-hotplug          6.16 GB /tmp/c5
5.29 GB /tmp/upstreamev-char-misc-next   5.06 GB /tmp/dl52tgt       4.03 GB /tmp/bdfk-check
3.34 GB /tmp/rv419                3.32 GB /tmp/clone2               2.94 GB /tmp/r481-base
2.69 GB /tmp/trixie-sysroot       2.67 GB /tmp/t86-v6-final         2.21 GB /tmp/c6
```
典型单棵内核树 = **1.5–1.7 GiB**（`du -sb` 抽 20 个 worktree 一律落在 1 617 000 000–1 717 000 000 B 区间）。

### 1.3 「每次拉一棵」的频次

**建树入口在报告里留下的足迹**（`grep -rl 'worktree add' reports/*.md`）：

| 指标 | 数字 |
|---|---|
| 报告总数 | 1 314 |
| 记录 `worktree add` 的报告 | **82** |
| 其中同时出现 `/tmp/` 路径 | **74**（即 90% 的建树发生在 /tmp） |
| 2026-10 / 11 / 12 各月「提到任一 /tmp 路径」的报告 | 113/306（37%）、261/545（48%）、**246/451（55%）** |

**报告里出现过的 `/tmp` 路径 ≠ 现在的 /tmp**：`grep -rhoE '/tmp/[a-z0-9][a-z0-9._-]{2,}' reports/*.md | sort -u` = **1 344 条 distinct**，
其中**只有 533 条今天还在盘上**（811 条已消失 = 文档留下悬空引用，见 §4.3）。

**单次拉取成本（sink 在哪）**：

| 路径 | 实测 | 来源 |
|---|---|---|
| **复用**（本地已有对象库，`git worktree add --detach`） | **7.05 s / 1 505 MiB 落盘** | 本轮实测：`git -C ~/elden-cache/src/geekidos-linux worktree add --detach /tmp/.treelat-probe HEAD`（探针已 `worktree remove`，未留痕） |
| **冷拉**（走网络） | 至少 **1.5 GiB geodata 级 checkout**；codeload tarball 实测 **156 504 064 B / 90 s ≈ 1.7 MB/s**（`reports/` 引用）；GitHub 直连实测 **~30 KB/s**（同上） | 引用，非本轮重测 |
| 冷拉耗时（**推断**，非直接证据） | 按 1.5 GiB 工作树 + 1.7 MB/s ≈ **15 min/棵**；按 30 KB/s 则 **小时级** | 由上面两个实测速率 × 树体量推算，未实测 |
| 反例证据：克隆会挂死 | `timeout -k 10 1500` 全程耗尽、目录 0 字节；加 `GIT_CONFIG_GLOBAL=/dev/null` 后 **92 s / 141 M 成功**（`PITFALLS` 内 openssl 条） | 直接证据 |

即：**一次误建树的代价 ≈ 7 s（复用）或 15 min–数小时（冷拉） + 1.5 GiB 常驻磁盘**，而回收的成本是 0（一个 `worktree remove`）。
成本不对称全在「没回收」这一侧。

### 1.4 worktree 注册散落在 5+ 个 base 仓库

`git -C <base> worktree list` 实测（快照 A）：

| base 仓库 | 注册数 | 其中在 /tmp | 其中目录已消失 |
|---|---|---|---|
| `~/elden-cache/src/geekidos-linux` | 30（快照 B 已变 **6**，见下） | 27 | 0 |
| `~/elden-cache/build/replay-20261129/pristine-7.3.6` | 15 | **14** | 1 |
| `~/y700-elden/build/elden-tree` | 12 | **9** | 0 |
| `~/src/upstream/aalc-pr` | 7 | **6** | 0 |
| `~/elden-cache/build/phoc-mr-20261128` | 3 | 2 | 0 |

**结论 2**：所谓「27 个 /tmp 路径登记在 geekidos 的 worktree list 里」只是**其中一个** base 仓库；全仓合计是
**58 个注册 / 约 55 个指向 /tmp**。任何只看 `geekidos-linux worktree list` 的清理或门都会漏掉 4 个 base 仓。
快照 B 里 geekidos 从 30 → 6 说明**lane H 删目录后有人跑了 `worktree prune`** —— 这条链是「删目录 ⇒ 注册表才可清」，
反过来正是 §2 的根因之一。

### 1.5 磁盘水位（为什么这不是洁癖）

`df -h /tmp`：`/dev/nvme0n1p2 937G 已用 701G 可用 189G 79%`。**`/tmp` 不是 tmpfs，是根盘上的普通目录**
（`df` 显示同一挂载点）⇒ ① 系统不会自动清，所以能积到 228 GiB；② 移出 `/tmp` 本身不省空间，
本方案换的是**可见性 + 生命周期**，不是容量（容量靠 TTL/GC 拿）。

---

## 2. 根因（必须落到具体脚本/习惯）

### 2.1 根因 1：手工建树是**主流**，且没有任何登记动作

74 份报告记录 `git -C <base> worktree add --detach /tmp/<topic> <sha>`。样例（原文）：

- `archive/20261219-reports-old/n2-panel-replay-20261201.md:114` —
  `git -C /home/xuqianhui/elden-cache/src/geekidos-linux worktree add --detach /tmp/n2-panel-20261201 fe6ff8d5d675c`
  后接 `cd /tmp/n2-panel-20261201` + `git am`。**收尾只写报告，不 `worktree remove`。**
- `reports/aw86927-v5-r59-*.md` — `worktree add --detach /tmp/aw86927-v5-r59 v7.3.6-base`（**今天仍在用这个习惯**）。
- `archive/20261219-reports-old/dwc3-g7-prep-20261121.md` — `worktree add --detach $PWD/build/g7-tree`（这个是**反例**：落在 `build/`，属少数）。

建树的动机全是「我要一个干净树跑一次 gate / apply 一次系列 / 做一次 diff」，**一次性语义**；
但建树命令里没有任何字段记录 owner/轮次/到期，`/tmp` 也没有「清单」可看 ⇒ 收尾时**没有触发点**提醒你拆树。

### 2.2 根因 2：**门禁脚本自己**把树根写死 `/tmp`，部分无 trap

这是最可机械化的一块：grep `worktree add|git clone` 在 `scripts/`+`tools/` 共 **22 处**，落在 10 个文件：

| 调用点 | 树根 | 是否回收 | 备注 |
|---|---|---|---|
| `scripts/gate-upstream-dtbs.sh:50` | `WT_ROOT=/tmp/gate-dtbs` | ✅ 每次 `worktree remove --force ... \|\| rm -rf`（:117），主流程 `trap cleanup EXIT`（:587/595） | 唯一做对的样板 |
| `scripts/gate-board-dts-pure-upstream.sh:81` | `${GATE_PURE_WT_ROOT:-/tmp/gtboard}` | ❌ 只有 1 个 trap；日志目录「恒留」 | **已有 env 覆盖点**，改默认值即可 |
| `scripts/rambuild.sh:78,90,106` | 调用方给路径 | ❌ **`trap` 计数 = 0** | 三条 `worktree add` 全裸 |
| `scripts/check-series-selfcontained.sh:39` | `mktemp -d /tmp/cssc-XXXXXX` | ❌ `trap` = 0 | mktemp 名字随机 ⇒ 泄漏后**连归属都看不出** |
| `scripts/patch-claim-check.sh:49` | `DEFAULT_TREE=/tmp/patch-claim-check-pristine` | 半（只 trap 了别的目录） | 单例，永久驻留（实测在 geekidos 注册表里） |
| `scripts/send-preflight.sh:261` | `/tmp/send-preflight-apply-$BASE_TAG` | ❌ | **每个 base tag 一棵**，随 tag 数线性增长（实测 3 棵在册） |
| `scripts/doctor/37-*.sh:26` | 委托上面那个 | — | 门自己也会造树 |
| `scripts/atl-p0-build.sh`（5 处）、`deploy-v4l2loopback.sh` | 第三方源码 | 各自 | 非内核树，但同一模式 |

### 2.3 根因 3：`git worktree prune` 的设计前提与 /tmp 的现实相反

`prune` 的判据是「**目录不存在了**就删注册」。但 /tmp 的树**目录一直在盘**（没人删），所以：

- `git worktree prune` 恒为 no-op（本任务已知事实，本轮复验：快照 A 30 个注册、`prune` 后仍 30 个）；
- 反过来，注册表把「一次性树」**包装成看起来是长期资产**的东西 —— 下一个人 `git worktree list` 看到 27 条 /tmp 路径，
  会合理地以为「这些还有用」，于是更不敢删；
- 真正的清理入口只有一个：**先 `rm -rf` 再 `prune`**（lane H 走的就是这条，快照 B 已证）；
- 且注册表**分散在 5+ 个 base 仓**（§1.4），没有一处能一眼看全。

### 2.4 根因 4：已有「复用」事实但没有入口

`~/elden-cache/{build,src,out-archive}` 是共享缓存根，仓里 `build/`、`external/`、`geekidos-linux/` 都是指向它的 symlink
⇒ **「树该放哪」的答案其实早就存在**，只是：

- 没有 `trees/` 子目录（`ls ~/elden-cache` = `build jieba_dict models out patches src trim trim2 trim3 wt`，**没有 trees**）；
- `scripts/README.md` / `AGENTS.md` / `.pi/AGENT-OPS.md` 没有一行说「内核树放哪」；
- 于是 agent 面对「我要个干净树」时，唯一**确定可写、确定存在、不需要先建目录**的路径就是 `/tmp`。

**根因排序（按可机械化收益）**：① 无登记动作（§2.1）→ ② 门禁脚本写死 /tmp 且无 trap（§2.2）→
③ prune 语义反向 + 注册表分散（§2.3）→ ④ 没有 SSOT 规定树根（§2.4）。

---

## 3. 选项对比

评估口径：**能否让「建树」这个动作默认落在正确位置**（而非事后抱怨）；改动面；与既有机制的一致性。

### A. 单一树根 + lease/TTL（`tree-lease take/release/gc/list`）

树一律建在 `~/elden-cache/trees/<tag>`，建树同时写 `lease.json`（owner / round / created / ttl / pid）。
四个动作**照抄 `build-slot` 的形状**（TSV 一行一槽、TTL + pid 探活 + `reap`、`--json`/`brief` 两种输出）。

- 成本：新脚本 ~150–200 行（`build-slot` 是 351 行，可裁）；改 6 个调用点的默认值。
- 收益：**建树动作自带登记**，收尾有 `gc` 可跑；`ls ~/elden-cache/trees` 就是全量清单（解决 §2.3 的「看不见」）。
- 改动面：新 1 脚本 + 6 处默认值 + SSOT 1 行。
- 风险：TTL 误删在用树（§5.2）。

### B. 只改纪律 + 加 doctor 门（检测 `/tmp` 内核树 / 未登记 worktree / 超龄 lease）

- 成本：新 `scripts/doctor/62-*.sh` ~80 行 + `_lib.sh` 约定（含 `--selftest` 阴性控制，本项目已有 12 个门是这个形状）。
- 收益：**零侵入**，能立刻把现状钉住并防回归；成本最低。
- 致命短板：**门只报不治**。它不知道哪棵树是谁的、能不能删，所以每次红都要人肉考古 ——
  正是 `25-out-status.sh` 不想要的那种局面（所以那边配了 `versions/out-artifacts.tsv` 真源）。
- 结论：**B 不能单独用**，必须是 A 的配套（A 提供 owner 真源，B 提供「不许绕过」）。

### C. 预拉取只读缓存（bare/partial cache + 对象共享）

把 torvalds / drm-misc-next / for-next / pristine-7.x 做成只读 cached clone，新树用
`git worktree add`（**天然共享对象库**）或 `git clone --local/--reference --dissociate`，只付 checkout 成本。

- **实测更正**：`git worktree add` **没有** `--reference` 选项（`git worktree add -h` 实测选项表里没有；
  它本来就按 alternates 共享对象库）；`--reference` 是 **`git clone`** 的选项（已实测生效：`.git/objects/info/alternates` 指向源仓）。
  所以「`worktree add --reference`」这个写法不存在，方案 C 的表述必须改写。
- 收益：**只省时间，不省空间**。而 §1.1 已证明 71% 的体积是 checkout 出来的工作文件，**不是可共享的对象** ⇒ C 对本问题的直接收益 ≈ 0。
- 何时才有价值：当需要**冷拉一棵新 base 仓**时（每 base 冷拉一次 1.5 GiB+ 网络）；本机已有 5+ base 仓覆盖了主要基线。
- 结论：**不作为本轮主线**，作为 A 的附录（`trees/cache/` 下只读 clone，禁止 `repack -a -d`，见 §5.1）。

### D. 复用 pi-subagents 原生 worktree 管理（`worktreeBaseDir` + `worktree.cleanup`）

pi-subagents 已有 `worktreeBaseDir`（或 `PI_SUBAGENTS_WORKTREE_DIR`）+ `worktree.cleanup` / `worktree.discard` 动作，
默认根 = `{dirname(repoRoot)}/worktrees` = **`~/worktrees`**（实测已存在，242 MB，装着其它项目的 `as-retry`/`limbus-auto`/`netease-mini-player`）。
本项目 `.pi/settings.json` **没有** 设 `worktreeBaseDir`（只有 `agentExcludeDirs` / `maxSubagentDepth`）。

- 收益：**0 新代码**，一行设置就把「子代理建树」这个入口挪到统一根，且用官方 `worktree.cleanup`。
- 短板：只覆盖 `subagent({worktree:true})` 的树；**agent 在 shell 里手敲的 `worktree add` 完全不受管**（那才是 §2.1 的 74 份报告）。
- 历史警告：`scripts/lane.sh` 的 worktree 半边正因为「**两套工作树管理会打架**」被退役（脚本头注原文）。
  ⇒ **不要再新造一个独立 worktree 管理器**；A 的定位必须是「lease/GC 登记簿」，与 git 的 worktree 机制**并存而不竞争**。

### 对比表

| | A 单一根+lease/TTL | B 只加门 | C 预拉缓存 | D 复用 pi-subagents 设置 | **A+B+D 组合（推荐）** |
|---|---|---|---|---|---|
| 让建树默认落对位置 | ✅ 强 | ❌ 无 | 部分 | 仅子代理面 | ✅ |
| 收尾有触发点 | ✅ `gc` | ❌ 只报 | ❌ | ✅ cleanup | ✅ |
| 知道「这棵树是谁的/能不能删」 | ✅ owner 真源 | ❌ | ❌ | 部分 | ✅ |
| 防绕过（agent 手敲） | 弱（靠门） | ✅ | ❌ | ❌ | ✅（B 兜底） |
| 省磁盘 | ✅ 主收益 | ❌ | ❌ | 部分 | ✅ |
| 省时间 | ❌ | ❌ | ✅ | ✅ | ✅ |
| 新代码量 | ~180 行 | ~80 行 | ~100 行 | **0 行**（1 行设置） | ~260 行 + 1 行设置 |
| 与既有机制一致性 | 照抄 build-slot | 照抄 25-out-status | 无先例 | 官方 | ✅ |
| 主要风险 | TTL 误删 | 门红不可治 | alternates 断链 | 覆盖面窄 | 见 §5 |

**推荐：A + B + D**（A 提供统一根与 lease 真源、B 提供「不许绕过」、D 一行设置收编子代理面）；
**C 暂缓**，只留 `trees/cache/` 的目录规划与 §5.1 的禁令。

---

## 4. 推荐方案 + 最小改动清单

### 4.1 形态

```
~/elden-cache/trees/
├── .leases/             # 状态根，**不在 /tmp**（防止 /tmp 变 tmpfs 时 lease 一起没）
│   └── <id>.lease       # TSV 一行：id  tag  owner  round  created  ttl  pid  path  base
├── active/<tag>/        # 在用树（worktree）
├── cache/<base>/        # 只读 base clone（可选，方案 C 的落点；gc.pruneExpire=never）
└── gc.log
```

`tree-lease` 四动作（形状照 `build-slot`，全部支持 `--json` / 一行 `brief`）：

| 动作 | 语义 |
|---|---|
| `take <owner> <tag> --base <repo> [--sha <c>] [--ttl S] [--pid P]` | `worktree add` 到 `active/<tag>` + 写 lease；`--pid` 给长跑构建，pid 死 90 s 后自动可回收（同 build-slot 的 `GRACE_SEC=90`） |
| `list` / `brief` / `json` | 在租树 + 过期树 + 剩余额度（磁盘预算，见 §6-3） |
| `renew <id> [--ttl S]` | 心跳续租（长跑 lane 用） |
| `release <id>` / `gc [--apply]` | `release` = `worktree remove --force` + 删 lease；`gc` **默认 dry-run**，`--apply` 才删，且**跳过含未提交改动的树** |

### 4.2 最小改动清单（9 条；7 条脚本/门 + 2 条文档/设置）

| # | 改什么 | 细节 | 面 |
|---|---|---|---|
| 1 | 新增 `scripts/tree-lease.sh` | take/list/renew/release/gc + `--selftest`（3 类坏件：过期未释放 / 无 owner / 目录失踪） | +~180 行 |
| 2 | `scripts/rambuild.sh:78,90,106` | 三处 `worktree add` 前 `tree-lease take`，`set -e` 前置 `trap 'tree-lease release "$ID"' EXIT`（当前 **0 个 trap**） | 3 行 × 2 |
| 3 | `scripts/check-series-selfcontained.sh:39` | `mktemp -d /tmp/cssc-XXXXXX` → `tree-lease take ... --ttl 1800`（或最小改：加 `trap 'git worktree remove --force "$wt"' EXIT`） | 2 行 |
| 4 | `scripts/patch-claim-check.sh:49`、`scripts/send-preflight.sh:261` | `DEFAULT_TREE` / `APPLY_WT` 改 `~/elden-cache/trees/active/...`，登记为**长期单例 lease（`--ttl 0` = 不自动回收）**，在门里进白名单 | 2 行 |
| 5 | `scripts/gate-upstream-dtbs.sh:50`、`scripts/gate-board-dts-pure-upstream.sh:81` | 默认树根改 `~/elden-cache/trees/active/`（后者**已有** `GATE_PURE_WT_ROOT` 覆盖点，只改默认值） | 2 行 |
| 6 | 新增 `scripts/doctor/62-tree-lease.sh` | 判据见 §6；必须带 `--selftest` 阴性控制（照 `25-out-status.sh` 的「反作弊先跑」写法） | +~80 行 |
| 7 | `.pi/AGENT-OPS.md` §3 加**一行**硬线 | 「内核/上游树一律 `tree-lease take`，树根 = `~/elden-cache/trees/active/`；`/tmp` 只放可随时删的中间产物（日志/obj）」 | 1 行 |
| 8 | `.pi/settings.json` | `"subagents": {"worktreeBaseDir": "~/elden-cache/trees/pi"}` —— 让 `worktree:true` 的子代理也落同一根（方案 D，0 新代码） | 1 行 |
| 9 | `scripts/README.md` | 新脚本入索引；由 `scripts/gen-scripts-index.py --check-struct` 重新生成（§24 门会强制） | 生成 |

**不写进 `AGENTS.md`**：那里已经很长，且本项目「行为规范唯一入口」= `.pi/AGENT-OPS.md`（其 §7 就是从 AGENTS 下沉的先例）。
`AGENTS.md` 只在「项目记忆」段落已有的「不要在本机平板上编译」那种**违反即事故**级别才加行；本条的失败模式是「磁盘涨」，不是事故。

### 4.3 迁移与兼容

1. **已存在的 /tmp 树**：本轮 **lane H 已在清**（§1.1 已证 −69 GB / 10 min），故**不要**再发起第二轮清理 —— 会撞车。
   `tree-lease` 上线后只做一件事：`tree-lease adopt --scan /tmp --dry-run` 打印「剩余未认领的树」供人工裁决，**默认不删**。
2. **历史文档里的 `/tmp/...` 引用：不改**。判据：
   - 全文 923 份报告 / 64 份 plan / 57 份 PITFALLS / 19 份 TASKS 引用了 `/tmp` 路径，**1 344 条 distinct**，其中 **811 条今天已不存在**；
   - 这些是**取证记录与复现命令**，改掉等于篡改证据（且 §4.3 里 811 条悬空引用说明「文档 ≠ 现状」本来就是常态）；
   - 唯一要做的是在 `.pi/AGENT-OPS.md` **同一行**补半句：「文档中的 `/tmp/<name>` 是历史复现路径，不是现行约定」。
3. **`scripts/lane.sh`**：**不要**给它恢复 worktree 子命令（头注已写明「两套工作树管理会打架」）；
   `tree-lease` 与 git worktree **并存**：`tree-lease` 只做登记/GC，从不自己实现 checkout。
4. **兼容期**：`tree-lease` 的 `take` 发现目标已在 `/tmp` 时只打 WARN（不拒绝），两周后转 FAIL（门 §62 的告警级由一列配置控制）。

---

## 5. 风险与反例

### 5.1 对象共享的坑（方案 C 侧，最容易被踩）

- **`worktree add --reference` 不存在**（实测 `git worktree add -h` 无此选项）；能写的是
  `git clone --reference <base> --dissociate` 或 `git clone --local`。`--reference` 的语义 = 写
  `.git/objects/info/alternates` 指向源仓 ⇒ **源仓一旦 `gc --prune=now` 或被删，克隆立刻残缺**。
  正解：`--dissociate`（clone 后补齐自有对象）或缓存仓设 `gc.pruneExpire=never` + 只读。
- **`repack -a -d` 在 `blob:none` 部分克隆上会反向拉全量**：`PITFALLS #649` 实测 **1.6 → 5.0 GiB、50 min 挂死**；
  必须 `GIT_NO_LAZY_FETCH=1 git repack -a -d`（10 s）。本机 `geekidos-linux` 正是 `blob:none` 部分克隆
  （`remote.origin.partialclonefilter=blob:none`，`.git` 8.2 GiB、`garbage 831 MiB`）⇒ **任何 cache/gc 动作都要先设这个 env**。

### 5.2 TTL 误删在用的树（方案 A 的主风险）

- `build-slot` 的 pid 探活对「`cd` 进去手工改 patch / 跑 `git am` / 读代码」的树**完全无效** —— 没有长驻进程可探。
- 三重防线（缺一不可）：① `gc` **默认 dry-run**，`--apply` 才删；② `gc` **跳过 `git status --porcelain` 非空的树**；
  ③ `take` 时 `--ttl 0` 表示「不自动回收」（用于 §4.2 #4 那两个长期单例）。
- 反例：白天建树、晚上 `gc --apply` 会杀掉「明天接着用」的树 —— 所以默认 TTL 取 **7 天**（不是 build-slot 的 2 h：
  那是 CPU 预算，这是磁盘，量级不同）。

### 5.3 `/tmp` 变 tmpfs

本机 `/tmp` 现在是**根盘普通目录**（§1.5 实测 `df` 同一挂载点），所以「不自动清」才成为问题。
若将来改 tmpfs：① 树随重启蒸发（TTL 反而失效但**问题也自动消失**）；② 若 lease 状态也存在 `/tmp`，
会一起消失导致「有树无租」——**这正是 §4.1 把 `.leases/` 放在 `~/elden-cache` 的理由**；
③ 内核树 1.5 GiB × N 会吃光 RAM ⇒ 门 §62 应对「`/tmp` 是 tmpfs ⇒ 本项 SKIP 并 WARN」而不是 FAIL。

### 5.4 多会话并发冲突

- **同一 base 仓的 worktree registry 是单写者资源**：`gate-upstream-dtbs.sh:144` 的注释已记录真实故障
  ——「目录被删但注册还在时，`worktree add` 会报『丢失但已经注册』」⇒ 两会话同时 `add`/`rm` 会踩这个坑。
- 对策：`take`/`release` 对 **`<base>/.git/worktrees` 一把 flock**（不是全局锁，避免跨 base 串行化），
  并在 `take` 前对该 base 跑一次 `git worktree prune`（此时它是**有用的**：清掉别人 `rm -rf` 留的幽灵）。
- 与 lane H 这类「批量删」并发时：`gc` 必须持同一把锁，否则 `worktree remove` 与 `rm -rf` 交叉会留半删状态。

### 5.5 反例：不该做的三件事

1. **用 `git worktree prune` 当清理手段** —— 本机实测恒 no-op（§2.3），只会给人「已经清了」的错觉。
2. **`rm -rf <tree>` 而不 `worktree remove`** —— 注册表留幽灵项，让下一次 `worktree add` 报「丢失但已经注册」。
3. **新写一套 worktree 管理器** —— `scripts/lane.sh` 已因与官方机制打架而退役（头注原文），不要重犯。

---

## 6. 验收判据（可脚本化，5 条）

> 全部只读或 dry-run；`§62` = `scripts/doctor/62-tree-lease.sh`。

1. **门自检（阴性控制）**：`bash scripts/doctor/62-tree-lease.sh --selftest` 必须报 3 类坏件各 1 条 FAIL
   （① 过期未释放 lease；② lease 缺 owner；③ lease 指向的目录已失踪）。造坏件前必须能在干净树上判绿 ——
   这是本项目 12 个门的统一「反作弊」口径（照 `25-out-status.sh`）。
2. **`/tmp` 无内核树**：
   `n=$(for d in /tmp/*/; do [ -e "$d/.git" ] && du -sm "$d" | awk '$1>200'; done | wc -l); [ "$n" -le 2 ]`
   （阈值 2 = 允许当前正在跑的一两次；`§62` 里同名判据打 FAIL，>5 打 warn 升级）。
3. **`/tmp` 体积回归**：`du -sb /tmp | awk '{exit !($1 > 2e10)}'` —— 即 **/tmp ≤ 20 GB** 才算过
   （今日峰值 245.6 GB；lane H 清完 176.6 GB，仍远高于阈值 ⇒ 说明清理必须常态化而不是一次性）。
4. **五个 base 仓零 /tmp 注册**：
   `for r in <§1.4 的 5 个 base>; do git -C "$r" worktree list --porcelain | grep -c '^worktree /tmp/' ; done` 全 0。
   （单看一个 base 会漏 4 个，见 §1.4 —— 本条就是为这个缺口设的。）
5. **缓存仓防 GC 误删**：对 `~/elden-cache/trees/cache/*` 逐个
   `git config --get gc.pruneExpire` == `never` **且** `GIT_NO_LAZY_FETCH=1 git fsck --connectivity-only` 绿。
   （对应 §5.1 的 alternates / `blob:none repack` 两个实测坑。）

**方案整体生效的判据（两周后复查）**：`§62` 连续 5 个收尾轮 FAIL=0 **且** `/tmp` ≤ 20 GB **且**
`~/elden-cache/trees/active` 内树数 ≤ 6（说明 TTL 在真的回收，而不是树都挪过去堆着）。

---

## 附：本轮测量命令留档（可复现）

```bash
du -sb /tmp; ls /tmp | wc -l
du -sb /tmp/* 2>/dev/null | sort -rn | head -40
for d in /tmp/*/; do [ -e "$d/.git" ] && du -sb "$d"; done | awk '{s+=$1;n++} END{print n, s}'
for d in /tmp/*/; do [ -f "$d/.git" ] && echo link; [ -d "$d/.git" ] && echo own; done | sort | uniq -c
grep -rlE '/tmp/[a-z0-9][a-z0-9-]{2,}' reports/*.md | wc -l
grep -rhoE '/tmp/[a-z0-9][a-z0-9._-]{2,}' reports/*.md | sort -u | wc -l
git -C ~/elden-cache/src/geekidos-linux worktree list
git -C ~/elden-cache/build/replay-20261129/pristine-7.3.6 worktree list
git -C ~/y700-elden/build/elden-tree worktree list
# 复用成本探针（7.05 s / 1.505 GiB；跑完已 worktree remove，未留痕）
git -C ~/elden-cache/src/geekidos-linux worktree add --detach /tmp/.treelat-probe HEAD
```
