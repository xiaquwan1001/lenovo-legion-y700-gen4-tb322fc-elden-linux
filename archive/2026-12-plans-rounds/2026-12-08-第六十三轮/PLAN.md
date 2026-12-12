# 第六十三轮（2026-12-08）— 全主机侧 lane 布局

> 背景：设备在用户手上（**本轮零设备动作**：不 ssh、不 adb/fastboot、不写设备）；
> 发信频率门未到（最近一次实投 = 2026-12-08T00:39:32Z aw86927 v5；下一窗 = 12-09T00:0xZ 测试者回信，
> 之后 12-10 Konrad 回信、12-11..17 七封 ping）⇒ **本轮零外发**，只做「回头检查过去的信」。
> 起点 = `git rev-parse HEAD` 现取；lane 之间文件互斥，L0 只裁不写。

## lane 表

| lane | 标签 | 范围（边界） | 产出（唯一写入面） | gate | 资源槽 |
|---|---|---|---|---|---|
| **A 过去的信审计** | worker | 只读 `out/mail-2026*/`、`patches/upstream/*/logs/sent-*.txt`、`SENT.md`；可改 `scripts/msg-style-check.py`（+自测）与新增技能片段 | `reports/mail-style-audit-20261208.md`、`scripts/msg-style-check.py` | G-A | 无 |
| **B 仓库精简执行** | worker | 只动 `.pi/plans/2026-12-02-仓库精简清单.md` 的 A 类（A1–A9），**禁**碰 `out/` 镜像、`backup/fw`、`reports/artifacts`、git 历史 | `logs/` 归档件、`packaging/debian/.work` 删除、`reports/repo-slim-exec-20261208.md` | G-B | 无（磁盘 IO，非 CPU 预算内） |
| **C 通信/机器人巡检** | researcher | 只读网络：`scripts/mailctl.py` **只读拉信**、`scripts/bot-review-check.py --series-dir patches/upstream --cache-ttl 1800`、`scripts/pending-queue.py --due`；**不回复不外发** | `reports/comm-lane-r63-20261208.md` | G-C | 无 |
| **D 门禁体检（只诊断）** | reviewer | 只读：`bash scripts/check-doctor.sh`（ALL 档）、`docs-health --brief`、`scripts/check-doc-assets.sh`；**不改脚本/文档** | `reports/gate-health-r63-20261208.md` | G-D | 无 |

## 互斥声明

- A 只写 `scripts/msg-style-check.py` 与自己的报告；B 只写 `logs/`、`packaging/debian/.work`、自己的报告；C/D 只写各自报告。
- 全体**禁**：`git commit`/`git gc`、`TASKS/README.md`、`INDEX.md`、`PITFALLS/README.md`、`.pi/pending/ledger.jsonl`、任何外发命令（`send-mail-ustc.py`、`git send-email`、`gh`/`glab` 写操作、`send-approval.sh --approve`）。
- 设备面全体禁：`ssh 192.168.7.1`、`adb`、`fastboot`、`scripts/device-job.sh`。

## 判据（L0 只核这 4 个廉价锚点 + 各自 gate 退出码）

1. `git status --porcelain` 无越界文件（只允许上表产出面）。
2. `bash .pi/plans/2026-12-08-第六十三轮/gate.sh` 退出码 0。
3. 四份报告存在且 mtime 在本轮窗口内。
4. 抽样 read 每份报告 §0 结论行，数字能指回命令。

## 验收（每 lane 一句）

- **A**：给出「已发信逐封长度/分位/违规项」表 + `msg-style-check.py --self-test` 全绿（例数 ≥22）+ 至少 1 条本轮新发现的检查器漏判（或显式「0 条漏判」并给阴性对照）。
- **B**：回收量按 **A 类跨轮累计**口径判（≥1.0 GB），不按单轮 800 MB 硬凑；每件都有验证命令输出；`git status --porcelain` 仍不含被删件。
  **2026-12-08 L0 裁定**：单轮实测 **706 M**（logs 113 + `packaging/debian/.work` 496 + triage-trash 97）；A1/A2 的 147 M + 135 M 已在第九轮（`logs/archived-20261204/forensics-20261120-21.tar.zst`）归档删除 ⇒ 跨轮合计 ≈995 M，与清单预估 1.0–1.1 GB 一致。判据按累计口径解释，**不为凑数动 B/C 类**。
- **C**：三入口原始 rc + 计数（人类新信 n、bot [High] n、到期台账 n）。
- **D**：`check-doctor` FAIL 数、WARN 分级清单、`docs-health` 0 FAIL 与否；每条待修项给「可自主 / 需人」。
