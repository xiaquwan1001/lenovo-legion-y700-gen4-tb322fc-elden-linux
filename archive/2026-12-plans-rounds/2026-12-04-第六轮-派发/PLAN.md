# PLAN: 2026-12-04 第六轮派发（无人值守，允许上机）

需求原文（projects.conf）：`按照新的项目要求规划任务并派发；可以上机`
L0 = 父会话（本文件 + `gate.sh` + 裁定 + 复核）；L1 = 4 条域级 lane；设备面由 L0 串行执行。

## 0. 开工实测（L0，2026-12-04 06:0x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 设备 | 在线 Linux `7.3.6-debug-vk189-suspend-ga6726a2def8f`，**本轮开始时已重启（up 2 min，boot 06:00:59）** | `scripts/device-ctl who` + `ssh root@192.168.7.1 uptime -p` |
| cell 出网 | 重启后 `droidloom-cell-net.service` = active(exited)、`NRestarts=0`、`check 全绿（① 路由 ② 出网 ③ adb）` | `systemctl status droidloom-cell-net`、`journalctl` |
| adb 侧 | 只有 droidloom cell `10.177.0.2:5555`（本机容器）；他人机 `MDX5T…` 不碰 | `adb devices` |
| 门 | `check-doctor --fast` = **FAIL=0 WARN=3（存量）** 3.57 s | `bash scripts/check-doctor.sh --fast` |
| 工作区 | 有 2 改 + 11 未跟踪（上一轮 blob 漂移门禁的未提交件） | `git status --porcelain` |

## 1. 目标与验收

- 一句话：按「新要求」= 常设 D10 通信巡检 + 机器人评审必扫 + 上游化推进 + 工具缺口，派 4 条主机 lane；设备面由 L0 做 T102 收口取证与（若 lane C 给出候选）T82 0003 复测。
- 全局 gate：`bash .pi/plans/2026-12-04-第六轮-派发/gate.sh`（rc=0）
- **禁止**：`patches/upstream/**/*.patch` 内容改动（只读 `git apply --check`）；`TASKS/UPSTREAM.md`、`TASKS/G1.md`、`TASKS/G2.md` 状态行（归 L0）；任何外发（`git send-email` / `git push` / `glab`/`gh` 写 API / `curl -X POST`）；子代理碰设备（设备面 = L0 独占，避免锁冲突）。

## 2. lane 表

| lane | 角色 | 域 | 文件边界（只许写这些） | gate | 依赖 |
|---|---|---|---|---|---|
| **A** | researcher | D10 通信只读巡检（g 轮，窗口 = f 轮结束至今） | `reports/d10-monitor-20261204-a.md`、`TASKS/dim/D10.md` | `gate.sh --lane a` | — |
| **B** | reviewer | 机器人评审全扫 e 轮（sashiko/lkp/syzbot） | `reports/bot-review-sweep-20261204.md` | `gate.sh --lane b` | — |
| **C** | researcher | T82 `0003` 判 FAIL 的根因：新增 10 条 `arm-smmu … cbfrsynra=0x800 cb=14`（stream 0x800）从哪来 + 修正候选补丁 | `archive/20261219-reports-old/t82-0003-smmu-stream-20261204.md`、`patches-userland/dt-fixdts-20261203/0004-*.patch`（**新建**） | `gate.sh --lane c` | — |
| **D** | worker | T80 两条工具缺口：`device-ctl kill-by-name` + `a11y-click`（extents→tap），各带 `--selftest` | `scripts/device-ctl`、`scripts/a11y-click.py`（新建）、`archive/20261219-reports-old/t80-tool-gaps-20261204.md` | `gate.sh --lane d` | — |

并发 4（主机侧，无编译、无设备访问）；不需要 build-slot / mem-slot。

## 3. 复核安排（全局规则 7）

| 产出 | 复核者 | 方式 | 必报 |
|---|---|---|---|
| A/B/C/D | L0 派 1 条 **reviewer** 汇总 lane（非产出方） | 同 gate 独立重跑 + 抽样复跑 | gate rc、抽样命令读数、越界件清单 |

L0 只核 4 个廉价锚点：越界 diff（`git status --porcelain`）/ gate rc / 产物路径 + sha256 / 抽样一行数字指回命令。

## 4. 每个 lane 必含

- **A**：窗口起止 UTC、逐对象「与本轮前增量」、人类来信逐封定性、需我方动作逐条（外发类标「需批」）、**明确写「本轮零外发」**。
- **B**：`--self-test` rc、全扫 rc 与含义、[High] 逐条判真伪带 `文件:行号`、未处理/未核计数。
- **C**：先给「fault 的 stream 0x800 对应哪个 SID/主控」的**静态证据**（`drivers/iommu/arm/arm-smmu/*` 报错字段含义 + 相关 dtsi 的 `iommus` 单元格 `stream-id-mask` 展开），再给（a）结论分类：`0003` 改动本身错 / 依赖缺失（缺某个 bypass 或 `qcom,smmu-500` 属性）/ 面板与 mdss 的 SID 冲突；（b）若给出候选补丁，必须 `git apply --check` + `checkpatch` + `msg-style-check` 三绿并写清基线 commit。
- **D**：`--selftest` 必须含**反例**（名字不存在时 `kill-by-name` 非 0；`a11y-click` 在无 extents 时如实 SKIP 而非假绿）；不得改动既有子命令行为（回归跑 `device-ctl selftest`）。

## 5. 第二/三波（同日追加，L0 裁定）

- **lane E（已收）**：T82 `0003+0004` 成对出件 ⇒ `out/boot-elden-t82-0003-0004-20261204.img`；父代理零写盘上机 = PASS
  （`archive/20261219-reports-old/t82-0003-0004-build-20261204.md` / `archive/20261219-reports-old/t82-0003-0004-device-20261204.md`）。
- **lane F（本波）**：T82 `0002`（删 `q6apm-dai` iommus 覆盖 ⇒ `SMR mask 0x80 out of range for SMMU (0x2)`）定性 + 候选修法或「保持原状」裁决；
  边界 = `archive/20261219-reports-old/t82-0002-smmu-smr-20261204.md` + 可新建 `patches-userland/dt-fixdts-20261203/0005-*.patch`；**不上机**（设备面归 L0）。
- **lane G（本波）**：§7 M 系列 + `archive/20261219-reports-old/pending-approvals-20261203.md` 现状刷新（只读外发面、不改状态行）；
  边界 = `archive/20261219-reports-old/upstream-status-refresh-20261204.md`。
- 两 lane 均**零外发、零设备**；gate 仍用 `gate.sh`（产物另行人工核）。
