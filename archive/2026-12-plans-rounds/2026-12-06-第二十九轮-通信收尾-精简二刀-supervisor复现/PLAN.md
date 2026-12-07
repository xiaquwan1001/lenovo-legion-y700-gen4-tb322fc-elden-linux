# PLAN: 2026-12-06 第二十九轮（第二轮派发）— 通信收尾 / 精简二刀 / supervisor 可复现

> 本轮 = 用户「整理一下，然后派发一轮；去掉已完成的 lane（a/b/c/d/e），只做剩余 + 新增项」。
> **已完成、不再派**：第二十八轮 lane a（仓库精简）/ b（频率防重）/ c（目标复核）/ d（ATL）/ e（limbus 取证）。
> **仍在跑（不重复派）**：第二十八轮设备链 **f（droidloom 代次）→ g（自动化验收）**，由原 workflow 续跑。
> **外发仍是硬禁区**：本轮不跑 `SEND.sh --send` / `send-approval` 批准 / `mailctl` 发信 / SMTP 探针，不产生 `SENT.md`。

## 0. 开工实测（父代理，2026-12-06 12:0x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD=`c3bb6f0a1b` + 28 轮未提交产物；工作区有 a–e 的产物 | `git status --porcelain` |
| 门 | `reports-index --check` rc=0（1187 篇）、`reports-orphan-check --check` **0 孤儿**、`docs-health` **0 FAIL** | 同命令 |
| 盘 | 181→182 G 可用（28 轮 a 回收 1.3 GB） | `df -h .` |
| 设备 | f 正在用（设备链第 2 棒）；g 排队 | `subagent status` |

## 1. lane 表（3 条，全部主机侧；不与 f/g 抢设备）

| lane | 内容 | 文件边界 | gate |
|---|---|---|---|
| **a** | 通信收尾（零外发）：把 28 轮 b/c 的发现落成**可执行修正** —— 在飞 `SEND.sh` 的 3 处缺收件人 / 1 处多发列表 / 5 处规范地址；7/8 系列缺 `BASELINE.tsv` 的结构性 preflight rc=2；`mail-draft-check.py` 空绿（缺 To 时 SKIP） | `patches/upstream/*/SEND.sh`、`patches/upstream/*/BASELINE.tsv`、`scripts/mail-draft-check.py`、`out/mail-close-r29/`、`reports/mail-comm-close-r29-20261206.md` | `gate.sh --lane a` |
| **b** | 精简第二刀 + 文档收口：`reports/artifacts` 重复/老件压缩、`reports/` 同题日更序列合并（只动最新保留 + git 可还原声明）、`.pi/plans` 孤儿归档；再跑 index/orphan/docs-health | `reports/artifacts/`、`reports/*.md`（仅同题序列的旧篇）、`archive/topics/`、`out/repo-slim2-r29/`、`reports/repo-slim2-r29-20261206.md` | `gate.sh --lane b` |
| **c** | droidloom supervisor 可复现构建（limbus 下一轮单键实验的前置）：定位在役 `0f175d5c…` 3 164 608 B 的构建配方（树提交 + 补丁 + 交叉编参数），做成可复跑脚本与差异说明 | `scripts/droidloom-supervisor-repro.sh`、`out/droidloom-supervisor-repro/`、`reports/droidloom-supervisor-repro-r29-20261206.md` | `gate.sh --lane c` |

## 2. 判据要点（机器部分见 `gate.sh`）

- **a**：`send-targets.tsv` 至少 3 个系列 `fixed=Y`（elden-dts / m8-mdss / aw88461）；`mail-draft-check.py --self-test` 新加且 rc=0（含「缺 To 必须红」NEG）；`baseline.tsv` ≥4 行且 `tree_ref` 非空；报告声明**零外发**；`out/mail-20261206*/SENT.md` 不得存在。
- **b**：`reclaim2.tsv` 合计 **≥300 MiB**（df 前后差值同向）；`reports-index --check`/`orphan --check` rc=0、`docs-health` 0 FAIL；**无 git 跟踪文件删除**（`git status` 不得有 ` D `）；每件压缩件留 `.sha256` + 还原命令。
- **c**：`scripts/droidloom-supervisor-repro.sh --self-test` rc=0；`build/sha256.txt` 在；**要么 sha 前缀 = `0f175d5c`（逐字节复现）**，**要么** `diff.tsv` 逐类解释差异且报告写 `ROOTCAUSE:`（为何复现不出）；不改在役件、不上机、不写设备。

## 3. 边界

- 不改 `TASKS/README.md`、`INDEX.md`、`PITFALLS/*`、`DEVICE/*`、`RESOURCES/*`（父代理收口同步）。
- 不发邮件、不改草稿正文、不改 `send-approval` 状态。
- b 只删/压**未跟踪**件与「同题序列里已被最新篇取代的旧报告」；任何入库 md 删除须逐条给出 `git show` 可还原证明，且不许删被 SSOT 引用的篇。
- c 主机侧只读源码/工具链；可在 `out/` 下构建，不碰设备的 `/usr/bin/droidloom-supervisor`。

## 4. 复核（父代理）

| lane | 复跑 | 抽样 |
|---|---|---|
| a | `gate.sh --lane a` | 抽 1 个 `SEND.sh` 的 To/Cc 与 `targets.tsv` 修正前后对照；抽 1 个 `BASELINE.tsv` 的 tree_ref |
| b | `gate.sh --lane b` + `du` 复算 | 抽 2 件压缩件 `sha256sum` 与 `.sha256` 对照；确认删除件在 git 可还原 |
| c | `gate.sh --lane c` | 亲自 `sha256sum` 产物；抽 `diff.tsv` 两行与报告解释对照 |

## 5. 结果（收口时填写）

### 派发记录（2026-12-06 12:1x CST）

- workflow run = `c367b281-4525-470e-9606-959782b21860`；脚本 `dispatch.js`；3 条主机 lane（a/b/c）并行。
- 第二十八轮设备链 f/g 继续在旧 workflow（`36e34f84`）里串行，不重复派、不抢设备。
- 子代理 = `worker`（tools inherit），model = `custom.ustc-pool/ustc-dsf`。

## 5.1 结果（2026-12-06 13:0x CST，父代理独立复跑）

| lane | gate rc | 关键读数（父代理复跑/抽样） |
|---|---|---|
| **a** | **0** | 9 处收件人修正（3 缺 + 1 多 + 5 规范）；`SEND.sh` diff 只有 `TO=`/`CC=` 行（3 件，+5/−5）；7 份 `BASELINE.tsv`；`mail-draft-check --self-test` **11/0**（含缺 To 必红）；4 封 ping 仍 rc=0；无本轮 `SENT.md` |
| **b** | 初跑 **1**（orphan 跨 lane）→ 修后复跑 0 | df 实测 **−572.0 MiB**；reclaim2 **589.9 MiB**/203 行；200 件 zstd 完整性 `checked=200 bad=0`；`reports/artifacts` 1.6G→1.1G；无跟踪文件删除。**父代理抽审发现 3 行 hardlink restore 命令因随后压缩而失效，已 resume lane b 修** |
| **c** | **0** | 在役件逐字节复现：`0f175d5c…` / **3 164 608 B**（父代理亲自 `sha256sum` 一致）；ROOTCAUSE = **链接器**（rust-lld vs GNU ld），`--self-test` rc=0；未上机 |

父代理同轮：
- 补 `TASKS/sessions/2026-12-06-第二十九轮-第二轮派发收口.md` 指针，orphan 3→1（仅剩仍在跑的 f 报告）。
- 复核 lane a 只改了收件人面：`git diff patches/upstream` 仅 `TO=`/`CC=` 行；`mail-draft-check` 自检含 7 条 NEG。
