# 第五十九轮（2026-12-08）PLAN —— 四条不等外部回复的 lane

> 来源：第五十八轮收口（commit `b7f8029254`）后的开放面 + 用户 2026-12-08 新授权
> （**允许操作设备**、**允许对 droidloom 提 issue**、**设备可直接唤醒**）。
> 全部 lane 都**不等外部回复、不等放行**；写面互斥；gate = 本目录 `gate.sh`。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **A** | **解 H18 的最后一道**：`aw86927-v5-prep-20261207` 里 `v5-0006` 的 3 处「理由型」块注释（7/6/5 行）压到 **≤4 行**（保留为什么，删重复措辞），必要时同系列其他枚同办 ⇒ 6 枚 `msg-style-check` 无 RED、0005/0006 **GREEN**；补丁重生成后重跑 `git am` / `aw86927.o` 编译 / `SEND.sh --dry-run` | worker（`custom.ustc-pool/ustc-glm`） | `patches/upstream/aw86927-v5-prep-20261207/*.patch`、`reports/aw86927-v5-r1-trim-r59-20261208.md` | `gate.sh --lane a` |
| **B** | **H14 上机**：一次计划内重启验 G1-39 持久化面（`mtu 1400` + NM dispatcher 真重启后仍生效）+ droidloom 61 第二次跨重启（非必需） | worker（`custom.ustc-pool/ustc-dsf`） | `reports/h14-reboot-persist-r59-20261208.md`；设备侧只读+重启 | `gate.sh --lane b` |
| **C** | **droidloom issue 候选**（用户已授权投递、无频率限制）：把本项目手上还没上报的 droidloom 缺陷整理成候选清单（每条 = 判据/证据/log/最小复现），**逐条与仓库既有 issue 去重**，出 2–3 条可直接投的草稿；**本 lane 不投递** | researcher（`custom.ustc-pool/ustc-dsf2`） | `reports/droidloom-issue-candidates-r59-20261208.md`、`out/droidloom-issues-r59/` | `gate.sh --lane c` |
| **D** | **M 系列静默天数与 H16 12-09 稿事实现查**（只读网络）：把 §7 各在飞 M 行的「最后我方发言时间 / 静默天数 / 线程末条是谁」按 lore/patchwork 现查刷新，并核对 `out/mail-20261209/ping-01-a2-battmgr` 稿里的数字是否仍是当天真值 | researcher（`custom.ustc-pool/ustc-glm`） | `reports/m-series-silence-r59-20261208.md` | `gate.sh --lane d` |

## 判据

- **A**：① 6 枚逐枚 `msg-style-check` 无 `RED:`；② `v5-0005`、`v5-0006` 均 `VERDICT: GREEN`；③ 事实保全：
  0006 仍含 `disable_work_sync` + devres/`INIT_WORK` 先后理由 + close 后不许重启播放；0005 仍含 `BRK_BST_MD`；
  ④ `git am` 落 `build/replay-20261129/pristine-7.3.6@v7.3.6-base` rc=0；⑤ `SEND.sh --dry-run` 7 封 / mailinfo 7/7；
  ⑥ 备份 + 一行回退；⑦ 明写零外发。
- **B**：① 重启前读数（`ip -o link show wlan0` 的 mtu、`net-selfheal.sh --check` rc、dispatcher 文件）与重启后逐条对照；
  ② 重启后设备**回到 Linux**（`device-ctl who` = 在线，`uptime` 重新开始）；③ 失败态必须如实写（不许把 SKIP 记成 PASS）。
- **C**：① ≥2 条候选，每条含「现象 / 判据 / 我方可复现证据 / 上游既有 issue 编号比对（含 closed）」；
  ② 与 `droidloom` 既有 issue 去重（列出检索关键词与命中）；③ 明写**本 lane 未投递**。
- **D**：① 每个在飞 M 行给「末条发言是谁 + 时间 + 静默天数」，**附 URL 或命令**；② 12-09 稿数字逐项标「真值/过期」；
  ③ 只读，不改台账。

## 边界

- A 只改 `patches/upstream/aw86927-v5-prep-20261207/` 内文件 + 自己的报告；不碰 `scripts/`。
- B **独占设备**：本轮其他 lane 不碰设备；重启前先确认无人在跑设备侧批处理（`device-ctl ps`）。
- C/D 只读外网与本仓，不改 `TASKS/`、不外发。
