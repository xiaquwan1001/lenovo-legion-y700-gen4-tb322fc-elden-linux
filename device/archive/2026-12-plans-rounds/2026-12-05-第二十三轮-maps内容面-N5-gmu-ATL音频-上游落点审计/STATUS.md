# STATUS（2026-12-05 19:3x CST）— 第二十三轮进行中

> 权威判据 = `PLAN.md` §2 + `gates/_common.sh` + `gate.sh --lane <x>`（已填实，空产物必红、桩报告判红）。

## 0. 派发表

| lane | 工单 | child run id | 产物 |
|---|---|---|---|
| a | limbus `/proc/self/maps` 内容面只读（R2） | `35c8ab48-ad73-437c-86d4-5f5e1ebdc755` | `reports/limbus-maps-content-20261205.md`、`out/limbus-maps-r23-20261205/` |
| b | N5 `gmu` 节点形态取证（四态） | `55c1d997-6f36-49bf-9b3a-3cad2d7de60b` | `reports/n5-gmu-dt-20261205.md`、`out/n5-gmu-20261205/` |
| c | ATL 音频「出声」机判（三态 + 自检） | `9630f834-2920-4f88-b8e3-37d8dd532ac3` | `scripts/atl-audio-probe.sh`、`reports/atl-audio-r23-20261205.md`、`out/atl-audio-r23-20261205/` |
| d | **上游落点审计**（为明日 ping 决策） | `13792a6a-9277-4f98-965a-27ed201e596f` | `reports/upstream-target-audit-20261205.md`、`out/upstream-targets-20261205/` |

## 1. 设备串行协议

a（设备第一窗，`LOCK_WAIT=1800`）→ 收尾必 `touch /tmp/elden-r23-laneA.done` → b（`LOCK_WAIT=5400`，先等 marker 最多 3 h，等不到写 SKIP）。
若 a 被网关掐死：父代理按 `scripts/device-lock.sh --help` 释放陈旧锁（先确认 holder pid 不存在）并**代 touch marker**，在 STATUS 记账。

## 2. 收口清单（lane 回来后）

1. 独立重跑四条 gate + 抽锚点（a：maps 全文 3 条可疑路径 + 时间戳；b：两地址原文各 1 处 + 零写盘；c：`--self-test` 静音反例 + RMS 表；d：抽 4 项回查树状态码/maintainer/marker）。
2. 设备安全态：`device-ctl who`、cell ready、锁 free、**记最终 release**（本轮预期不变 = 55）。
3. SSOT：`INDEX.md` §0 加第二十三轮块；`TASKS/NEXT.md` 轮块；`TASKS/next/T57.md`（maps 面结论）；`TASKS/UPSTREAM.md` 缺口表 N5 状态 + §7 头「12-09 重发决策供料 = `reports/upstream-target-audit-20261205.md`」；`TASKS/next/T105.md`（音频判据）。
4. 生成器：`python3 scripts/reports-index.py`、`python3 scripts/gen-scripts-index.py`；新增 >200MB 的 out 目录登记 `versions/out-artifacts.tsv`。
5. `bash scripts/close-txn.sh --commit --push --all -m "…"`，收 `check-doctor` FAIL=0（WARN 逐条归类）。
