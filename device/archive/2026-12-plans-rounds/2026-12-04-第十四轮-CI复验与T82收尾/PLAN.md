# PLAN: 2026-12-04 第十四轮 — Mobian CI 复验 + 常设两面 + bot key 债 + T82 两件收尾

> 生成器：`scripts/round-new.sh`（骨架）；判据已填进 `gate.sh`，未填即红。
> 需求 = 用户 2026-12-04 21:2x「可以提交，然后规划任务并派发」（提交已完成：`326475258e` 已推 origin+github）。
> 派发入口 = `python3 scripts/pending-queue.py`（due=0 / scheduled=4 / conditions=6 / open=10）+ `TASKS/NEXT.md` §4.0a 的 🟡 行。

## 0. 开工实测（父代理，2026-12-04 21:2x CST）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `326475258e`，worktree clean，origin/github 均已同步 | `git status -sb` / `git log --oneline -1` |
| 设备 | 在线 Linux，在机 **vk200**（`uname -r 7.3.6-debug-vk189-suspend-ga6726a2def8f`，与 `out/boot-elden-vk200.img` 同 UTS）、`phoc`=1、`systemctl --failed` 空、`card0-DSI-1 connected`、uptime 5:29 | `scripts/device-ctl who` + `ssh` |
| 主机负载 | LOAD OK：28 核 load 7.55、busy 7%、mem 可用 58%（可申请 16.9 GB）⇒ 建议 `-j18` | `pi-load --brief` |
| 构槽 | 剩余 26（无在跑） | `build-slot avail` |
| 待批台账 | due=0 / scheduled=4（B1–B4 均 12-09/10 才到期）/ conditions=6 | `python3 scripts/pending-queue.py --brief` |
| Mobian CI | fork 上最新 pipeline **1229766 running**（2026-12-04T12:22Z 创建，ref `mobian-sm8750-7.2` / sha `064079b8`） | salsa API `pipelines?per_page=3` |

判断：**本轮不起内核构建、不动设备写盘**（用户主机在跑游戏，且本轮任务全是只读/文档/补丁备料）。

## 1. lane 表

| lane | 角色 | 文件边界（互斥） | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| a | researcher | `archive/20261219-reports-old/t106-mobian-ci-recheck-20261204.md` | `gate.sh --lane a` | 无 | 无（只读 API） |
| b | researcher | `reports/d10-monitor-20261204-i.md`、`reports/bot-review-sweep-20261204-i.md` | `gate.sh --lane b` | 无 | 无（联网只读） |
| c | worker | `scripts/bot-review-check.py`、`versions/bot-review-handled.tsv`、`archive/20261219-reports-old/bot-review-key-migration-20261204.md` | `gate.sh --lane c` | 无 | 无 |
| d | worker | `patches/upstream/wcn7861-bt-binding-20261204/`、`archive/20261219-reports-old/t82-wcn7861-bt-binding-20261204.md` | `gate.sh --lane d` | 无 | 无 |
| e | worker | `archive/20261219-reports-old/t82-wontfix-binding-decisions-20261204.md` | `gate.sh --lane e` | 无 | 无 |
| f | researcher | `archive/20261219-reports-old/droidloom-61-62-rebase-20261204.md`（+ `~/src/droidloom` 分支 `elden-rebase-61/62`） | `gate.sh --lane f` | 用户 21:5x 追加 | 无（主机侧 git） |
| g | worker | `archive/20261219-reports-old/wcn7861-bt-binding-device-20261204.md`、`reports/g-wcn7861-binding-20261204/`、`out/mail-20261204/wcn7861-bt-binding*` | `gate.sh --lane g` | 用户 22:2x 追加（编译+上机+草稿） | 设备锁（device-job）+ 构建槽 |
| P（父代理） | 收口 + 复核 | `TASKS/NEXT.md`、`INDEX.md`、`TASKS/next/T82.md`、`.pi/pending/ledger.jsonl` | `bash scripts/close-txn.sh` | a–e | 设备串行锁 |

## 2. 各 lane 判据要点

- **a（T106 / 台账 D8）**：给 pipeline **1229766**（及同 ref 最新一条）的真实状态与 job 清单；首错原文逐字（若仍红）；绿则给出「哪个 job 证明 `host architecture arm64`」+ 收口建议（D8/T106 可否结项）。只读 salsa API，README 声明 `--noproxy '*'` 口径。
- **b（常设两面）**：D10 窗口按实际写（**禁 `sleep` 凑时长**），四面给「新增 / 需动作 / 命令」；bot 全扫给 `rc` + `--self-test` + 未处理计数，与上一轮 h 轮读数对照。零外发。
- **c（bot key 迁移债）**：`--key-migration-audit` 的 legacy-only 条数从现读数收敛到 0（或逐条给出「不可机械迁移」的理由表）；新增 `--migrate-keys`（默认 dry-run，`--write` 才落盘，`--self-test` 覆盖 dry-run 不改台账）；台账只增行不改旧行。
- **d（T82 D07 `qcom,wcn7861-bt`）**：按 `Documentation/devicetree/bindings/bluetooth/` 现规范出 1 枚 binding（commit message 过 `scripts/msg-style-check.py`），**只备料不投**；给出「为何无任何上游系列」的查重证据（lore/patchwork 关键词计数）。
- **e（T82 5 条 wontfix-binding）**：D09/D10/D30/D31/D32+D33 逐条给「联合系列（驱动+binding 一起走）vs 驱动内置表 vs 不做」的裁决与证据指针；不写补丁、不改代码。

## 3. 不改动声明

- 不投任何上游件（`§7` 逐次批准仍有效）；不开 MR/issue；不发邮件。
- 设备串行由机械脚本保证（2026-12-04 用户裁定：旧口径「需设备一律主会话」作废）：`scripts/device-job.sh` / `device-lock.sh`；lane g 例外地被授权做**零写盘 `fastboot boot`** 上机验证，禁止刷任何槽。
- 不做上游树/内核构建；不改 `patches/upstream/` 既有系列内容（只新增 `wcn7861-bt-binding-20261204/`）。

## 4. 复核安排（全局规则 7：不压 L0）

| 产出 lane | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| a–g | 父代理（L0 四锚点） | 独立重跑 `gate.sh --lane <id>` + 抽样现查（pipeline 现态 / bot rc / dry-run 两态 / msg-style / 5 条 id） | 退出码 + 关键数字 |

**阴性对照（门必须会红）**：gate 内置反作弊断言 —— 对每条 lane 都有「故意造坏 ⇒ 红」的截面检查（a：缺 API 命令行的桩报告；b：rc 与现跑不一致；c：`--write` 后台账 sha 不变；d：缺 `$id:` 的 binding 桩；e：缺 1 条 id 的桩；f：缺 62/base/rebase 的桩；g：缺 CHECK_DTBS/回滚/hci 的桩）。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-04 21:3x | — | 骨架生成 + 判据填写 | `scripts/round-new.sh` + 本轮 5 lane 边界 |
| 2026-12-04 21:3x | — | 本轮不派设备 lane / 不编译 | 用户主机在跑游戏；本轮任务全为只读/备料 |
| 2026-12-04 22:2x | g | 追加 lane g（用户指定）：binding 编译门 + 零写盘上机 + 邮件草稿 + 回滚手段 | 用户原话「让他编译+上机+生成邮件草稿+可复现证据+回滚手段」 |
| 2026-12-04 21:5x | f | 追加 lane f（用户指定）：droidloom 上游取证 + rebase 61/62 可行性 | 用户原话「派一个子代理负责 droidloom 相关的上游提问，尤其是取证+能否 rebase 到 61 测试」 |
