# PLAN: 2026-12-04 第七轮派发（进度核实 + 5 条主机 lane；设备面 L0 串行）

需求原文：`核实进度与待办，规划任务并派发专项子代理`
L0 = 父会话（本文件 + `gate.sh` + 裁定 + 复核）；L1 = 5 条域级 lane；设备面不派子代理（锁归属 = L0）。

## 0. 开工实测（L0，2026-12-04 08:5x CST / 00:5x UTC）

| 项 | 读数 | 命令 |
|---|---|---|
| 设备 | 在线 Linux，内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`（host=elden）；adb 侧唯一他人机 `MDX5T…`（禁写） | `scripts/device-ctl who` |
| 图形会话 | **已登录**：`seat0/tty2` session 9，自 08:37 本地 ⇒ keyring 锁的前提消失（上一轮 D10 的 IMAP 盲区可补） | `loginctl list-sessions --no-quiet` |
| 门 | `check-doctor --fast` = **FAIL=0 WARN=4**（存量：t84 worktree / coresight 台账 unknown / 子门墙钟等）3.06 s | `bash scripts/check-doctor.sh --fast` |
| 工作区 | clean（`git status --porcelain` 空），HEAD `fb4733f869` | — |
| 上一轮 | 第六轮（`.pi/plans/2026-12-04-第六轮-派发/`）已收口：T102 二次复现 / T82 0003+0004 PASS / T80 两工具 / panel core v2 备件 | — |

**进度核实结论（vs 文档）**：`TASKS/NEXT.md` §4.0a 与第六轮会话结论一致，无「做了但文档没记」的偏差；
未关闭且**不需用户点头**的项 = D10 通信巡检（常设）、机器人评审扫（常设）、§7 漂移件 rebase 备料、
`bot-review-check.py` 的 patchwork 全量反查（pending-approvals G4 明确「可下一轮立项」）、T100 归属取证。
被用户闸挡住的项（**本轮不动**）：panel core v2 外发（G1）、B3/B6/B7 ping（12-09/12-10 未到期）、
C1–C4 issue 评论、T88 droid-juicer MR、Mobian MR 投递（§7 逐次批准）、T86 真手指 evtest（需人手）。

## 1. 目标与验收

- 一句话：把「每轮必做」的两条常设 lane + 三条已解闸的主机侧欠账做干净，全部只读或只写本地备料，**零外发**。
- 全局 gate：`bash .pi/plans/2026-12-04-第七轮-派发/gate.sh`（rc=0）
- **禁止**：任何外发（`git send-email` / `git push` / `glab`/`gh` 写 API / `curl -X POST`）；
  改动 `TASKS/UPSTREAM.md`、`TASKS/G1.md`、`TASKS/G2.md` 状态行（归 L0）；
  改动在飞系列的既有 `.patch`（只许新建目录）；碰设备（设备面 = L0）；跑 `scripts/vk-identity.py`。

## 2. lane 表

| lane | 角色 | 域 | 文件边界（只许写这些） | gate |
|---|---|---|---|---|
| **A** | researcher | D10 h 轮通信只读巡检 + **IMAP 全对账**（窗口 = 2026-12-03T22:30Z 至今；图形会话已解锁，上一轮盲区须补上） | `reports/d10-monitor-20261204-b.md`、`TASKS/dim/D10.md` | `gate.sh --lane a` |
| **B** | reviewer | 机器人评审 f 轮全扫（sashiko/lkp/syzbot；含新系列 `15051099` 的 patchwork 面补核） | `reports/bot-review-sweep-20261204-b.md` | `gate.sh --lane b` |
| **C** | worker | §7 漂移件 rebase 备料：M8 mdss v6（drift×2）/ P3 gamma LUT / M11 pstore / M1-U6 q6v5_pas 四件在 `drm-misc-next`、`torvalds@master` 上重放 | `patches/upstream/rebase-20261204/`（新目录）、`archive/20261219-reports-old/upstream-rebase-prep-20261204.md` | `gate.sh --lane c` |
| **D** | worker | G4 工具债：`scripts/bot-review-check.py` 加「按 patchwork 全量 series 反查」模式（新系列不进缓存 ⇒ 恒「未核」），带回退与反例自测 | `scripts/bot-review-check.py`、`archive/20261219-reports-old/bot-review-series-backfill-20261204.md` | `gate.sh --lane d` |
| **E** | researcher | T100 归属取证：OSK 面（`ns 'osk'`）为何在 draggable 表里恒 NULL —— stevia/phoc 两侧代码取证，给「该在哪一侧注册」的结论 | `archive/20261219-reports-old/t100-osk-draggable-20261204.md` | `gate.sh --lane e` |

并发 5（主机侧；无编译、无设备访问）；**不需要 build-slot / mem-slot**（C 只做 `git apply --check` + 静态 diff，
若确需起 worktree 编一个小目标，先 `build-slot take y700-elden:rebase-prep --jobs 4` 并报给 L0）。

### 2b. lane F（L0 实测发现后追加，2026-12-04 08:55 CST）

实测：`send-preflight.sh --series patches/upstream/drm-panel-failed-state-v5-20261204` = **G1 FAIL**，
根因是**树选错**而非补丁坏 —— 该系列 `BASELINE.tsv` 的 `tree_ref` = `drm-misc@drm-misc-next`（blob `26d93785…`），
而 `send-preflight.sh` 的 `BASE_TAGS` 恒 `v7.3.6-base v7.3.6`（mainline）；两树 `drm_panel.c` 已分叉（next 缺
`drm_panel_bridge_add_typed()` 等）⇒ DRM 系系列**结构性假红**，绿 receipt 拿不到，panel core v2 的申请单
也因此缺 preflight（`To 0 / Cc 0`）。

| lane | 角色 | 域 | 文件边界 | gate |
|---|---|---|---|---|
| **F** | worker | 取一棵可复现的 `drm-misc-next` 树（filtered + sparse：只 `drivers/gpu/drm` + `include/drm`），核 blob 与 `BASELINE.tsv` 一致，再用 `send-preflight.sh --tree <该树>` 重跑并给 receipt | `scripts/fetch-drm-misc-next.sh`（新建）、`archive/20261219-reports-old/drm-misc-next-tree-20261204.md`（新建）；**不改** `scripts/send-preflight.sh`、不改 `patches/upstream/**` | `gate.sh --lane f` |

F 的硬约束：网络一律走默认代理 env（诊断可 `--noproxy '*'` 对照但结论要两条都测）；每条 `git`/`curl` 套
`timeout -k`；树落 `~/elden-cache/src/drm-misc-next`（**不入仓**），磁盘 > 8 GB 就停下报 L0；
**若拿不到树**，如实写 rc 与失败命令，并把「G1 树选择应从 `BASELINE.tsv.tree_ref` 推导」写成一条待立项（不自行放宽 G1）。

### 2c. lane G（L0 实测发现后追加，2026-12-04 09:0x CST）

实测：`send-approval.sh --request --series patches/upstream/drm-panel-failed-state-v5-20261204` 把
**同分钟的阴性对照红 receipt**（`…T005544Z`，G1 FAIL）当成 preflight 结论，而两秒前的 `…T005541Z` 是 `PREFLIGHT_OK`；
另 `To 0 / Cc 0`（系列 `SEND.sh` 是 `exit 99` 占位件，收件人本来要在发时用 `get_maintainer.pl` 取）⇒ 申请单不可读。

| lane | 角色 | 域 | 文件边界 | gate |
|---|---|---|---|---|
| **G** | worker | `send-approval.sh --request`：preflight receipt 选择（优先最新 `PREFLIGHT_OK` + 并存较新 FAIL 时显式警告 + 24 h 过期标记）+ `SEND.sh` 自动探测 + 空收件人时用 `get_maintainer.pl` 出「拟收件人」 | `scripts/send-approval.sh`、`archive/20261219-reports-old/send-approval-fixes-20261204.md`（新建） | `gate.sh --lane g` |

G 的硬约束：`--approve` 语义 / 指纹计算 / `versions/send-approvals.tsv` 格式不动（指纹
`957a2ef6…` 改前改后必须相同，用改前副本对照证明）；**仍不许 `--approve`、不许发信**；`--self-test` 新增两条反例且既有用例不退化。

### 2d. lane H（用户 2026-12-04 09:2x CST 追加）：droidloom rebase 到上游最新

用户原话：「加一个子代理把本地 droidloom rebase 到上游最新，作者在问我们的 issue。交给子代理处理」。
作者 `synthia-si[bot]` 2026-12-03T09:3xZ 在三份我方 issue 下回了实质内容：`#79` 已采纳我方 `63d0443`（release 57，credited）
并解释 GLES pass 只画 bootstrap display；`#74` 要求在 **release 57** 复测，退格仍不通则要 tap+key 的 `WAYLAND_DEBUG=1`；
`#58` 已采纳 `runuser` 路径修（`e22c6ff`）。

| lane | 角色 | 域 | 文件边界 | gate |
|---|---|---|---|---|
| **H** | worker | 上游现查 → `~/src/droidloom` 建 `elden-rebase-<ver>` 分支 rebase → 本地改动逐条「保住/退役/改写」→ 交叉编件（build-slot）→ 出上机验收包 + 三份 issue 回复要点 | `patches/local/droidloom-<ver>/`（新目录）、`out/droidloom-<ver>/`（新目录）、`reports/droidloom-rebase-<ver>-20261204.md`（新建） | `gate.sh --lane h` |

H 的硬约束：**不上机、不发帖、不 push**（`#74` 的复测必须先在设备上拿到 release 57 读数，回复由 L0 带证据发）；
上游 57 已含的本地改动（`63d0443` / `e22c6ff`）必须退役并标注「上游已含」，重复保留即判红；
补丁集每条带退役判据；编件前 `build-slot take y700-elden:droidloom-rebase`。

## 3. 复核安排（全局规则 7）

| 产出 | 复核者 | 方式 | 必报 |
|---|---|---|---|
| A/B/C/D/E | L0 派 1 条 **reviewer** 汇总 lane（非产出方） | 同一 gate 独立重跑 + 抽样复跑（每条 lane 抽 1 个数字指回命令） | gate rc、抽样命令读数、越界件清单 |

L0 只核 4 个廉价锚点：越界 diff（`git status --porcelain`）/ gate rc / 产物路径 + sha256 / 抽样一行数字。

## 4. 每个 lane 必含

- **A**：窗口起止 UTC、逐对象「与本轮前增量」、人类来信逐封定性、需我方动作逐条（外发类标「需批」）、
  **IMAP 三文件夹 UID 起止读数**（INBOX/Junk/Sent，起始 `2026-12-03T14:15:05Z`）、**明确写「本轮零外发」**；
  keyring/IMAP 若仍失败，如实写失败命令与 rc，不许拿 lore 面冒充邮件面。
- **B**：`--self-test` rc、全扫 rc 与含义、[High] 逐条判真伪带 `文件:行号`、未处理/未核计数；**新系列 `15051099` 单独一节**。
- **C**：每件给「基线 commit + `git apply --check` rc + 重放后 sha256 + 冲突清单（逐 hunk）」；
  冲突件不许「凭猜」改写，给分包方案（保留/拆/降级）与「发送时机」一行（12-09/12-10 未到期 ⇒ 只备料）。
- **D**：新模式的**反例**（patchwork 面查到一个不在缓存的 series ⇒ 必须能被点名，而不是恒「未核」）；
  `--self-test` 既有用例不许退化（记录改前/改后用例数与 rc）；默认行为不变（不显式开关时不联网批量拉）。
- **E**：结论必须落到「哪一侧 + 哪个函数/表 + 修法一行」，附 `文件:行号`；判不了就写「判不了 + 缺什么」。 

## 5. L0 自带工作面（不派子代理）

1. `scripts/send-approval.sh --request --series patches/upstream/drm-panel-failed-state-v5-20261204` ⇒ 生成待发摘要，
   呈给用户（**不 `--approve`、不发**）。
2. 设备面只读核查（`device-ctl` 读 + `systemctl --failed`），核第六轮收尾的设备安全态仍成立；
   **任何写盘/上机动作本轮不做**（T82 0001/0003+0004 落地要用户在场）。
3. 收尾：`check-doctor --fast` FAIL=0、`reports-orphan-check`/`reports-index` 现查、INDEX §0 追加本轮块。
