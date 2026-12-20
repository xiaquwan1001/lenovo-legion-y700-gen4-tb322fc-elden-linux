# 工作区索引 — TB322FC "elden"（SM8750P）

新会话入口：先读 [`README.md`](README.md) → 本文件 §0「现在一页」→ 按需进角度文档。

## 0. 现在一页

核对日期：2026-12-20。细节与证据见 [`reports/progress-consolidated-20261220.md`](reports/progress-consolidated-20261220.md)。

| 路线 | 当前状态 | 卡点 / 下一步 |
|---|---|---|
| 设备/根 | 在线 Linux，Debian forky/sid，phosh 0.59 | 传感器已恢复；`iio-sensor-proxy` SEGV（B34）待办 |
| G1 主线 + 上游化 | 封账快照 36/38（历史）；多项在飞 | aw88461 v2 已发；elden-dts v13 排 12-21；q6apm 12-22；M8 v9 / T140 待修 P1 |
| G2 安卓容器 | 主链路已通 | 开放项见 `TASKS/GAPS.md` §5 |
| G3 x86 模拟 | PoC 已失效；Steam 原生客户端曾到登录界面，当前不可复现 | 端到端未上机 |
| 拓展 UEFI | 两种形态都通 | 菜单交互目视、冷起回归非阻塞 |

**开放项**：见 [`TASKS/README.md`](TASKS/README.md) §5。
**只有人能做/能放行的事**：见 [`TASKS/HUMAN.md`](TASKS/HUMAN.md)。
**仓库/子树边界（谁可改谁只读）**：见 [`REPOS.md`](REPOS.md)。

## 1. 入口阶梯

| # | 读什么 | 说明 |
|---|---|---|
| 0 | 本文件 §0 | 最新状态摘要 |
| 2 | [`AGENTS.md`](AGENTS.md) §0 | 开工两件事与行为规范 |
| 3 | [`PITFALLS/README.md`](PITFALLS/README.md) §0 | 动手前必查 |
| 4 | [`TASKS/README.md`](TASKS/README.md) | 任务台账与进度数字唯一出处 |
| 5 | `DEVICE/` `RESOURCES/` `RUNBOOK-BRINGUP/` | 按需展开 |
| 6 | `reports/` `archive/` `SESSIONS/` `HISTORY/` | 只作证据/沿革，不当当前结论 |

## 2. 角度文件夹

| 角度 | 文件夹 | 装什么 |
|---|---|---|
| 设备状态/描述 | `DEVICE/` | 机型、固件、驱动矩阵、单元台账、存储策略 |
| 任务/进度/未解 | `TASKS/` | 唯一任务台账与进度权威；GAPS、UPSTREAM、ANDROID-COMPAT |
| 资源/资产 | `RESOURCES/` | 外部参考、本地资源、资产台账、会话检索 |
| 上机手册 | `RUNBOOK-BRINGUP/` | 从原厂到 b 槽直启 + 持久根 |
| 踩坑经验 | `PITFALLS/` | 兼容软链 → `docs/decisions/pitfalls/`（历史档案） |
| 会话档案 | `SESSIONS/` | 已冻结历史快照，新会话不进 |
| 提交史 | `HISTORY/` | 机械生成的逐提交记录 |

## 2b. 顶层布局（机读真源 = `versions/layout.tsv`；门 = `scripts/check-layout.sh`）

| 区 | 顶层条目 |
|---|---|
| 入口 | `AGENTS.md` `INDEX.md` `REPOS.md` `README.md` |
| 角度文档 | `docs/` `DEVICE/` `TASKS/` `RESOURCES/` `RUNBOOK-BRINGUP/` `PITFALLS/` `SESSIONS/` `HISTORY/` `archive/` |
| 证据/备份 | `reports/` `backup/` `assets/` |
| 源码/补丁/工具 | `scripts/` `tools/` `patches/` `patches-userland/` `reference/` `versions/` `packaging/` `initramfs/` `rootfs/` `probes/` `net/` `waydroid-ota/` `restore-259/` `.githooks/` `.gitignore` `kernel/` |
| 工作区（可再生成） | `linux` `out/` `logs/` `runs/` `bootslot-b/` `env-pass/` `wt/` |
| 缓存（可再生） | `build/` `geekidos-linux/` `dl-cam/` `external/` `Y700-elden-linux/` |
| AI 大脑 | `.pi/` |

## 3. 去哪读

| 要查什么 | 去哪 |
|---|---|
| 任务台账 / 未解 / 上游化 | `TASKS/README.md` → `G1.md` `G2.md` `GAPS.md` `UPSTREAM.md` |
| 在机内核 / 槽位 / 存储 | `DEVICE/README.md` §1.1 / §2.2 / §3 |
| 动手前的坑 | `AGENTS.md`「禁止项与硬断言」（细节按编号查 `docs/decisions/pitfalls/`） |
| 从原厂到桌面 | `RUNBOOK-BRINGUP/README.md` |
| 资产 / git 边界 | `RESOURCES/README.md` §3 |
| 人做/放行事项 | `TASKS/HUMAN.md` |

## 4. 快速命令

```bash
scripts/check-doctor.sh                 # 收尾自检
python3 scripts/vk-identity.py --gate   # 内核身份对账
scripts/device-lock.sh --status         # 谁占着设备
scripts/iterate.sh mod <driver-dir>     # 模块热载
scripts/iterate.sh kernel VERSION=vkNN  # 全量重编

```
---
