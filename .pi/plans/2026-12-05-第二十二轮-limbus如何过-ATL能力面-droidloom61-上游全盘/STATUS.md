# STATUS（2026-12-05 18:3x CST）— 第二十二轮进行中

> 权威判据 = 同目录 `PLAN.md` §2 + `gates/_common.sh` + `gate.sh --lane <x>`。本文件给下一轮/新会话接续。

## 0. 交接表（四个 lane 已异步派发）

| lane | 需求 | child run id | 产物（gate 认的路径） |
|---|---|---|---|
| a | limbus 反作弊「如何通过」 | `679664ed-b739-41d8-862a-1bcdd48eae18` | `reports/limbus-appsealing-howto-20261205.md`、`out/limbus-howto-20261205/` |
| b | ATL 能力面补充（落地 `0xd8` 不致命化） | `be804456-1af5-4cda-9e3a-0b4c25b511e6` | `reports/atl-capability-r22-20261205.md`、`patches-userland/atl-20261205-r22/`、`out/atl-r22-20261205/` |
| c | droidloom 跟进上游 + 上机（靶 61） | `7fe87fbd-7176-411a-99fa-50bacdc773f4` | `scripts/droidloom-61-upgrade.sh`、`reports/droidloom-61-device-20261205.md`、`out/droidloom-61-r22/` |
| d | 全盘上游化进度 | ~~`eacfaf26-d21c-45cc-a4ff-9edc6dc630ea`~~（`litellm.APIConnectionError` 死，零落盘）⇒ **重派 `36aa7c33-1942-47d6-a778-43aff8786b8e`**（模型换 ustc-glm） | `reports/upstream-status-20261205.md`、`out/upstream-r22-20261205/` |

> 2026-12-05T10:30Z 记账：lane d 首轮是**传输层失败**（不是任务失败、也不是空转返回）；零证据落盘、未占用任何文件，故按「重派一次」处理，不算违反规则 21（不重试同模型）——重派已换别名。

## 0.1 已完成 lane（父代理已 L0 复核）

| lane | 结果 | 复核读数 |
|---|---|---|
| a | ✅ gate rc=0 | 属性面结案（Thread-3 读 6 `ro.*`+7 非 ro，非空值键全否证）；**修正**「严格单变量」→ 实为 2 键（incremental+fingerprint 派生）；uprobe 打通、TRACE_CLEANED；回滚 sha `0f175d5c…` |
| b | ✅ gate rc=0（**父代理收口**：子代理被 APIConnectionError 掐死） | A/B 三档证据齐（0xd8 → libunity ud2 → 0x150）；5/5 `ran_ok`；补丁 1 枚 +40/−0；门修两处误红 + 加「判据函数未定义必红」护栏 |
| d | ✅ gate rc=0 | L0 更正 4 处过期事实（进 next 非 0 / dwc3 v17 / M3-DTS 部分合入 / M10 Applied）；报告 §9 记账 |

## 1. 设备串行协议（关键）

- **lane a 先跑**（设备第一窗，`LOCK_WAIT=1800`）；lane c 先做主机侧，再等 `/tmp/elden-r22-laneA.done`（`timeout -k 5 10800` 轮询）后持锁（`LOCK_WAIT=5400`）。
- **风险点**：lane a 若被网关掐死（本机今日高频故障）→ marker 不会被 touch → lane c 空等 3 h 后写 SKIP。**处置**：父代理醒来先看 `ls -l /tmp/elden-r22-laneA.done` 与 `scripts/device-lock.sh --status`；若 a 已死且设备锁 holder pid 不存在 ⇒ 按 `scripts/device-lock.sh --help` 释放路径清理，**由父代理自己 touch marker**（并在 STATUS 记账），让 c 继续。

## 2. 收口清单（lane 回来后的 L0 动作）

1. 独立重跑四条 gate（不压 L0）：`bash gate.sh --lane a|b|c|d`；再按 PLAN §4 抽廉价锚点亲核（a：`libcovault` strings 抽 3 条 + uprobe 时间戳 + `.hkr` 现值；b：patch 内容 + 默认档 5 枚矩阵 + A/B 日志；c：release/三件 sha/回滚；d：现算 patches 计数 + 3 条树内 marker）。
2. 设备安全态：`scripts/device-ctl who`（Linux 在线）、cell `Android is ready`、`device-lock --status` = free、**最终 release 版本记进 `DEVICE/README.md` §1.1 的话先跟父代理确认口径**。
3. SSOT 同步（只有父代理能改）：`INDEX.md` §0 加第二十二轮块并改「核对日期」；`TASKS/NEXT.md` 加轮块；`TASKS/next/T57.md` 追加 AppSealing 新结论（静态清单 + 通过路线 + 未验证项）；`TASKS/next/T105.md` 追加 `0xd8` 修法与能力面矩阵指针；`TASKS/dim/D24.md` 追加 droidloom 新版上机结论；`TASKS/UPSTREAM.md` §7 换「当前一页」指针为 `reports/upstream-status-20261205.md`。
4. 生成器：`python3 scripts/reports-index.py`、`python3 scripts/gen-scripts-index.py`（新增报告/脚本不重生成会让 `check-doctor` 判红）。
5. 提交 + 推送：`timeout -k 10 1200 bash scripts/close-txn.sh --push`；然后 `git checkout -- HISTORY/`（非收敛，见上一轮）。
6. `scripts/check-doctor.sh` 收到 **FAIL=0**（WARN 逐条归类），工作区 clean。

## 3. 本轮硬线复述

零外发（四 lane 全）；设备只 a/c 两窗、零分区零槽位写入、`adb -s`、`MDX5T…` 禁碰；GUI 只 `vscreen exec lob-remake`；lane 不碰 `TASKS/**`/`INDEX.md`、不 commit/push。
