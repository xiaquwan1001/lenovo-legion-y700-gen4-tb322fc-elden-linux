# PLAN: 2026-12-04 第八轮派发（分层派发：L0 → 4 条主题 L1 → 各 L1 自派 worker + 自复核）

需求原文：`规划任务并派发。分主题派一级子代理，让子代理派具体执行代理，返回的结果先由一级子代理复核，最后精简内容上报父会话。父会话可以在批次之间再次派发验收子代理。`
L0 = 父会话（只做调度/裁定/门 + 设备面串行）；L1 = 4 条主题 lead（researcher/worker，`allowNestedSubagents: true`）；L2 = 各 lane 自派的 2–3 个 worker。

**上下文纪律（本轮新要求）**：L2 产物全部落盘（`reports/` + 脚本/补丁），L1 只向 L0 回 **≤20 行回执**（gate rc / 关键读数 / 越界清单 / 待裁事项）；
L0 不读 L2 全文，只核 gate + 4 个廉价锚点；批次之间 L0 另派 **reviewer** 型验收 L1 独立重跑（不与产出方同源）。

## 0. 开工实测（L0，2026-12-04 10:3x CST / 02:3x UTC）

| 项 | 读数 | 命令 |
|---|---|---|
| 设备 | 在线 Linux `7.3.6-debug-vk189-suspend-ga6726a2def8f`，up 37 min；ssh `192.168.7.1` 通 | `scripts/device-ctl who` + `ssh … uptime -p` |
| adb | 只有他人机 `MDX5T20730009849`（P40pro，禁写） | `adb devices` |
| cell | `Android is ready`（`droidloomctl status` 会先阻塞到 250 s，见 lane C） | `ssh … 'timeout 15 droidloomctl status'` |
| 内核 COMPAT | `CONFIG_COMPAT=y`、`CONFIG_COMPAT_32BIT_TIME=y` ⇒ 32 位 ABI 有内核支持（T105 决策②的取证半边） | `ssh … 'zcat /proc/config.gz \| grep CONFIG_COMPAT'` |
| 槽位 | 0 在跑，可用 `-j26` | `build-slot status` |
| 磁盘 | `/` 244 G 可用（73% 用） | `df -h /home` |
| 工作区 | 5 项未提交（T105 台账 + 第七轮报告）| `git status --porcelain` |
| 门 | `check-doctor --fast` FAIL=0（WARN 存量：t84 worktree / coresight 台账 / 子门墙钟） | `bash scripts/check-doctor.sh --fast` |

## 1. 目标与验收

- 一句话：4 条主题 lane 各自「L1 拆→L2 执行→L1 复核→≤20 行回执」，覆盖常设两条（D10 / 机器人评审）+ 上游化门债 + droidloom 58 主机取证 + T105 ATL P0；设备面（T101 调试镜像上机、droidloom 58 official-only 对照）由 L0 串行做。
- 全局 gate：`bash .pi/plans/2026-12-04-第八轮-派发/gate.sh`（rc=0）
- **禁止（对全部 lane）**：任何外发（`git send-email` / `git push` / `glab`/`gh` 写 API / `curl -X POST` / issue 评论）；
  改动 `TASKS/UPSTREAM.md` / `TASKS/G1.md` / `TASKS/G2.md` 状态行（归 L0）；改动在飞系列既有 `.patch` 内容（只许新建目录）；
  碰设备（ssh/adb/fastboot 一律 L0 独占，会锁冲突）；跑 `scripts/vk-identity.py`；`pkill -f` 自匹配写法。

## 2. lane 表（L1 主题 → L2 worker）

| L1 | 标签/模型 | 主题 | L2 worker 拆分 | 产物边界 | L1 回执必含 |
|---|---|---|---|---|---|
| **A** | researcher `custom.ustc-pool/ustc-dsf` | 通信与上游评审（常设） | A1 D10 i 轮；A2 机器人评审 g 轮全扫；A3 `bot-review-check.py` 空 body 误报（P2-2）+ key 迁移债机检 | `reports/d10-monitor-20261204-c.md`、`TASKS/dim/D10.md`、`reports/bot-review-sweep-20261204-c.md`、`scripts/bot-review-check.py`、`archive/20261219-reports-old/bot-review-tooling-20261204.md` | 窗口 UTC / 零外发 / self-test rc / 需批条目数 |
| **B** | worker `custom.ustc-pool/ustc-glm` | 上游化门与基线债 | B1 preflight G1 树自 `BASELINE.tsv.tree_ref` 推导；B2 blob 基线补齐清单（只出清单）；B3 T101 调试镜像出件 | `scripts/send-preflight.sh`、`scripts/upstream-blob-drift.sh`（B2 只读可不动）、`archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md`、`archive/20261219-reports-old/upstream-blob-baseline-plan-20261204.md`、`out/t101-dbg-20261204/`、`archive/20261219-reports-old/t101-debug-img-20261204.md` | self-test 改前/改后 / 清单条数 / 镜像 sha + 「L0 怎么上机」一行 |
| **C** | worker `custom.ustc-pool/ustc-glm` | droidloom 58 主机侧取证（设备面归 L0） | C1 判据工具缺陷修（`grim` 格式 / `droidloomctl status` 250 s 阻塞 / 固定 25 s 等待）；C2 base 代次疑点 + vendor-only 变体；C3 三份 issue 回复要点（不发） | `scripts/droidloom-58-upgrade.sh`、`scripts/droidloom-58-vendor-only.sh`（新）、`archive/20261219-reports-old/droidloom-58-prep-20261204.md`、`archive/20261219-reports-old/droidloom-issues-reply-prep-20261204.md` | 脚本 `sh -n` / 判据改动逐条 / 官方-only 与 vendor-only 执行单行命令 / 零上机声明 |
| **D** | worker `custom.ustc-pool/ustc-glm` | T105 ATL P0 自编链（≈10 GB 磁盘、长编） | D1 wolfSSL(`--enable-jni`)+bionic_translation；D2 art_standalone；D3 ATL 本体 + demo APK | `scripts/atl-p0-build.sh`（新）、`archive/20261219-reports-old/t105-atl-p0-20261204.md`、`out/atl-<date>/`（产物/日志，不入仓） | 4 步各自 rc / `dalvikvm --help` 与 `android-translation-layer --help` 读数 / 出窗判据（拿不到就 SKIP + 原因） |

并发 4 个 L1（主机侧，预算内）；D 起编前 `build-slot take y700-elden:T105-p0 --jobs 8`、收工 `drop`；大内存步骤走 `mem-slot`。
设备面 = L0 串行：T101 调试镜像 `fastboot boot`（零写盘）+ droidloom 58 official-only/vendor-only 对照（带自动回滚）。

## 3. 复核安排（全局规则 7，本轮重点：不压 L0）

| 产出 | 复核者 | 方式 | 必报 |
|---|---|---|---|
| A1–A3 / B1–B3 / C1–C3 / D1–D3 | **各 L1 自己**（先做，产物落盘后） | 同 gate 独立重跑 + 抽样 1 个数字指回命令 + 越界 `git status` | 写进各 lane 报告末节「L1 复核」 |
| 四条 lane 汇总 | L0 在批次间隔派 **1 条 reviewer L1**（非产出方） | `gate.sh` 全跑 + 每条 lane 抽 1 个数复跑 | ≤20 行：gate rc / 抽样读数 / 越界 / P0-P1 计数 |

L0 只核 4 个廉价锚点：越界 diff（`git status --porcelain`）/ gate rc / 产物路径 + sha256 / 抽样一行数字。

## 4. 收尾（L0）

`check-doctor --fast` FAIL=0；`reports-index.py --check` + `reports-orphan-check.py --check` 现查；`INDEX.md` §0 追加本轮块；`TASKS/` 相关行与 `TASKS/next/T105.md` 状态更新（只 L0 动）。
